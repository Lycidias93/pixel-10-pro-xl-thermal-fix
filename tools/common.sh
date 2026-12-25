#!/system/bin/sh
# Shared device-agnostic helpers, family dispatcher, volume-key UI, Bootguard, and badge writer for V3.

MODULE_ID="${MODULE_ID:-pixel-10-pro-xl-thermal-fix}"
MODDIR="${MODDIR:-/data/adb/modules/$MODULE_ID}"
DATA_DIR="${MINI11_DATA_DIR:-/data/adb/$MODULE_ID}"
CONFIG_FILE="${MINI11_CONFIG_FILE:-$DATA_DIR/config.env}"
GUARD_DIR="${MINI11_GUARD_DIR:-$MODDIR/guard}"
LOG_FILE="$GUARD_DIR/v3.log"
LIVE_VENDOR_ETC="${MINI11_LIVE_VENDOR_ETC:-/vendor/etc}"

UI_TIMEOUT="${UI_TIMEOUT:-30}"
UI_DEBOUNCE="${UI_DEBOUNCE:-0.45}"
BOOTGUARD_MAX_FAILS="${BOOTGUARD_MAX_FAILS:-3}"

msg() {
  if command -v ui_print >/dev/null 2>&1; then
    ui_print "$*"
  else
    printf '%s\n' "$*"
  fi
}

ui_rule() {
  msg "----------------------------------------"
}

ui_header() {
  msg ""
  ui_rule
  msg "$1"
  [ -n "${2:-}" ] && msg "$2"
  ui_rule
}

log_line() {
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  printf '%s %s\n' "$(date -Is 2>/dev/null || date)" "$*" >> "$LOG_FILE" 2>/dev/null || true
}

device_codename() {
  printf '%s\n' "${MINI11_DEVICE:-$(getprop ro.product.device 2>/dev/null || printf unknown)}"
}

device_android() {
  printf '%s\n' "${MINI11_ANDROID:-$(getprop ro.build.version.release 2>/dev/null || printf unknown)}"
}

device_build() {
  printf '%s\n' "${MINI11_BUILD_ID:-$(getprop ro.build.id 2>/dev/null || printf unknown)}"
}

device_incremental() {
  printf '%s\n' "${MINI11_INCREMENTAL:-$(getprop ro.build.version.incremental 2>/dev/null || printf unknown)}"
}

device_fingerprint() {
  printf '%s\n' "${MINI11_FINGERPRINT:-$(getprop ro.build.fingerprint 2>/dev/null || printf unknown)}"
}

# Family registry: map device codename -> family script under tools/families/<family>.sh
device_family() {
  case "${1:-$(device_codename)}" in
    cubs|grizzly|kodiak|yogi) printf '%s\n' pixel11 ;;
    frankel|blazer|mustang|rango) printf '%s\n' pixel10 ;;
    *) printf '%s\n' unsupported ;;
  esac
}

is_pixel11() {
  [ "$(device_family "${1:-$(device_codename)}")" = pixel11 ]
}

is_pixel10() {
  [ "$(device_family "${1:-$(device_codename)}")" = pixel10 ]
}

# Loads the matching family module (e.g. tools/families/pixel11.sh).
# Sets FAMILY_NAME and FAMILY_SCRIPT. Returns 1 if unsupported or script missing.
load_family() {
  FAMILY_NAME="$(device_family "${1:-$(device_codename)}")"
  FAMILY_SCRIPT="$MODDIR/tools/families/${FAMILY_NAME}.sh"
  [ "$FAMILY_NAME" != unsupported ] || return 1
  [ -r "$FAMILY_SCRIPT" ] || return 1
  . "$FAMILY_SCRIPT"
  return 0
}

cfg_get() {
  _k="$1"
  [ -r "$CONFIG_FILE" ] || return 0
  grep -E "^${_k}=" "$CONFIG_FILE" 2>/dev/null | tail -n 1 | sed "s/^${_k}=//" | tr -d '\r'
}

cfg_set() {
  _k="$1"
  _v="$2"
  if [ -r "$CONFIG_FILE" ] &&
     [ "$(grep -c -E "^${_k}=" "$CONFIG_FILE" 2>/dev/null || true)" = 1 ] &&
     [ "$(cfg_get "$_k")" = "$_v" ]; then
    return 0
  fi
  mkdir -p "${CONFIG_FILE%/*}" 2>/dev/null || true
  touch "$CONFIG_FILE" 2>/dev/null || true
  _tmp="${CONFIG_FILE}.tmp.$$"
  grep -v "^${_k}=" "$CONFIG_FILE" 2>/dev/null > "$_tmp" || true
  printf '%s=%s\n' "$_k" "$_v" >> "$_tmp"
  chmod 0600 "$_tmp" 2>/dev/null || true
  mv "$_tmp" "$CONFIG_FILE"
}

cfg_unset() {
  _k="$1"
  [ -r "$CONFIG_FILE" ] || return 0
  _tmp="${CONFIG_FILE}.tmp.$$"
  grep -v "^${_k}=" "$CONFIG_FILE" 2>/dev/null > "$_tmp" || true
  chmod 0600 "$_tmp" 2>/dev/null || true
  mv "$_tmp" "$CONFIG_FILE"
}

# Volume-key selector: Vol+ cycles, Vol- selects, timeout keeps current option.
ui_read_key() {
  if ! command -v getevent >/dev/null 2>&1 || ! command -v timeout >/dev/null 2>&1; then
    printf '%s\n' timeout
    return 0
  fi
  _ev="$(timeout "$UI_TIMEOUT" getevent -ql 2>/dev/null | grep -m 1 -E 'KEY_VOLUMEUP|KEY_VOLUMEDOWN' 2>/dev/null || true)"
  case "$_ev" in
    *KEY_VOLUMEUP*)
      sleep "$UI_DEBOUNCE" 2>/dev/null || true
      printf '%s\n' up
      ;;
    *KEY_VOLUMEDOWN*)
      sleep "$UI_DEBOUNCE" 2>/dev/null || true
      printf '%s\n' down
      ;;
    *)
      printf '%s\n' timeout
      ;;
  esac
}

# Usage: ui_menu <title> <default_idx> <opt0> <opt1> [opt2] [opt3] [opt4]
# Sets: UI_INDEX (0-based), UI_REASON (volume_down|timeout|max_steps)
ui_menu() {
  _title="$1"
  _idx="${2:-0}"
  shift 2
  _count="$#"
  [ "$_count" -ge 2 ] || return 1

  _o0="${1:-}"
  _o1="${2:-}"
  _o2="${3:-}"
  _o3="${4:-}"
  _o4="${5:-}"

  case "$_idx" in ''|*[!0-9]*) _idx=0 ;; esac
  [ "$_idx" -lt "$_count" ] 2>/dev/null || _idx=0

  ui_header "$_title"
  _i=0
  for _opt in "$@"; do
    _i=$((_i + 1))
    msg "  $_i) $_opt"
  done
  msg ""
  msg "  Vol+ = Next  |  Vol- = Select  |  ${UI_TIMEOUT}s = Keep"
  ui_rule

  _steps=0
  _max_steps=$((_count * 4))
  while [ "$_steps" -le "$_max_steps" ]; do
    case "$_idx" in
      0) _cur="$_o0" ;;
      1) _cur="$_o1" ;;
      2) _cur="$_o2" ;;
      3) _cur="$_o3" ;;
      *) _cur="$_o4" ;;
    esac
    msg "Selected ($((_idx + 1))/$_count): $_cur"
    _key="$(ui_read_key)"
    case "$_key" in
      up)
        _idx=$(( (_idx + 1) % _count ))
        _steps=$((_steps + 1))
        ;;
      down)
        UI_INDEX="$_idx"
        UI_REASON="volume_down"
        return 0
        ;;
      *)
        UI_INDEX="$_idx"
        UI_REASON="timeout"
        return 0
        ;;
    esac
  done
  UI_INDEX="$_idx"
  UI_REASON="max_steps"
  return 0
}

# Lightweight 3-strike Bootguard.
bootguard_evaluate() {
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  _pending="$GUARD_DIR/pending_boot"
  _fails_file="$GUARD_DIR/fail_count"
  _fails=0
  [ -r "$_fails_file" ] && _fails="$(tr -cd '0-9' < "$_fails_file" 2>/dev/null || printf 0)"
  [ -n "$_fails" ] || _fails=0

  if [ -f "$_pending" ]; then
    _fails=$((_fails + 1))
    printf '%s\n' "$_fails" > "$_fails_file"
    log_line "BOOTGUARD previous_boot_incomplete fail_count=$_fails max=$BOOTGUARD_MAX_FAILS"
    if [ "$_fails" -ge "$BOOTGUARD_MAX_FAILS" ] 2>/dev/null; then
      touch "$MODDIR/disable" 2>/dev/null || true
      rm -f "$_pending" 2>/dev/null || true
      log_line "BOOTGUARD threshold_reached action=module_disabled"
      return 1
    fi
  fi
  return 0
}

bootguard_arm() {
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  date +%s > "$GUARD_DIR/pending_boot" 2>/dev/null || touch "$GUARD_DIR/pending_boot"
  log_line "BOOTGUARD armed"
}

bootguard_pass() {
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  rm -f "$GUARD_DIR/pending_boot" 2>/dev/null || true
  printf '%s\n' 0 > "$GUARD_DIR/fail_count"
  log_line "BOOTGUARD verified_pass"
}

# Writes the active family's badge string into module.prop description.
update_badges() {
  [ -r "$MODDIR/module.prop" ] || return 0
  command -v family_badge_description >/dev/null 2>&1 || return 0
  _desc="$(family_badge_description)"
  [ -n "$_desc" ] || return 0
  _tmp="$MODDIR/module.prop.tmp.$$"
  awk -v d="description=$_desc" 'BEGIN{done=0} /^description=/{print d; done=1; next} {print} END{if(!done) print d}' \
    "$MODDIR/module.prop" > "$_tmp" 2>/dev/null && mv "$_tmp" "$MODDIR/module.prop" 2>/dev/null || rm -f "$_tmp" 2>/dev/null || true
}

file_sha256() {
  sha256sum "$1" 2>/dev/null | awk '{print $1}'
}

# Device-agnostic check: returns 0 if staged thermal overlay(s) differ from live /vendor/etc.
thermal_overlay_pending() {
  _ov_dir="$MODDIR/system/vendor/etc"
  _found_staged=0
  for _ov in "$_ov_dir"/thermal_info_config*.json; do
    [ -s "$_ov" ] || continue
    _found_staged=1
    _name="${_ov##*/}"
    _live="$LIVE_VENDOR_ETC/$_name"
    [ -s "$_live" ] || return 0
    [ "$(file_sha256 "$_ov")" != "$(file_sha256 "$_live")" ] && return 0
  done

  if [ "$_found_staged" = 0 ]; then
    _dev="$(device_codename)"
    _bld="$(device_build | tr -c 'A-Za-z0-9._-' '_')"
    for _stock in "$DATA_DIR/originals/$_dev/$_bld"/thermal_info_config*.json; do
      [ -s "$_stock" ] || continue
      _name="${_stock##*/}"
      _live="$LIVE_VENDOR_ETC/$_name"
      [ -s "$_live" ] || continue
      [ "$(file_sha256 "$_stock")" != "$(file_sha256 "$_live")" ] && return 0
    done
  fi
  return 1
}

reboot_pending() {
  thermal_overlay_pending && return 0
  command -v zram_reboot_pending >/dev/null 2>&1 && zram_reboot_pending && return 0
  return 1
}

print_reboot_status() {
  if reboot_pending; then
    msg "  Reboot:            REQUIRED (staged changes not live yet)"
  else
    msg "  Reboot:            not needed"
  fi
}

print_reboot_notice() {
  if reboot_pending; then
    msg ""
    ui_rule
    msg "! REBOOT REQUIRED to apply changes"
    thermal_overlay_pending && msg "  - Thermal / Recovery overlay staged"
    command -v zram_reboot_pending >/dev/null 2>&1 && zram_reboot_pending && msg "  - ZRAM fstab changed"
    ui_rule
  fi
}
