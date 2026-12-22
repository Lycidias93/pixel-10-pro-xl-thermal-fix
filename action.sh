#!/system/bin/sh
MODDIR="${0%/*}"
MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODULE_ID MODDIR

. "$MODDIR/tools/common.sh"

if ! load_family; then
  msg "! Unsupported device '$(device_codename)'."
  exit 1
fi

family_action_menu
update_badges
print_reboot_notice
msg "- Done."
exit 0
