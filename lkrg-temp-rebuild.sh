#!/bin/bash
set -e
LOG_TAG="[lkrg-temp-rebuild]"

log() { echo "$(date +'%Y-%m-%d %H:%M:%S') ${LOG_TAG} $*"; }

MODULE="lkrg"
SERVICE="lkrg.service"
REPO="https://github.com/lkrg-org/lkrg.git"
TMPDIR="/tmp/lkrg-build"
KVER="$(uname -r)"

# 1. Try to unload the module (via modprobe -r)
if lsmod | grep -q "^${MODULE}"; then
  log "Attempting to remove module ${MODULE}"
  if ! /sbin/modprobe -r ${MODULE}; then
    log "Warning: modprobe -r failed — module might be busy or non-removable"
    # Optionally: exit or continue
  else
    log "Module ${MODULE} removed successfully"
  fi
else
  log "Module ${MODULE} not loaded — skipping unload"
fi

# 2. Remove the old .ko file (if root)
OLDKO="/lib/modules/${KVER}/updates/${MODULE}.ko"
if [ -e "${OLDKO}" ]; then
  log "Removing old module file ${OLDKO}"
  sudo rm -f "${OLDKO}" || {
    log "Warning: failed to remove ${OLDKO}"
  }
fi

# 3. Prepare and clone to TMPDIR
log "Cleaning build dir ${TMPDIR}"
rm -rf "${TMPDIR}"
mkdir -p "${TMPDIR}"

log "Cloning ${REPO} into ${TMPDIR}"
git clone "${REPO}" "${TMPDIR}"

# 4. Build
cd "${TMPDIR}"
log "Building module for kernel ${KVER}"
make clean
make -C /lib/modules/${KVER}/build M="${TMPDIR}" modules

# 5. Install
log "Installing module"
sudo make -C /lib/modules/${KVER}/build M="${TMPDIR}" modules_install

# 6. depmod
log "Running depmod"
sudo depmod -a "${KVER}"

# 7. (Re)load module via service
log "Restarting service ${SERVICE}"
sudo systemctl enable ${SERVICE}
sudo systemctl restart ${SERVICE}

# 8. Cleanup
log "Cleaning up ${TMPDIR}"
rm -rf "${TMPDIR}"

log "Rebuild done"
