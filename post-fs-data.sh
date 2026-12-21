#!/system/bin/sh
MODDIR="${0%/*}"
MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODULE_ID MODDIR

. "$MODDIR/tools/common.sh"
. "$MODDIR/tools/recovery.sh"
. "$MODDIR/tools/memory.sh"

# 1. Check previous boot result; auto-disable after 3 consecutive failed boots.
bootguard_evaluate || exit 0
[ -e "$MODDIR/remove" ] && exit 0
[ -e "$MODDIR/disable" ] && exit 0

# 2. Reconcile ZRAM 100% fstab overlay before mount.
zram_reconcile_fstab || {
  cfg_set ENABLE_ZRAM_100P 0
  rm -f "$MODDIR/system/vendor/etc/fstab.zram.100p" 2>/dev/null || true
}

# 3. Auto-revalidate Pixel 11 Recovery overlay after OTAs (fails closed without affecting ZRAM).
recovery_ota_check || true

# 4. Arm Bootguard only if at least one overlay is mounted.
if [ -s "$MODDIR/system/vendor/etc/thermal_info_config_common.json" ] ||
   [ -s "$MODDIR/system/vendor/etc/fstab.zram.100p" ]; then
  bootguard_arm
fi

exit 0
