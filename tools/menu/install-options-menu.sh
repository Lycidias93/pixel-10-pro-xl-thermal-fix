#!/system/bin/sh
set -eu

MODULE_ID="${MODULE_ID:-pixel-10-pro-xl-thermal-fix}"
MODDIR="${MODDIR:-${0%/*}/..}"
CONFIG_DIR="${THERMAL_CONFIG_DIR:-/data/adb/$MODULE_ID}"
CONFIG_FILE="$CONFIG_DIR/config.env"

mkdir -p "$CONFIG_DIR" 2>/dev/null || true
touch "$CONFIG_FILE" 2>/dev/null || true
chmod 0600 "$CONFIG_FILE" 2>/dev/null || true

[ -s "$MODDIR/tools/menu/menu-cycle.sh" ] && . "$MODDIR/tools/menu/menu-cycle.sh" || exit 0
POLICY_HELPER="$MODDIR/tools/core/outdoor-runtime-policy.sh"
LAYOUT_HELPER="$MODDIR/tools/core/thermal-layout.sh"
[ -s "$POLICY_HELPER" ] && . "$POLICY_HELPER" || exit 23
[ -s "$LAYOUT_HELPER" ] && . "$LAYOUT_HELPER" || exit 24

POLICY_DEVICE="${THERMAL_DEVICE:-$(getprop ro.product.device 2>/dev/null || true)}"
POLICY_ANDROID="${THERMAL_ANDROID:-$(getprop ro.build.version.release 2>/dev/null || true)}"
POLICY_BUILD="${THERMAL_BUILD_ID:-$(getprop ro.build.id 2>/dev/null || true)}"
[ -n "$POLICY_DEVICE" ] || POLICY_DEVICE=unknown
[ -n "$POLICY_ANDROID" ] || POLICY_ANDROID=unknown
[ -n "$POLICY_BUILD" ] || POLICY_BUILD=unknown
POLICY_MAX_DELTA="$(thermal_outdoor_max_delta "$POLICY_DEVICE" "$POLICY_ANDROID" "$POLICY_BUILD")" || POLICY_MAX_DELTA=0
POLICY_EVIDENCE="$(thermal_outdoor_policy_evidence "$POLICY_DEVICE" "$POLICY_ANDROID" "$POLICY_BUILD")" || POLICY_EVIDENCE=stock_only_no_nonstock_runtime_evidence
POLICY_EXPERIMENTAL=no
if thermal_outdoor_experimental_platform "$POLICY_DEVICE" "$POLICY_ANDROID"; then
  POLICY_EXPERIMENTAL=yes
fi
DEVICE_FAMILY="$(thermal_device_family "$POLICY_DEVICE")"
case "$DEVICE_FAMILY" in pixel11|pixel10) ;; *) DEVICE_FAMILY=pixel10 ;; esac

cfg_get() {
  _key="$1"
  [ -r "$CONFIG_FILE" ] || return 0
  grep -E "^${_key}=" "$CONFIG_FILE" 2>/dev/null \
    | tail -n 1 \
    | sed "s/^${_key}=//" \
    | tr -d '\r'
}

cfg_set() {
  _key="$1"
  _value="$2"
  _tmp="${CONFIG_FILE}.tmp.$$"
  touch "$CONFIG_FILE" 2>/dev/null || true
  grep -v "^${_key}=" "$CONFIG_FILE" 2>/dev/null > "$_tmp" || true
  printf '%s=%s\n' "$_key" "$_value" >> "$_tmp"
  mv "$_tmp" "$CONFIG_FILE"
  chmod 0600 "$CONFIG_FILE" 2>/dev/null || true
}

cfg_unset() {
  _key="$1"
  _tmp="${CONFIG_FILE}.tmp.$$"
  touch "$CONFIG_FILE" 2>/dev/null || true
  grep -v "^${_key}=" "$CONFIG_FILE" 2>/dev/null > "$_tmp" || true
  mv "$_tmp" "$CONFIG_FILE"
  chmod 0600 "$CONFIG_FILE" 2>/dev/null || true
}

ptune_present() {
  for _dir in /data/adb/modules/ptune /data/adb/modules_update/ptune; do
    [ -f "$_dir/module.prop" ] || continue
    grep -q '^id=ptune$' "$_dir/module.prop" 2>/dev/null || continue
    [ -e "$_dir/remove" ] && continue
    printf '%s\n' "$_dir"
    return 0
  done
  return 1
}

has_remembered() {
  _saved_family="$(cfg_get LAST_INSTALL_OPTION_FAMILY)"
  if [ "$DEVICE_FAMILY" = pixel11 ] && [ "$_saved_family" != pixel11 ]; then
    return 1
  fi
  if [ -n "$_saved_family" ] && [ "$_saved_family" != "$DEVICE_FAMILY" ]; then
    return 1
  fi
  for _key in \
    LAST_THERMAL_OUTDOOR_PROFILE \
    LAST_THERMAL_POLLING_MODE \
    LAST_PIXEL11_HYSTERESIS_MODE \
    PIXEL11_HYSTERESIS_MODE \
    LAST_PTUNE_OVERRIDE \
    LAST_DEBUG_MODE \
    LAST_ZRAM_100P \
    LAST_LMKD_SWAP_LOW_RELOAD \
    LAST_INSTALL_SUPPORT_SNAPSHOT \
    LMKD_SWAP_LOW_RELOAD \
    INSTALL_SUPPORT_SNAPSHOT \
    THERMAL_OUTDOOR_PROFILE \
    THERMAL_POLLING_MODE \
    ENABLE_ZRAM_100P \
    ZRAM_PAGE_CLUSTER_MODE; do
    [ -n "$(cfg_get "$_key")" ] && return 0
  done
  return 1
}

normalize_profile() {
  case "$1" in
    outdoor-safe|outdoor-plus|outdoor-extended) printf '%s\n' "$1" ;;
    *) printf '%s\n' stock ;;
  esac
}

cap_profile() {
  _requested="$(normalize_profile "$1")"
  _delta="$(thermal_outdoor_profile_delta "$_requested")" || _delta=0
  if [ "$_delta" -le "$POLICY_MAX_DELTA" ]; then
    printf '%s\n' "$_requested"
  else
    thermal_outdoor_profile_for_delta "$POLICY_MAX_DELTA" 2>/dev/null || printf '%s\n' stock
  fi
}

profile_policy_label() {
  _delta="$1"
  _label="$2"
  if [ "$_delta" -le "$POLICY_MAX_DELTA" ]; then
    printf '%s\n' "$_label"
  else
    printf '%s\n' "$_label blocked"
  fi
}

profile_target() {
  case "$1" in
    outdoor-safe) printf '%s\n' outdoor_safe ;;
    outdoor-plus) printf '%s\n' outdoor_plus ;;
    outdoor-extended) printf '%s\n' outdoor_extended ;;
    *) printf '%s\n' stock ;;
  esac
}

profile_risk() {
  case "$1" in
    outdoor-safe|outdoor-plus) printf '%s\n' explicit_user_enable ;;
    outdoor-extended) printf '%s\n' explicit_user_enable_extended ;;
    *) printf '%s\n' disabled_or_stock_selected ;;
  esac
}

profile_at() {
  case "$1" in
    1) printf '%s\n' outdoor-safe ;;
    2) printf '%s\n' outdoor-plus ;;
    3) printf '%s\n' outdoor-extended ;;
    *) printf '%s\n' stock ;;
  esac
}

profile_label() {
  case "$1" in
    outdoor-safe) printf '%s\n' 'Outdoor Safe' ;;
    outdoor-plus) printf '%s\n' 'Outdoor Plus' ;;
    outdoor-extended) printf '%s\n' 'Outdoor Extended' ;;
    *) printf '%s\n' 'Stock thermal' ;;
  esac
}

apply_profile() {
  _requested="$(normalize_profile "$1")"
  _profile="$(cap_profile "$_requested")"
  if [ "$_profile" != "$_requested" ]; then
    mc_msg "! $_requested blocked on $POLICY_BUILD"
    mc_msg "! Using $_profile (max delta $POLICY_MAX_DELTA)"
  fi
  cfg_set THERMAL_OUTDOOR_REQUESTED_PROFILE "$_requested"
  cfg_set THERMAL_OUTDOOR_PROFILE "$_profile"
  cfg_set THERMAL_OUTDOOR_TARGET "$(profile_target "$_profile")"
  cfg_set THERMAL_OUTDOOR_RISK_ACK "$(profile_risk "$_profile")"
  cfg_set THERMAL_OUTDOOR_PROFILE_SOURCE install_options_runtime_policy_v3
  cfg_set THERMAL_OUTDOOR_MAX_ADMITTED_DELTA "$POLICY_MAX_DELTA"
  cfg_set THERMAL_OUTDOOR_POLICY_EVIDENCE "$POLICY_EVIDENCE"
  cfg_set LAST_THERMAL_OUTDOOR_PROFILE "$_profile"
}

apply_polling() {
  case "$1" in stock) _polling=stock ;; *) _polling=mod ;; esac
  cfg_set THERMAL_POLLING_MODE "$_polling"
  cfg_set THERMAL_POLLING_EFFECTIVE "$_polling"
  cfg_set LAST_THERMAL_POLLING_MODE "$_polling"
}

apply_pixel11_hysteresis() {
  case "$1" in
    mod|combined) _mode=combined ;;
    hysteresis|max-release-step|stock) _mode="$1" ;;
    *) _mode=stock ;;
  esac
  cfg_set PIXEL11_HYSTERESIS_MODE "$_mode"
  cfg_set LAST_PIXEL11_HYSTERESIS_MODE "$_mode"
}

pin_pixel11_legacy_controls() {
  apply_polling stock
  apply_ptune 0
  apply_lmkd_reload 0
  cfg_set ZRAM_EMERALD_OC 0
  cfg_set ZRAM_EH_RISK_ACK none
  cfg_unset PIXEL11_PASSIVE_MODE
  cfg_unset PIXEL11_PASSIVE_TARGET_MS
  cfg_unset LAST_PIXEL11_PASSIVE_MODE
  cfg_set THERMAL_POLLING_POLICY stock_classic_polling_disabled_pixel11
}

apply_ptune() {
  if [ "$DEVICE_FAMILY" = pixel11 ]; then
    cfg_set PTUNE_OVERRIDE_MENU off
    cfg_set ALLOW_THERMAL_WITH_PTUNE 0
    cfg_set RISK_ACK_PTUNE_THERMAL_COLLISION none
    cfg_set LAST_PTUNE_OVERRIDE 0
    cfg_set PTUNE_OVERRIDE_POLICY blocked_pixel11_family
    return 0
  fi
  if [ "$POLICY_EXPERIMENTAL" = yes ]; then
    cfg_set PTUNE_OVERRIDE_MENU off
    cfg_set ALLOW_THERMAL_WITH_PTUNE 0
    cfg_set RISK_ACK_PTUNE_THERMAL_COLLISION none
    cfg_set LAST_PTUNE_OVERRIDE 0
    cfg_set PTUNE_OVERRIDE_POLICY blocked_experimental_platform
    return 0
  fi
  cfg_set PTUNE_OVERRIDE_POLICY available_guarded
  case "$1" in
    1)
      cfg_set PTUNE_OVERRIDE_MENU on
      cfg_set ALLOW_THERMAL_WITH_PTUNE 1
      cfg_set RISK_ACK_PTUNE_THERMAL_COLLISION I_UNDERSTAND_BOOTLOOP_RISK
      cfg_set LAST_PTUNE_OVERRIDE 1
    ;;
    *)
      cfg_set PTUNE_OVERRIDE_MENU off
      cfg_set ALLOW_THERMAL_WITH_PTUNE 0
      cfg_set RISK_ACK_PTUNE_THERMAL_COLLISION none
      cfg_set LAST_PTUNE_OVERRIDE 0
    ;;
  esac
}

apply_debug() {
  case "$1" in
    0|silent)
      cfg_set DEBUG_MODE 0
      cfg_set debug_mode 0
      cfg_set LAST_DEBUG_MODE silent
    ;;
    *)
      cfg_set DEBUG_MODE 1
      cfg_set debug_mode 1
      cfg_set LAST_DEBUG_MODE verbose
    ;;
  esac
}

apply_support_snapshot() {
  case "$1" in
    1|enabled|collect)
      cfg_set INSTALL_SUPPORT_SNAPSHOT 1
      cfg_set LAST_INSTALL_SUPPORT_SNAPSHOT enabled
    ;;
    *)
      cfg_set INSTALL_SUPPORT_SNAPSHOT 0
      cfg_set LAST_INSTALL_SUPPORT_SNAPSHOT disabled
    ;;
  esac
}

apply_zram() {
  case "$1" in
    0|disabled)
      cfg_set ENABLE_ZRAM_100P 0
      cfg_set ZRAM_EMERALD_OC 0
      cfg_set ZRAM_RESTART_MMD 0
      cfg_set ZRAM_RISK_ACK disabled_by_user
      cfg_set ZRAM_EH_RISK_ACK disabled_by_user
      cfg_set LAST_ZRAM_100P disabled
      cfg_set LMKD_SWAP_LOW_RELOAD 0
      cfg_set LMKD_SWAP_LOW_RISK_ACK none
      cfg_set LAST_LMKD_SWAP_LOW_RELOAD disabled
      apply_page_cluster_choice stock
    ;;
    enabled_max_lock)
      cfg_set ENABLE_ZRAM_100P 1
      cfg_set ZRAM_EMERALD_OC 1
      cfg_set ZRAM_RESTART_MMD 1
      cfg_set ZRAM_RISK_ACK explicit_user_enable
      cfg_set ZRAM_EH_RISK_ACK explicit_user_enable_max_lock
      cfg_set LAST_ZRAM_100P enabled_max_lock
    ;;
    *)
      cfg_set ENABLE_ZRAM_100P 1
      cfg_set ZRAM_EMERALD_OC 0
      cfg_set ZRAM_RESTART_MMD 1
      cfg_set ZRAM_RISK_ACK explicit_user_enable
      cfg_set ZRAM_EH_RISK_ACK none
      cfg_set LAST_ZRAM_100P enabled_standard
    ;;
  esac
}

apply_page_cluster_choice() {
  case "$1" in
    zero)
      if [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ] && [ "$(cfg_get ZRAM_RISK_ACK)" = explicit_user_enable ]; then
        cfg_set ZRAM_PAGE_CLUSTER_MODE zero
        cfg_set ZRAM_PAGE_CLUSTER_RISK_ACK explicit_user_zero
      else
        cfg_set ZRAM_PAGE_CLUSTER_MODE stock
        cfg_set ZRAM_PAGE_CLUSTER_RISK_ACK none
      fi
    ;;
    *)
      cfg_set ZRAM_PAGE_CLUSTER_MODE stock
      cfg_set ZRAM_PAGE_CLUSTER_RISK_ACK none
    ;;
  esac
}

apply_lmkd_reload() {
  case "$1" in
    1|enabled)
      if [ "$(cfg_get ENABLE_ZRAM_100P)" != 1 ] || [ "$(cfg_get ZRAM_RISK_ACK)" != explicit_user_enable ]; then
        cfg_set LMKD_SWAP_LOW_RELOAD 0
        cfg_set LMKD_SWAP_LOW_RISK_ACK none
        cfg_set LAST_LMKD_SWAP_LOW_RELOAD disabled
        return 0
      fi
      cfg_set LMKD_SWAP_LOW_RELOAD 1
      cfg_set LMKD_SWAP_LOW_RISK_ACK explicit_user_reload
      cfg_set LAST_LMKD_SWAP_LOW_RELOAD enabled
    ;;
    *)
      cfg_set LMKD_SWAP_LOW_RELOAD 0
      cfg_set LMKD_SWAP_LOW_RISK_ACK none
      cfg_set LAST_LMKD_SWAP_LOW_RELOAD disabled
    ;;
  esac
}

record_ptune_presence() {
  _ptune_path="$(ptune_present 2>/dev/null || true)"
  if [ -n "$_ptune_path" ]; then
    cfg_set PTUNE_CONFLICT present
    cfg_set PTUNE_CONFLICT_PATH "$_ptune_path"
  else
    cfg_set PTUNE_CONFLICT none
    cfg_set PTUNE_CONFLICT_PATH none
  fi
}

mark_single_pass_complete() {
  cfg_set INSTALL_OPTION_FAMILY "$DEVICE_FAMILY"
  cfg_set LAST_INSTALL_OPTION_FAMILY "$DEVICE_FAMILY"
  cfg_set INSTALL_OPTIONS_MENU_VERSION single_pass_v5_family_zram
  cfg_set INSTALL_MENU_PROCESS_COUNT 1
  cfg_set INSTALL_OPTIONS_CONFIRMED 1
}

zram_summary_label() {
  _z="$(cfg_get LAST_ZRAM_100P)"
  case "$_z" in
    disabled) printf '%s\n' 'disabled' ;;
    enabled_max_lock) printf '%s\n' 'enabled (EH max lock; more power/heat)' ;;
    *) printf '%s\n' 'enabled (adaptive; recommended)' ;;
  esac
}

print_summary() {
  mc_msg ""
  mc_msg "Install choices"
  mc_msg "Family: $DEVICE_FAMILY"
  if [ "$DEVICE_FAMILY" = pixel11 ]; then
    mc_msg "Recovery control: $(cfg_get PIXEL11_HYSTERESIS_MODE)"
    mc_msg "Classic PollingDelay: stock"
    mc_msg "Thermal: $(profile_label "$(cfg_get THERMAL_OUTDOOR_PROFILE)")"
    mc_msg "Thermal max delta: $POLICY_MAX_DELTA"
    mc_msg "ZRAM: $(zram_summary_label)"
    if [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ]; then
      mc_msg "page-cluster: $(cfg_get ZRAM_PAGE_CLUSTER_MODE)"
    else
      mc_msg "page-cluster: stock"
    fi
    if [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ]; then
      mc_msg "page-cluster: $(cfg_get ZRAM_PAGE_CLUSTER_MODE)"
    else
      mc_msg "page-cluster: stock"
    fi
    mc_msg "Memory Killer: stock (Pixel 11 family)"
    mc_msg "pTune: unavailable (Pixel 11 family)"
  else
    mc_msg "Polling: $(cfg_get THERMAL_POLLING_MODE)"
    mc_msg "Thermal: $(profile_label "$(cfg_get THERMAL_OUTDOOR_PROFILE)")"
    mc_msg "Thermal max delta: $POLICY_MAX_DELTA"
    mc_msg "ZRAM: $(zram_summary_label)"
    if [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ]; then
      mc_msg "Memory Killer 1%: $(cfg_get LAST_LMKD_SWAP_LOW_RELOAD)"
    else
      mc_msg "Memory Killer: unavailable (ZRAM disabled)"
    fi
    mc_msg "pTune: $(cfg_get PTUNE_OVERRIDE_MENU)"
    mc_msg "pTune policy: $(cfg_get PTUNE_OVERRIDE_POLICY)"
  fi
  mc_msg "Debug: $(cfg_get LAST_DEBUG_MODE)"
  mc_msg "Support snapshot: $(cfg_get LAST_INSTALL_SUPPORT_SNAPSHOT)"
  mc_msg "Single menu process: yes"
  mc_msg "----------------------------------------"
}

apply_last_settings() {
  cfg_set THERMAL_SETTINGS_MODE last
  cfg_set USE_LAST_FALLBACK none
  cfg_set INSTALL_OPTION_FAMILY "$DEVICE_FAMILY"
  record_ptune_presence

  _profile="$(cfg_get LAST_THERMAL_OUTDOOR_PROFILE)"
  [ -n "$_profile" ] || _profile="$(cfg_get THERMAL_OUTDOOR_PROFILE)"
  apply_profile "$_profile"

  if [ "$DEVICE_FAMILY" = pixel11 ]; then
    _hys="$(cfg_get LAST_PIXEL11_HYSTERESIS_MODE)"
    [ -n "$_hys" ] || _hys="$(cfg_get PIXEL11_HYSTERESIS_MODE)"
    [ -n "$_hys" ] || _hys=combined
    apply_pixel11_hysteresis "$_hys"

    pin_pixel11_legacy_controls
  else
    _polling="$(cfg_get LAST_THERMAL_POLLING_MODE)"
    [ -n "$_polling" ] || _polling="$(cfg_get THERMAL_POLLING_MODE)"
    apply_polling "$_polling"

    _ptune="$(cfg_get LAST_PTUNE_OVERRIDE)"
    [ -n "$_ptune" ] || _ptune="$(cfg_get ALLOW_THERMAL_WITH_PTUNE)"
    apply_ptune "$_ptune"
  fi

  _debug="$(cfg_get LAST_DEBUG_MODE)"
  [ -n "$_debug" ] || _debug="$(cfg_get DEBUG_MODE)"
  apply_debug "$_debug"

  _snapshot="$(cfg_get LAST_INSTALL_SUPPORT_SNAPSHOT)"
  [ -n "$_snapshot" ] || _snapshot=disabled
  apply_support_snapshot "$_snapshot"

  _zram="$(cfg_get LAST_ZRAM_100P)"
  [ -n "$_zram" ] || _zram="$(cfg_get ENABLE_ZRAM_100P)"
  apply_zram "$_zram"

  _page_cluster="$(cfg_get ZRAM_PAGE_CLUSTER_MODE)"
  [ -n "$_page_cluster" ] || _page_cluster=stock
  apply_page_cluster_choice "$_page_cluster"

  if [ "$DEVICE_FAMILY" = pixel11 ]; then
    apply_lmkd_reload 0
  elif [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ] && [ "$(cfg_get ZRAM_RISK_ACK)" = explicit_user_enable ]; then
    _lmkd="$(cfg_get LAST_LMKD_SWAP_LOW_RELOAD)"
    [ -n "$_lmkd" ] || _lmkd=disabled
    apply_lmkd_reload "$_lmkd"
  else
    apply_lmkd_reload 0
  fi

  mark_single_pass_complete
  mc_msg ""
  mc_msg "Use last settings"
  print_summary
  exit 0
}

remember_index=1
has_remembered && remember_index=0
mc_cycle2 "Remember Settings" "Use last" "Fresh choices" "$remember_index"

if [ "$MC_INDEX" = 0 ] && has_remembered; then
  apply_last_settings
fi

if [ "$MC_INDEX" = 0 ]; then
  cfg_set USE_LAST_FALLBACK no_saved_settings
  mc_msg ""
  mc_msg "No saved settings"
  mc_msg "Opening fresh choices"
fi

cfg_set THERMAL_SETTINGS_MODE fresh
cfg_set INSTALL_OPTION_FAMILY "$DEVICE_FAMILY"
record_ptune_presence

if [ "$DEVICE_FAMILY" = pixel11 ]; then
  recovery_hys_index=1
  recovery_mrs_index=1
  case "$(cfg_get LAST_PIXEL11_HYSTERESIS_MODE)" in
    stock) recovery_hys_index=0; recovery_mrs_index=0 ;;
    hysteresis) recovery_hys_index=1; recovery_mrs_index=0 ;;
    max-release-step) recovery_hys_index=0; recovery_mrs_index=1 ;;
    mod|combined|"") recovery_hys_index=1; recovery_mrs_index=1 ;;
    *) recovery_hys_index=0; recovery_mrs_index=0 ;;
  esac
  mc_cycle2 "Recovery · HotHysteresis" "Disabled" "Enabled" "$recovery_hys_index"
  [ "$MC_INDEX" = 1 ] && recovery_hys=1 || recovery_hys=0
  mc_cycle2 "Recovery · MaxReleaseStep" "Disabled" "Enabled" "$recovery_mrs_index"
  [ "$MC_INDEX" = 1 ] && recovery_mrs=1 || recovery_mrs=0
  case "$recovery_hys:$recovery_mrs" in
    0:0) apply_pixel11_hysteresis stock ;;
    1:0) apply_pixel11_hysteresis hysteresis ;;
    0:1) apply_pixel11_hysteresis max-release-step ;;
    1:1) apply_pixel11_hysteresis combined ;;
  esac

  thermal_index=0
  mc_cycle2 "Thermal Profile max+$POLICY_MAX_DELTA" "Stock" "Outdoor Safe +1C" "$thermal_index"
  [ "$MC_INDEX" = 1 ] && apply_profile outdoor-safe || apply_profile stock

  zram_index=0
  mc_cycle2 "ZRAM 100%" "Disabled" "Enabled" "$zram_index"
  if [ "$MC_INDEX" = 0 ]; then
    apply_zram disabled
  else
    apply_zram enabled_standard
    cfg_set ZRAM_EMERALD_OC 0
    cfg_set ZRAM_EH_RISK_ACK none

    page_cluster_index=0
    [ "$(cfg_get ZRAM_PAGE_CLUSTER_MODE)" = zero ] && page_cluster_index=1
    mc_cycle2 "ZRAM page-cluster" "Stock" "EXPERIMENTAL 0 (post-Bootguard)" "$page_cluster_index"
    [ "$MC_INDEX" = 1 ] && apply_page_cluster_choice zero || apply_page_cluster_choice stock
  fi

  pin_pixel11_legacy_controls

  debug_index=1
  mc_cycle2 "Debug Logging" "Silent" "Verbose" "$debug_index"
  [ "$MC_INDEX" = 0 ] && apply_debug 0 || apply_debug 1

  snapshot_index=0
  mc_cycle2 "Support Snapshot (read-only)" "Skip" "Collect after install" "$snapshot_index"
  [ "$MC_INDEX" = 1 ] && apply_support_snapshot 1 || apply_support_snapshot 0

  mark_single_pass_complete
  print_summary
  exit 0
fi

polling_index=0
mc_cycle2 "Polling Mode" "Mod values" "Stock values" "$polling_index"
[ "$MC_INDEX" = 1 ] && apply_polling stock || apply_polling mod

safe_label="$(profile_policy_label 1 'Outdoor Safe')"
plus_label="$(profile_policy_label 2 'Outdoor Plus')"
ext_label="$(profile_policy_label 3 'Outdoor Ext')"
mc_cycle4 \
  "Thermal Profile max+$POLICY_MAX_DELTA" \
  "Stock" \
  "$safe_label" \
  "$plus_label" \
  "$ext_label" \
  0
apply_profile "$(profile_at "$MC_INDEX")"

zram_index=1
mc_cycle2 "ZRAM 100%" "Disabled" "Enabled" "$zram_index"
if [ "$MC_INDEX" = 0 ]; then
  apply_zram disabled
else
  oc_index=0
  mc_cycle2 "Emerald Hill mode" "Adaptive (daily default)" "EXPERIMENTAL max lock (heat/battery)" "$oc_index"
  if [ "$MC_INDEX" = 0 ]; then
    apply_zram enabled_standard
  else
    apply_zram enabled_max_lock
  fi

  page_cluster_index=0
  [ "$(cfg_get ZRAM_PAGE_CLUSTER_MODE)" = zero ] && page_cluster_index=1
  mc_cycle2 "ZRAM page-cluster" "Stock" "EXPERIMENTAL 0 (post-Bootguard)" "$page_cluster_index"
  [ "$MC_INDEX" = 1 ] && apply_page_cluster_choice zero || apply_page_cluster_choice stock

  lmkd_index=0
  mc_cycle2 "Memory Killer" "Stock" "EXPERIMENTAL 1%" "$lmkd_index"
  [ "$MC_INDEX" = 1 ] && apply_lmkd_reload 1 || apply_lmkd_reload 0
fi

if [ "$POLICY_EXPERIMENTAL" = yes ]; then
  apply_ptune 0
  mc_msg "pTune Override: unavailable on experimental vNext target"
else
  ptune_index=1
  mc_cycle2 "pTune Override" "Override ON" "Override OFF" "$ptune_index"
  [ "$MC_INDEX" = 0 ] && apply_ptune 1 || apply_ptune 0
fi

debug_index=1
mc_cycle2 "Debug Logging" "Silent" "Verbose" "$debug_index"
[ "$MC_INDEX" = 0 ] && apply_debug 0 || apply_debug 1

snapshot_index=0
mc_cycle2 "Support Snapshot (read-only)" "Skip" "Collect after install" "$snapshot_index"
[ "$MC_INDEX" = 1 ] && apply_support_snapshot 1 || apply_support_snapshot 0

mark_single_pass_complete
print_summary
exit 0
