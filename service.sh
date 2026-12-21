#!/system/bin/sh
MODDIR="${0%/*}"
MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODULE_ID MODDIR

. "$MODDIR/tools/common.sh"
load_family || exit 0

# Apply early boot tweaks before boot completes.
family_service_early || true

while [ "$(getprop sys.boot_completed 2>/dev/null)" != 1 ]; do
  sleep 1
done
sleep "${MINI11_BOOT_SETTLE_SECONDS:-5}"

# Boot succeeded: clear Bootguard pending flag and fail counter.
bootguard_pass

# Post-boot verified runtime apply and badge refresh.
family_service_verified || true
update_badges || true
exit 0
