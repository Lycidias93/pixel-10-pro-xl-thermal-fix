#!/system/bin/sh
MODDIR="${0%/*}"
MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODULE_ID MODDIR

. "$MODDIR/tools/common.sh"

# 1. Check previous boot result; auto-disable after 3 consecutive failed boots.
bootguard_evaluate || exit 0
[ -e "$MODDIR/remove" ] && exit 0
[ -e "$MODDIR/disable" ] && exit 0

# 2. Dispatch to active Pixel family pre-mount hook.
load_family || exit 0
family_post_fs_data || true

# 3. Arm Bootguard only if the family has an active overlay mounted.
if family_has_active_overlay; then
  bootguard_arm
fi

exit 0
