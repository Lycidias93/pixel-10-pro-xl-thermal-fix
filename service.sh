#!/system/bin/sh
MODDIR="${0%/*}"
MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODULE_ID MODDIR

. "$MODDIR/tools/common.sh"
. "$MODDIR/tools/memory.sh"

# Apply early ZRAM properties before boot completes.
memory_boot_early || true

while [ "$(getprop sys.boot_completed 2>/dev/null)" != 1 ]; do
  sleep 1
done
sleep "${MINI11_BOOT_SETTLE_SECONDS:-5}"

# Boot succeeded: clear Bootguard pending flag and fail counter.
bootguard_pass

# Post-boot ZRAM reapply, LMKD 1% reload, and vm.page-cluster=0.
memory_boot_verified || true

# Refresh Magisk/KSU manager description badges.
update_badges || true
exit 0
