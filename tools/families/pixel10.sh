#!/system/bin/sh
# Pixel 10 family (Tensor G5: frankel, blazer, mustang, rango) module hooks and menus.

. "$MODDIR/tools/recovery.sh"
. "$MODDIR/tools/memory.sh"

family_label() {
  printf '%s\n' "Pixel 10 (Tensor G5)"
}

family_install_menu() {
  ui_menu "1/4 HotHysteresis (faster cooldown)" 0 \
    "OFF (Stock)" \
    "ON (1.0 C hysteresis)"
  cfg_set RECOVERY_HYSTERESIS "$UI_INDEX"

  ui_menu "2/4 MaxReleaseStep (faster step-down)" 0 \
    "OFF (Stock)" \
    "ON (2-step release)"
  cfg_set RECOVERY_MAX_RELEASE_STEP "$UI_INDEX"

  ui_menu "3/4 Thermal Profile (CPU/SOC + Skin)" 0 \
    "Stock (0 C)" \
    "Outdoor Safe (+1 C)" \
    "Outdoor Plus (+2 C)" \
    "Outdoor Extended (+3 C)"
  cfg_set THERMAL_OUTDOOR_DELTA "$UI_INDEX"

  ui_menu "4/4 ZRAM 100% (Emerald Hill lz77eh)" 1 \
    "OFF (Stock)" \
    "ON (100% RAM ZRAM)"
  cfg_set ENABLE_ZRAM_100P "$UI_INDEX"

  if [ "$UI_INDEX" = 1 ]; then
    ui_menu "ZRAM: Emerald Hill Max-Freq Lock" 0 \
      "OFF (Adaptive / Stock)" \
      "ON (Lock EH min=max OPP)"
    cfg_set ZRAM_EMERALD_OC "$UI_INDEX"

    ui_menu "ZRAM: vm.page-cluster=0" 0 \
      "OFF (Stock)" \
      "ON (0 - lower 4KB latency)"
    cfg_set ZRAM_PAGE_CLUSTER_ZERO "$UI_INDEX"

    ui_menu "ZRAM: LMKD swap_free_low=1%" 0 \
      "OFF (Stock)" \
      "ON (1% experimental reload)"
    cfg_set LMKD_SWAP_LOW_1PCT "$UI_INDEX"
  else
    cfg_set ZRAM_EMERALD_OC 0
    cfg_set ZRAM_PAGE_CLUSTER_ZERO 0
    cfg_set LMKD_SWAP_LOW_1PCT 0
  fi
}

family_install_apply() {
  msg ""
  msg "- Applying Pixel 10 Thermal & Recovery overlay..."
  if recovery_apply; then
    msg "- Recovery: $(recovery_mode) | Thermal: $(thermal_outdoor_label) (OK)"
  else
    msg "! Thermal/Recovery validation failed; left Stock (fail-closed)"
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
  print_reboot_status
}

family_post_fs_data() {
  zram_reconcile_fstab || {
    cfg_set ENABLE_ZRAM_100P 0
    rm -f "$MODDIR/system/vendor/etc/fstab.zram.100p" 2>/dev/null || true
  }
  recovery_ota_check || true
}

family_has_active_overlay() {
  recovery_has_active_overlay ||
  [ -s "$MODDIR/system/vendor/etc/fstab.zram.100p" ]
}

family_service_early() {
  memory_boot_early || true
}

family_service_verified() {
  memory_boot_verified || true
}

# Icons: green = live, yellow = staged (reboot pending), red = fail-closed, white = stock.
family_badge_description() {
  _g='🟢'; _y='🟡'; _r='🔴'; _w='⚪'

  _hys="$(cfg_get RECOVERY_HYSTERESIS)"; [ -n "$_hys" ] || _hys=0
  _mrs="$(cfg_get RECOVERY_MAX_RELEASE_STEP)"; [ -n "$_mrs" ] || _mrs=0
  _rdis="$(cfg_get RECOVERY_DISABLED)"; [ -n "$_rdis" ] || _rdis=0
  _delta="$(thermal_outdoor_delta)"

  _on="$_g"; _off="$_w"
  if thermal_overlay_pending; then
    _on="$_y"; _off="$_y"
  fi

  if [ "$_rdis" = 1 ]; then
    _r_txt="$_r Recovery Off"
  elif [ "$_hys" = 1 ] && [ "$_mrs" = 1 ]; then
    _r_txt="$_on Combined"
  elif [ "$_hys" = 1 ]; then
    _r_txt="$_on HotHysteresis"
  elif [ "$_mrs" = 1 ]; then
    _r_txt="$_on MaxReleaseStep"
  else
    _r_txt="$_off Recovery Stock"
  fi

  if [ "$_rdis" = 1 ]; then
    _t_txt="$_r Thermal Off"
  else
    case "$_delta" in
      1) _t_txt="$_on +1°C" ;;
      2) _t_txt="$_on +2°C" ;;
      3) _t_txt="$_on +3°C" ;;
      *) _t_txt="$_off Thermal Stock" ;;
    esac
  fi

  _z="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_z" ] || _z=0
  if [ "$_z" = 1 ]; then
    zram_reboot_pending && _z_txt="$_y ZRAM 100%" || _z_txt="$_g ZRAM 100%"
  else
    zram_reboot_pending && _z_txt="$_y ZRAM Off" || _z_txt="$_w ZRAM Off"
  fi

  printf '%s\n' "$_r_txt · $_t_txt · $_z_txt"
}

pixel10_menu_recovery() {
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
  else
    msg "! Recovery validation failed; kept Stock (fail-closed)"
  fi
  thermal_overlay_pending && msg "- Reboot required for ThermalHAL to load the change"
}

pixel10_menu_memory() {
  _z="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_z" ] || _z=0
  _eh="$(cfg_get ZRAM_EMERALD_OC)"; [ -n "$_eh" ] || _eh=0
  _pc="$(cfg_get ZRAM_PAGE_CLUSTER_ZERO)"; [ -n "$_pc" ] || _pc=0
  _lmk="$(cfg_get LMKD_SWAP_LOW_1PCT)"; [ -n "$_lmk" ] || _lmk=0

  ui_menu "ZRAM 100% (Emerald Hill lz77eh)" "$_z" \
    "OFF (Stock)" \
    "ON (100% RAM ZRAM)"
  _new_z="$UI_INDEX"
  cfg_set ENABLE_ZRAM_100P "$_new_z"
  zram_reconcile_fstab || true

  if [ "$_new_z" = 1 ]; then
    zram_apply_props 0 || true

    ui_menu "Emerald Hill Max-Freq Lock" "$_eh" \
      "OFF (Adaptive / Stock)" \
      "ON (Lock EH min=max OPP)"
    cfg_set ZRAM_EMERALD_OC "$UI_INDEX"
    if [ "$UI_INDEX" = 1 ]; then
      emerald_hill_apply && msg "- Emerald Hill min=max lock applied live" ||
        msg "! Emerald Hill devfreq node not found; staying adaptive"
    else
      emerald_hill_restore || true
    fi

    ui_menu "vm.page-cluster=0" "$_pc" \
      "OFF (Stock)" \
      "ON (0 - lower latency)"
    cfg_set ZRAM_PAGE_CLUSTER_ZERO "$UI_INDEX"
    if [ "$UI_INDEX" = 1 ]; then
      page_cluster_apply && msg "- page-cluster=0 applied live" ||
        msg "! page-cluster=0 deferred until ZRAM swap is active"
    else
      page_cluster_restore || true
    fi

    ui_menu "LMKD swap_free_low=1%" "$_lmk" \
      "OFF (Stock)" \
      "ON (1% live reload)"
    cfg_set LMKD_SWAP_LOW_1PCT "$UI_INDEX"
    if [ "$UI_INDEX" = 1 ]; then
      lmkd_apply && msg "- LMKD 1% applied live" || msg "! LMKD reload failed"
    else
      lmkd_restore || true
    fi
  else
    cfg_set ZRAM_EMERALD_OC 0
    cfg_set ZRAM_PAGE_CLUSTER_ZERO 0
    cfg_set LMKD_SWAP_LOW_1PCT 0
    emerald_hill_restore || true
    page_cluster_restore || true
    lmkd_restore || true
  fi
  zram_reboot_pending && msg "- Reboot required for the ZRAM size change"
}

pixel10_menu_thermal() {
  _delta="$(thermal_outdoor_delta)"
  ui_menu "Thermal Profile (CPU/SOC + Skin)" "$_delta" \
    "Stock (0 C)" \
    "Outdoor Safe (+1 C)" \
    "Outdoor Plus (+2 C)" \
    "Outdoor Extended (+3 C)"
  cfg_set THERMAL_OUTDOOR_DELTA "$UI_INDEX"

  if recovery_apply; then
    msg "- Thermal updated to: $(thermal_outdoor_label)"
  else
    msg "! Thermal validation failed; kept Stock (fail-closed)"
  fi
  thermal_overlay_pending && msg "- Reboot required for ThermalHAL to load the change"
}

family_action_menu() {
  pixel10_show_overview() {
    ui_header "Pixel Control V3 - $(family_label)" "Device: $(device_codename) | Build: $(device_build)"
    family_status
    ui_rule
  }

  pixel10_show_overview

  while :; do
    ui_menu "Pixel Control V3 - Action Menu" 0 \
      "Recovery (HotHysteresis / MaxReleaseStep)" \
      "Thermal Profile (Stock / +1C / +2C / +3C)" \
      "Memory (ZRAM 100% / Emerald Hill / LMKD)" \
      "Refresh Status" \
      "Exit"

    case "$UI_INDEX" in
      0) pixel10_menu_recovery; update_badges ;;
      1) pixel10_menu_thermal; update_badges ;;
      2) pixel10_menu_memory; update_badges ;;
      3) pixel10_show_overview ;;
      *) break ;;
    esac

    [ "$UI_REASON" = timeout ] && break
  done
}
