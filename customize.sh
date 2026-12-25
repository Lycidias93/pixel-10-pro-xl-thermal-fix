#!/system/bin/sh
SKIPUNZIP=0

MODULE_ID="pixel-10-pro-xl-thermal-fix"
MODDIR="$MODPATH"
export MODULE_ID MODDIR

set_perm "$MODPATH/tools/resetprop-rs" 0 0 0755
chmod 0755 "$MODPATH/tools"/*.sh "$MODPATH/tools/families"/*.sh 2>/dev/null || true

. "$MODPATH/tools/common.sh"

DEV="$(device_codename)"
AND="$(device_android)"
BLD="$(device_build)"

if ! load_family "$DEV"; then
  abort "! Unsupported device '$DEV'. No V3 family module registered for this device."
fi

ui_header "Pixel Control V3 - $(family_label)" "Volume-button installer"
msg "- Device:  $DEV ($FAMILY_NAME)"
msg "- Android: $AND"
msg "- Build:   $BLD"

# Cleanly wipe any legacy v2/vNext data dir and start fresh V3 setup.
# Preserve a legacy cached stock common JSON (if present) so KernelSU/APatch
# dirty-flashes with an active old overlay can still validate clean stock.
if [ -d "$DATA_DIR" ] && [ "$(cfg_get V3_CONFIG_VERSION)" != 3 ]; then
  msg "- Legacy setup detected; clearing old config and state..."
  _bld_slug="$(printf '%s' "$BLD" | tr -c 'A-Za-z0-9._-' '_')"
  _target_file="thermal_info_config_common.json"
  command -v recovery_target_file >/dev/null 2>&1 && _target_file="$(recovery_target_file)"
  _legacy_stock="$DATA_DIR/originals/$DEV/$_bld_slug/vendor/etc/$_target_file"
  _rescued=""
  if [ -s "$_legacy_stock" ]; then
    _rescued="$MODPATH/guard/.rescued_stock_common.json"
    mkdir -p "$MODPATH/guard" 2>/dev/null || true
    cp -fp "$_legacy_stock" "$_rescued" 2>/dev/null || _rescued=""
  fi
  rm -rf "$DATA_DIR" 2>/dev/null || true
  if [ -n "$_rescued" ] && [ -s "$_rescued" ] && command -v recovery_cache_path >/dev/null 2>&1; then
    _new_cache="$(recovery_cache_path)"
    mkdir -p "${_new_cache%/*}" 2>/dev/null || true
    mv "$_rescued" "$_new_cache" 2>/dev/null || true
    recovery_sha "$_new_cache" > "${_new_cache}.sha256" 2>/dev/null || true
    chmod 0600 "$_new_cache" "${_new_cache}.sha256" 2>/dev/null || true
  fi
  msg "- Starting fresh V3 setup"
fi

configure_fresh=1
if [ -s "$CONFIG_FILE" ] && [ "$(cfg_get V3_CONFIG_VERSION)" = 3 ]; then
  ui_menu "Existing V3 settings found" 0 "Keep saved settings" "Configure fresh"
  [ "$UI_INDEX" = 0 ] && configure_fresh=0
fi

if [ "$configure_fresh" = 1 ]; then
  cfg_set V3_CONFIG_VERSION 3
  cfg_set DEVICE_FAMILY "$FAMILY_NAME"
  family_install_menu
fi

family_install_apply
update_badges

ui_header "Installation complete" "Reboot to apply overlays"
family_status
ui_rule
