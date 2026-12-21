#!/system/bin/sh
# Shared helpers, volume-key UI, config, Bootguard, and badge updater for V3.

MODULE_ID="${MODULE_ID:-pixel-10-pro-xl-thermal-fix}"
MODDIR="${MODDIR:-/data/adb/modules/$MODULE_ID}"
DATA_DIR="${MINI11_DATA_DIR:-/data/adb/$MODULE_ID}"
CONFIG_FILE="${MINI11_CONFIG_FILE:-$DATA_DIR/config.env}"
GUARD_DIR="${MINI11_GUARD_DIR:-$MODDIR/guard}"
LOG_FILE="$GUARD_DIR/v3.log"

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

is_pixel11() {
  case "${1:-$(device_codename)}" in
    cubs|grizzly|kodiak|yogi) return 0 ;;
    *) return 1 ;;
  esac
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

update_badges() {
  [ -r "$MODDIR/module.prop" ] || return 0
  _g='🟢'; _y='🟡'; _r='🔴'; _w='⚪'

  _hys="$(cfg_get RECOVERY_HYSTERESIS)"; [ -n "$_hys" ] || _hys=0
  _mrs="$(cfg_get RECOVERY_MAX_RELEASE_STEP)"; [ -n "$_mrs" ] || _mrs=0
  _rdis="$(cfg_get RECOVERY_DISABLED)"; [ -n "$_rdis" ] || _rdis=0

  if [ "$_rdis" = 1 ]; then
    _r_txt="$_r Disabled"
  elif [ "$_hys" = 1 ] && [ "$_mrs" = 1 ]; then
    _r_txt="$_g Combined"
  elif [ "$_hys" = 1 ]; then
    _r_txt="$_g HotHysteresis"
  elif [ "$_mrs" = 1 ]; then
    _r_txt="$_g MaxReleaseStep"
  else
    _r_txt="$_w Stock"
  fi

  _z="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_z" ] || _z=0
  _pc="$(cfg_get ZRAM_PAGE_CLUSTER_ZERO)"; [ -n "$_pc" ] || _pc=0
  _lmk="$(cfg_get LMKD_SWAP_LOW_1PCT)"; [ -n "$_lmk" ] || _lmk=0

  if [ "$_z" = 1 ]; then
    if grep -Eq '(^|[[:space:]])(/dev/block/zram|/dev/zram|zram)[0-9]+[[:space:]]' /proc/swaps 2>/dev/null &&
       [ "$(cat /sys/block/zram0/disksize 2>/dev/null || printf 0)" -gt 0 ] 2>/dev/null; then
      _z_txt="$_g 100%"
    else
      _z_txt="$_y 100% pending"
    fi
  else
    _z_txt="$_w Off"
  fi

  if [ "$_z" = 1 ] && [ "$_pc" = 1 ]; then
    if [ "$(tr -d '\r\n' < /proc/sys/vm/page-cluster 2>/dev/null || true)" = 0 ]; then
      _pc_txt="$_g 0"
    else
      _pc_txt="$_y 0 pending"
    fi
  else
    _pc_txt="$_w Stock"
  fi

  if [ "$_z" = 1 ] && [ "$_lmk" = 1 ]; then
    if [ "$(getprop ro.lmk.swap_free_low_percentage 2>/dev/null || true)" = 1 ]; then
      _lmk_txt="$_g 1%"
    else
      _lmk_txt="$_y 1% pending"
    fi
  else
    _lmk_txt="$_w Stock"
  fi

  _desc="Recovery $_r_txt | ZRAM $_z_txt | PageCluster $_pc_txt | LMKD $_lmk_txt"
  _tmp="$MODDIR/module.prop.tmp.$$"
  awk -v d="description=$_desc" 'BEGIN{done=0} /^description=/{print d; done=1; next} {print} END{if(!done) print d}' \
    "$MODDIR/module.prop" > "$_tmp" 2>/dev/null && mv "$_tmp" "$MODDIR/module.prop" 2>/dev/null || rm -f "$_tmp" 2>/dev/null || true
}
