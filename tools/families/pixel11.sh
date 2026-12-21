#!/system/bin/sh
# Pixel 11 family (Tensor G6: cubs, grizzly, kodiak, yogi) module hooks and menus.

. "$MODDIR/tools/recovery.sh"
. "$MODDIR/tools/memory.sh"

family_label() {
  printf '%s\n' "Pixel 11 (Tensor G6)"
}

family_install_menu() {
  ui_menu "1/3 HotHysteresis (faster cooldown)" 1 \
    "OFF (Stock)" \
    "ON (1.0 C hysteresis)"
  cfg_set RECOVERY_HYSTERESIS "$UI_INDEX"

  ui_menu "2/3 MaxReleaseStep (faster step-down)" 1 \
    "OFF (Stock)" \
    "ON (2-step release)"
  cfg_set RECOVERY_MAX_RELEASE_STEP "$UI_INDEX"

  ui_menu "3/3 ZRAM 100% (CPU lz4)" 1 \
    "OFF (Stock)" \
    "ON (100% RAM ZRAM)"
  cfg_set ENABLE_ZRAM_100P "$UI_INDEX"

  if [ "$UI_INDEX" = 1 ]; then
    ui_menu "ZRAM: vm.page-cluster=0" 1 \
      "OFF (Stock)" \
      "ON (0 - lower 4KB latency)"
    cfg_set ZRAM_PAGE_CLUSTER_ZERO "$UI_INDEX"

    ui_menu "ZRAM: LMKD swap_free_low=1%" 0 \
      "OFF (Stock)" \
      "ON (1% experimental reload)"
    cfg_set LMKD_SWAP_LOW_1PCT "$UI_INDEX"
  else
    cfg_set ZRAM_PAGE_CLUSTER_ZERO 0
    cfg_set LMKD_SWAP_LOW_1PCT 0
  fi
}

family_install_apply() {
  msg ""
  msg "- Applying Pixel 11 Recovery overlay..."
  if recovery_apply; then
    msg "- Recovery: $(recovery_mode) (OK)"
  else
    msg "! Recovery validation failed; left Stock (fail-closed)"
  fi

  msg "- Reconciling ZRAM fstab..."
  if zram_reconcile_fstab; then
    msg "- ZRAM 100%: $([ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ] && printf ON || printf OFF) (OK)"
  else
    msg "! ZRAM fstab failed; leaving ZRAM Stock"
    cfg_set ENABLE_ZRAM_100P 0
  fi
}

family_status() {
  recovery_status
  memory_status
}

family_post_fs_data() {
  zram_reconcile_fstab || {
    cfg_set ENABLE_ZRAM_100P 0
    rm -f "$MODDIR/system/vendor/etc/fstab.zram.100p" 2>/dev/null || true
  }
  recovery_ota_check || true
}

family_has_active_overlay() {
  [ -s "$MODDIR/system/vendor/etc/thermal_info_config_common.json" ] ||
  [ -s "$MODDIR/system/vendor/etc/fstab.zram.100p" ]
}

family_service_early() {
  memory_boot_early || true
}

family_service_verified() {
  memory_boot_verified || true
}

family_badge_description() {
  _g='🟢'; _y='🟡'; _r='🔴'; _w='⚪'

  _hys="$(cfg_get RECOVERY_HYSTERESIS)"; [ -n "$_hys" ] || _hys=0
  _mrs="$(cfg_get RECOVERY_MAX_RELEASE_STEP)"; [ -n "$_mrs" ] || _mrs=0
  _rdis="$(cfg_get RECOVERY_DISABLED)"; [ -n "$_rdis" ] || _rdis=0

  if [ "$_rdis" = 1 ]; then
    _r_txt="$_r Recovery Off"
  elif [ "$_hys" = 1 ] && [ "$_mrs" = 1 ]; then
    _r_txt="$_g Combined"
  elif [ "$_hys" = 1 ]; then
    _r_txt="$_g HotHysteresis"
  elif [ "$_mrs" = 1 ]; then
    _r_txt="$_g MaxReleaseStep"
  else
    _r_txt="$_w Recovery Stock"
  fi

  _z="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_z" ] || _z=0
  _pc="$(cfg_get ZRAM_PAGE_CLUSTER_ZERO)"; [ -n "$_pc" ] || _pc=0
  _lmk="$(cfg_get LMKD_SWAP_LOW_1PCT)"; [ -n "$_lmk" ] || _lmk=0

  if [ "$_z" = 1 ]; then
    if grep -Eq '(^|[[:space:]])(/dev/block/zram|/dev/zram|zram)[0-9]+[[:space:]]' /proc/swaps 2>/dev/null &&
       [ "$(cat /sys/block/zram0/disksize 2>/dev/null || printf 0)" -gt 0 ] 2>/dev/null; then
      _z_txt="$_g ZRAM 100%"
    else
      _z_txt="$_y ZRAM 100%"
    fi
  else
    _z_txt="$_w ZRAM Off"
  fi

  if [ "$_z" = 1 ] && [ "$_pc" = 1 ]; then
    if [ "$(tr -d '\r\n' < /proc/sys/vm/page-cluster 2>/dev/null || true)" = 0 ]; then
      _pc_txt="$_g PC 0"
    else
      _pc_txt="$_y PC 0"
    fi
  else
    _pc_txt="$_w PC Stock"
  fi

  if [ "$_z" = 1 ] && [ "$_lmk" = 1 ]; then
    if [ "$(getprop ro.lmk.swap_free_low_percentage 2>/dev/null || true)" = 1 ]; then
      _lmk_txt="$_g LMKD 1%"
    else
      _lmk_txt="$_y LMKD 1%"
    fi
  else
    _lmk_txt="$_w LMKD Stock"
  fi

  printf '%s\n' "$_r_txt · $_z_txt · $_pc_txt · $_lmk_txt"
}

pixel11_menu_recovery() {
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

pixel11_menu_memory() {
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

family_action_menu() {
  pixel11_show_overview() {
    ui_header "Pixel Control V3 - $(family_label)" "Device: $(device_codename) | Build: $(device_build)"
    family_status
    ui_rule
  }

  pixel11_show_overview

  while :; do
    ui_menu "Pixel Control V3 - Action Menu" 0 \
      "Recovery (HotHysteresis / MaxReleaseStep)" \
      "Memory (ZRAM 100% / page-cluster / LMKD)" \
      "Refresh Status" \
      "Exit"

    case "$UI_INDEX" in
      0) pixel11_menu_recovery; update_badges ;;
      1) pixel11_menu_memory; update_badges ;;
      2) pixel11_show_overview ;;
      *) break ;;
    esac

    [ "$UI_REASON" = timeout ] && break
  done
}
