#!/system/bin/sh
MODDIR="${0%/*}"
MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODULE_ID MODDIR

. "$MODDIR/tools/common.sh"
. "$MODDIR/tools/recovery.sh"
. "$MODDIR/tools/memory.sh"

show_overview() {
  ui_header "Pixel Control V3 - Live Status" "Device: $(device_codename) | Build: $(device_build)"
  recovery_status
  memory_status
  ui_rule
}

menu_recovery() {
  _hys="$(cfg_get RECOVERY_HYSTERESIS)"; [ -n "$_hys" ] || _hys=0
  _mrs="$(cfg_get RECOVERY_MAX_RELEASE_STEP)"; [ -n "$_mrs" ] || _mrs=0

  ui_menu "HotHysteresis (1.0 C cooldown)" "$_hys" \
    "OFF (Stock)" \
    "ON (1.0 C hysteresis)"
  cfg_set RECOVERY_HYSTERESIS "$UI_INDEX"

  ui_menu "MaxReleaseStep (2-step release)" "$_mrs" \
    "OFF (Stock)" \
    "ON (2-step release)"
  cfg_set RECOVERY_MAX_RELEASE_STEP "$UI_INDEX"

  if recovery_apply; then
    msg "- Recovery updated to: $(recovery_mode)"
    msg "- Reboot required for ThermalHAL to load overlay changes"
  else
    msg "! Recovery validation failed; kept Stock (fail-closed)"
  fi
}

menu_memory() {
  _z="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_z" ] || _z=0
  _pc="$(cfg_get ZRAM_PAGE_CLUSTER_ZERO)"; [ -n "$_pc" ] || _pc=0
  _lmk="$(cfg_get LMKD_SWAP_LOW_1PCT)"; [ -n "$_lmk" ] || _lmk=0

  ui_menu "ZRAM 100% (CPU lz4)" "$_z" \
    "OFF (Stock)" \
    "ON (100% RAM ZRAM)"
  _new_z="$UI_INDEX"
  cfg_set ENABLE_ZRAM_100P "$_new_z"
  zram_reconcile_fstab || true

  if [ "$_new_z" = 1 ]; then
    zram_apply_props 0 || true

    ui_menu "vm.page-cluster=0" "$_pc" \
      "OFF (Stock)" \
      "ON (0 - lower latency)"
    cfg_set ZRAM_PAGE_CLUSTER_ZERO "$UI_INDEX"
    if [ "$UI_INDEX" = 1 ]; then
      page_cluster_apply || msg "! page-cluster=0 deferred until ZRAM swap is active"
    else
      page_cluster_restore || true
    fi

    ui_menu "LMKD swap_free_low=1%" "$_lmk" \
      "OFF (Stock)" \
      "ON (1% live reload)"
    cfg_set LMKD_SWAP_LOW_1PCT "$UI_INDEX"
    if [ "$UI_INDEX" = 1 ]; then
      lmkd_apply || msg "! LMKD reload failed"
    else
      lmkd_restore || true
    fi
  else
    cfg_set ZRAM_PAGE_CLUSTER_ZERO 0
    cfg_set LMKD_SWAP_LOW_1PCT 0
    page_cluster_restore || true
    lmkd_restore || true
    msg "- ZRAM 100% disabled; reboot to restore stock ZRAM fstab"
  fi
}

show_overview

while :; do
  ui_menu "Pixel Control V3 - Action Menu" 0 \
    "Recovery (HotHysteresis / MaxReleaseStep)" \
    "Memory (ZRAM 100% / page-cluster / LMKD)" \
    "Refresh Status" \
    "Exit"

  case "$UI_INDEX" in
    0) menu_recovery; update_badges ;;
    1) menu_memory; update_badges ;;
    2) show_overview ;;
    *) break ;;
  esac

  [ "$UI_REASON" = timeout ] && break
done

update_badges
msg "- Done."
exit 0
