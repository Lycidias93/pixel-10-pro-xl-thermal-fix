#!/system/bin/sh
SKIPUNZIP=0

MODULE_ID="pixel-10-pro-xl-thermal-fix"
MODDIR="$MODPATH"
export MODULE_ID MODDIR

set_perm "$MODPATH/tools/resetprop-rs" 0 0 0755
chmod 0755 "$MODPATH/tools/common.sh" "$MODPATH/tools/recovery.sh" "$MODPATH/tools/memory.sh" 2>/dev/null || true

. "$MODPATH/tools/common.sh"
. "$MODPATH/tools/recovery.sh"
. "$MODPATH/tools/memory.sh"

ui_header "Pixel 11 Mini (Recovery & Memory)" "Volume-button installer"

DEV="$(device_codename)"
AND="$(device_android)"
BLD="$(device_build)"
msg "- Device:  $DEV"
msg "- Android: $AND"
msg "- Build:   $BLD"

if ! is_pixel11 "$DEV"; then
  abort "! Unsupported device '$DEV'. mini11 supports Pixel 11 series only (cubs, grizzly, kodiak, yogi)."
fi

# Cleanly wipe any legacy v2/vNext data dir and start fresh mini11 setup.
# Preserve the legacy cached stock common JSON (if present) so KernelSU/APatch
# dirty-flashes with an active old overlay can still validate clean stock.
if [ -d "$DATA_DIR" ] && [ "$(cfg_get MINI11_CONFIG_VERSION)" != 1 ]; then
  msg "- Legacy setup detected; clearing old config and state..."
  _bld_slug="$(printf '%s' "$BLD" | tr -c 'A-Za-z0-9._-' '_')"
  _legacy_stock="$DATA_DIR/originals/$DEV/$_bld_slug/vendor/etc/thermal_info_config_common.json"
  _rescued=""
  if [ -s "$_legacy_stock" ]; then
    _rescued="$MODPATH/guard/.rescued_stock_common.json"
    mkdir -p "$MODPATH/guard" 2>/dev/null || true
    cp -fp "$_legacy_stock" "$_rescued" 2>/dev/null || _rescued=""
  fi
  rm -rf "$DATA_DIR" 2>/dev/null || true
  if [ -n "$_rescued" ] && [ -s "$_rescued" ]; then
    _new_cache="$(recovery_cache_path)"
    mkdir -p "${_new_cache%/*}" 2>/dev/null || true
    mv "$_rescued" "$_new_cache" 2>/dev/null || true
    recovery_sha "$_new_cache" > "${_new_cache}.sha256" 2>/dev/null || true
    chmod 0600 "$_new_cache" "${_new_cache}.sha256" 2>/dev/null || true
  fi
  msg "- Starting fresh mini11 setup"
fi

configure_fresh=1
if [ -s "$CONFIG_FILE" ] && [ "$(cfg_get MINI11_CONFIG_VERSION)" = 1 ]; then
  ui_menu "Existing mini11 settings found" 0 "Keep saved settings" "Configure fresh"
  [ "$UI_INDEX" = 0 ] && configure_fresh=0
fi

if [ "$configure_fresh" = 1 ]; then
  cfg_set MINI11_CONFIG_VERSION 1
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
fi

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

update_badges

ui_header "Installation complete" "Reboot to apply overlays"
recovery_status
memory_status
ui_rule
