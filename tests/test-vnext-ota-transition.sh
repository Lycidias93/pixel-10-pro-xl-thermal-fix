#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
transition="$repo_root/tools/core/platform-transition.sh"
bootguard="$repo_root/tools/bootguard/bootguard-lib.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

sh -n "$transition"
sh -n "$bootguard"

make_case() {
  local name="$1"
  local experimental="$2"
  local mod="$tmp/$name/module"
  local data="$tmp/$name/data"
  local cfg="$data/config.env"
  mkdir -p "$mod/system/vendor/etc" "$mod/guard" "$data/originals/mustang/BUILD.NEW/vendor/etc" "$data/validation"
  printf '%s\n' 'version=2.1.0-alpha.1' 'versionCode=1016250' > "$mod/module.prop"
  printf '%s\n' \
    'device=mustang' \
    'android=17' \
    'build_id=BUILD.NEW' \
    'incremental=100' \
    'fingerprint=google/mustang/old' > "$mod/install-state.txt"
  printf '%s\n' "THERMAL_DISABLED=0" "VNEXT_EXPERIMENTAL_PLATFORM=$experimental" > "$cfg"
  printf '%s\n' old > "$mod/system/vendor/etc/thermal_info_config.json"
  printf '%s\n' old > "$mod/system/vendor/etc/thermal_info_config_charge.json"
  printf '%s\n' old > "$mod/system/vendor/etc/thermal_info_config_throttling.json"
  printf '%s\n' old > "$mod/system/vendor/etc/thermal_info_config_lpm.json"
  printf '%s\n' keep > "$mod/system/vendor/etc/unrelated.conf"
  printf '%s\n' stale > "$data/originals/mustang/BUILD.NEW/vendor/etc/cache"
  printf '%s\n' stale > "$data/validation/state.env"
  printf '%s\n' "$mod|$data|$cfg"
}

run_transition_case() {
  local name="$1"
  local experimental="$2"
  local expected_reinstall="$3"
  local tuple
  tuple="$(make_case "$name" "$experimental")"
  local mod="${tuple%%|*}"
  local rest="${tuple#*|}"
  local data="${rest%%|*}"
  local cfg="${rest#*|}"

  MODDIR="$mod" THERMAL_DATA_ROOT="$data" CONFIG_FILE="$cfg" \
  THERMAL_DEVICE=mustang THERMAL_ANDROID=17 THERMAL_BUILD_ID=BUILD.NEW \
  THERMAL_INCREMENTAL=101 THERMAL_FINGERPRINT=google/mustang/new \
    sh "$transition" prepare > "$tmp/$name/transition.out"

  grep -q '^PLATFORM_TRANSITION_REASON=incremental_changed$' "$tmp/$name/transition.out"
  grep -q '^transition_pending=yes$' "$mod/guard/platform-transition.env"
  grep -q '^phase=prepared$' "$mod/guard/platform-transition.env"
  grep -q '^THERMAL_DISABLED=1$' "$cfg"
  grep -q "^REINSTALL_REQUIRED=$expected_reinstall$" "$mod/guard/reinstall_required"
  [[ -f "$mod/system/vendor/etc/unrelated.conf" ]]
  [[ ! -e "$mod/system/vendor/etc/thermal_info_config.json" ]]
  [[ ! -e "$mod/system/vendor/etc/thermal_info_config_charge.json" ]]
  [[ ! -e "$mod/system/vendor/etc/thermal_info_config_throttling.json" ]]
  [[ ! -e "$mod/system/vendor/etc/thermal_info_config_lpm.json" ]]
  [[ ! -e "$data/originals/mustang/BUILD.NEW/vendor/etc/cache" ]]
  [[ ! -e "$data/validation" ]]

  printf '%s\n' 0 > "$mod/guard/fail_count"
  cp "$mod/guard/platform-transition.env" "$mod/guard/pending_boot"
  if MODDIR="$mod" CONFIG_FILE="$cfg" sh "$bootguard" evaluate >/dev/null 2>&1; then
    printf 'FAIL transition_threshold_not_enforced case=%s\n' "$name"
    exit 20
  fi
  [[ -e "$mod/disable" ]]
  [[ -e "$mod/skip_mount" ]]
  grep -q '^automatic_bootguard_fail_count_1$' "$mod/guard/disabled_reason"
}

run_transition_case stable 0 no
run_transition_case experimental 1 no

# Verify complete() preserves reinstall_required while THERMAL_DISABLED=1 and clears it once re-enabled.
complete_mod="$tmp/complete-check/module"
complete_data="$tmp/complete-check/data"
complete_cfg="$complete_data/config.env"
mkdir -p "$complete_mod/guard" "$complete_data"
printf '%s\n' 'THERMAL_DISABLED=1' > "$complete_cfg"
printf '%s\n' 'REINSTALL_REQUIRED=yes' > "$complete_mod/guard/reinstall_required"
printf '%s\n' 'PROFILE_STALE_AFTER_OTA=yes' > "$complete_mod/guard/profile_stale_after_ota"
MODDIR="$complete_mod" THERMAL_DATA_ROOT="$complete_data" CONFIG_FILE="$complete_cfg" \
  THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_BUILD_ID=BUILD.NEW \
  sh "$transition" complete >/dev/null
grep -q '^REINSTALL_REQUIRED=yes$' "$complete_mod/guard/reinstall_required"
grep -q '^PROFILE_STALE_AFTER_OTA=yes$' "$complete_mod/guard/profile_stale_after_ota"

printf '%s\n' 'THERMAL_DISABLED=0' > "$complete_cfg"
MODDIR="$complete_mod" THERMAL_DATA_ROOT="$complete_data" CONFIG_FILE="$complete_cfg" \
  THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_BUILD_ID=BUILD.NEW \
  sh "$transition" complete >/dev/null
[[ ! -e "$complete_mod/guard/reinstall_required" ]]
[[ ! -e "$complete_mod/guard/profile_stale_after_ota" ]]

setup_g6_ota_case() {
  local name="$1" recovery="$2" polling="$3" outdoor="$4"
  local root="$tmp/$name"
  local mod="$root/module" data="$root/data" src="$root/source"
  local cfg="$data/config.env"
  mkdir -p "$mod/tools/core" "$mod/tools/bootguard" "$mod/tools/debug" "$mod/guard" "$mod/system/vendor/etc" "$data" "$src"
  for path in \
    tools/core/platform-transition.sh \
    tools/core/auto-profile-switch.sh \
    tools/core/supported-build.sh \
    tools/core/outdoor-runtime-policy.sh \
    tools/core/thermal-layout.sh \
    tools/core/patch-g6-performance-controls.sh \
    tools/core/patch-thermal-vnext-core.sh \
    tools/core/patch-thermal.sh \
    tools/core/verify-outdoor-delta.sh \
    tools/core/validation-state.sh \
    tools/core/patch-thermal-validated-vnext.sh \
    tools/core/patch-thermal-validated.sh \
    tools/bootguard/compat-check.sh \
    tools/bootguard/compat-check-vnext.sh \
    tools/debug/status-lib.sh; do
    cp "$repo_root/$path" "$mod/$path"
  done
  cp "$repo_root/supported_versions.json" "$mod/supported_versions.json"
  printf '%s\n' 'version=2.1.0-alpha.11' 'versionCode=1016261' > "$mod/module.prop"
  printf '%s\n' \
    'device=grizzly' \
    'android=17' \
    'build_id=CP4A.261105.040.D1' \
    'incremental=100' \
    'fingerprint=google/grizzly/old' > "$mod/install-state.txt"
  cat > "$cfg" <<CFG
THERMAL_DISABLED=0
THERMAL_POLLING_MODE=$polling
THERMAL_OUTDOOR_PROFILE=$outdoor
PIXEL11_HYSTERESIS_MODE=$recovery
VNEXT_EXPERIMENTAL_PLATFORM=0
CANARY_DIAGNOSTIC_MODE=0
AUTO_PROFILE_SWITCH=1
VNEXT_OTA_POLICY=automatic_stock_rematerialization
CFG

  cat > "$src/thermal_info_config.json" <<'JSON'
{
  "Include": ["thermal_info_config_common.json", "thermal_info_config_charge.json"],
  "Sensors": [
    {"Name": "ROOT-STOCK", "HotThreshold": [40], "PollingDelay": 300000}
  ]
}
JSON
  cat > "$src/thermal_info_config_charge.json" <<'JSON'
{
  "Sensors": [
    {"Name": "VIRTUAL-SKIN-CHARGE-WIRED", "HotThreshold": [34, 38, 43], "PassiveDelay": 7000, "PollingDelay": 300000}
  ]
}
JSON
  cat > "$src/thermal_info_config_common.json" <<'JSON'
{
  "Sensors": [
    {"Name": "VIRTUAL-SKIN", "HotThreshold": [39, 43, 45, 46.5, 52, 65], "HotHysteresis": [0, 1.9, 1.9, 1.9, 1.4, 1.9, 1.9], "PassiveDelay": 7000, "PollingDelay": 300000},
    {"Name": "VIRTUAL-SKIN-HINT", "HotThreshold": [39, 43, 45, 46.5, 52, 65], "HotHysteresis": [0, 1.9, 1.9, 1.9, 1.4, 1.9, 1.9], "PassiveDelay": 7000, "PollingDelay": 300000},
    {
      "Name": "VIRTUAL-SKIN-CPU-LIGHT-ODPM",
      "HotThreshold": [43], "HotHysteresis": [0, 0.0, 1.9, 0, 0, 0, 0], "PassiveDelay": 7000, "PollingDelay": 300000,
      "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}],
      "Profile": [{"Mode": "game", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]}]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-MID",
      "HotThreshold": [43], "HotHysteresis": [0, 0.0, 1.9, 0, 0, 0, 0], "PassiveDelay": 7000, "PollingDelay": 300000,
      "Profile": [
        {"Mode": "game", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]},
        {"Mode": "camera", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]}
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-ODPM",
      "HotThreshold": [43], "HotHysteresis": [0, 0.0, 1.9, 0, 0, 0, 0], "PassiveDelay": 7000, "PollingDelay": 300000,
      "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}],
      "Profile": [
        {"Mode": "game", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]},
        {"Mode": "camera", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]}
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-HIGH",
      "HotThreshold": [43], "HotHysteresis": [0, 0.0, 1.9, 0, 0, 0, 0], "PassiveDelay": 7000, "PollingDelay": 300000,
      "Profile": [
        {"Mode": "game", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]},
        {"Mode": "camera", "BindedCdevInfo": [{"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}]}
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-SOC",
      "HotThreshold": [43], "HotHysteresis": [0, 0.0, 1.9, 1.9, 1.9, 1.4, 1.9], "PassiveDelay": 7000, "PollingDelay": 300000,
      "BindedCdevInfo": [
        {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}, {"MaxReleaseStep": 1}
      ]
    }
  ]
}
JSON
}

# 1) Valid Pixel 11 OTA with MaxReleaseStep + Stock under umask 077 auto-rematerializes cleanly.
setup_g6_ota_case g6-ota-mrs max-release-step stock stock
mrs_mod="$tmp/g6-ota-mrs/module"
mrs_data="$tmp/g6-ota-mrs/data"
mrs_src="$tmp/g6-ota-mrs/source"
mrs_cfg="$mrs_data/config.env"
(
  umask 077
  export MODDIR="$mrs_mod" THERMAL_DATA_ROOT="$mrs_data" CONFIG_FILE="$mrs_cfg" THERMAL_CONFIG_FILE="$mrs_cfg"
  export THERMAL_SOURCE_DIR="$mrs_src" THERMAL_VENDOR_DIR="$mrs_src"
  export THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_SDK=37 THERMAL_BUILD_ID=CP4A.261205.008.B2
  export THERMAL_INCREMENTAL=16937301 THERMAL_FINGERPRINT=google/grizzly/new
  sh "$mrs_mod/tools/core/platform-transition.sh" prepare > "$tmp/g6-ota-mrs/prepare.out"
  sh "$mrs_mod/tools/core/auto-profile-switch.sh"
)
grep -q '^THERMAL_DISABLED=0$' "$mrs_cfg"
grep -q '^CANARY_DIAGNOSTIC_MODE=0$' "$mrs_cfg"
grep -q '^build_id=CP4A.261205.008.B2$' "$mrs_mod/install-state.txt"
grep -q '^incremental=16937301$' "$mrs_mod/install-state.txt"
grep -q '^fingerprint=google/grizzly/new$' "$mrs_mod/install-state.txt"
[[ -s "$mrs_mod/system/vendor/etc/thermal_info_config_common.json" ]]
[[ ! -e "$mrs_mod/guard/reinstall_required" ]]
if [[ "$(uname -s)" = Linux ]]; then
  [[ "$(stat -c '%a' "$mrs_mod/system/vendor/etc")" = 755 ]]
  [[ "$(stat -c '%a' "$mrs_mod/system/vendor/etc/thermal_info_config_common.json")" = 644 ]]
fi
MODDIR="$mrs_mod" THERMAL_DATA_ROOT="$mrs_data" CONFIG_FILE="$mrs_cfg" \
  THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_BUILD_ID=CP4A.261205.008.B2 \
  THERMAL_INCREMENTAL=16937301 THERMAL_FINGERPRINT=google/grizzly/new \
  sh "$mrs_mod/tools/core/platform-transition.sh" prepare | grep -q '^PLATFORM_TRANSITION=none$'

# 2) Valid Pixel 11 OTA with all-Stock stays Stock (stock-no-overlay, THERMAL_DISABLED=0).
setup_g6_ota_case g6-ota-stock stock stock stock
stk_mod="$tmp/g6-ota-stock/module"
stk_data="$tmp/g6-ota-stock/data"
stk_src="$tmp/g6-ota-stock/source"
stk_cfg="$stk_data/config.env"
(
  export MODDIR="$stk_mod" THERMAL_DATA_ROOT="$stk_data" CONFIG_FILE="$stk_cfg" THERMAL_CONFIG_FILE="$stk_cfg"
  export THERMAL_SOURCE_DIR="$stk_src" THERMAL_VENDOR_DIR="$stk_src"
  export THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_SDK=37 THERMAL_BUILD_ID=CP4A.261205.008.B2
  export THERMAL_INCREMENTAL=16937301 THERMAL_FINGERPRINT=google/grizzly/new
  sh "$stk_mod/tools/core/platform-transition.sh" prepare >/dev/null
  sh "$stk_mod/tools/core/auto-profile-switch.sh"
)
grep -q '^THERMAL_DISABLED=0$' "$stk_cfg"
[[ ! -e "$stk_mod/system/vendor/etc/thermal_info_config_common.json" ]]
grep -q '^build_id=CP4A.261205.008.B2$' "$stk_mod/install-state.txt"

# 3) Incompatible Pixel 11 OTA fails closed to THERMAL_DISABLED=1 and surfaces Recovery=Disabled.
setup_g6_ota_case g6-ota-bad max-release-step stock stock
bad_mod="$tmp/g6-ota-bad/module"
bad_data="$tmp/g6-ota-bad/data"
bad_src="$tmp/g6-ota-bad/source"
bad_cfg="$bad_data/config.env"
sed -i '0,/"MaxReleaseStep": 1/s//"MaxReleaseStep": 3/' "$bad_src/thermal_info_config_common.json"
(
  export MODDIR="$bad_mod" THERMAL_DATA_ROOT="$bad_data" CONFIG_FILE="$bad_cfg" THERMAL_CONFIG_FILE="$bad_cfg"
  export THERMAL_SOURCE_DIR="$bad_src" THERMAL_VENDOR_DIR="$bad_src"
  export THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_SDK=37 THERMAL_BUILD_ID=CP4A.261205.008.B2
  export THERMAL_INCREMENTAL=16937301 THERMAL_FINGERPRINT=google/grizzly/new
  sh "$bad_mod/tools/core/platform-transition.sh" prepare >/dev/null
  if sh "$bad_mod/tools/core/auto-profile-switch.sh" >/dev/null 2>&1; then
    echo 'FAIL incompatible_g6_ota_unexpectedly_passed'
    exit 21
  fi
)
grep -q '^THERMAL_DISABLED=1$' "$bad_cfg"
grep -q '^REINSTALL_REQUIRED=yes$' "$bad_mod/guard/reinstall_required"
grep -q '^profile_state=materialization_failed$' "$bad_mod/install-state.txt"
[[ ! -e "$bad_mod/system/vendor/etc/thermal_info_config_common.json" ]]
MODDIR="$bad_mod" THERMAL_DATA_ROOT="$bad_data" CONFIG_FILE="$bad_cfg" \
  THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_BUILD_ID=CP4A.261205.008.B2 \
  sh "$bad_mod/tools/core/platform-transition.sh" complete >/dev/null
grep -q '^REINSTALL_REQUIRED=yes$' "$bad_mod/guard/reinstall_required"
MODDIR="$bad_mod" THERMAL_ADB_ROOT="$tmp/g6-ota-bad" THERMAL_DATA_ROOT="$bad_data" \
  THERMAL_VENDOR_DIR="$bad_src" THERMAL_DEVICE=grizzly THERMAL_ANDROID=17 THERMAL_BUILD_ID=CP4A.261205.008.B2 \
  sh "$bad_mod/tools/debug/status-lib.sh" collect > "$tmp/g6-ota-bad/status.out"
grep -q '^RECOVERY_DISPLAY=Disabled$' "$bad_mod/guard/manager-status.env"
grep -q '^RECOVERY_ICON=🔴$' "$bad_mod/guard/manager-status.env"
grep -q '^THERMAL_DISPLAY=Disabled$' "$bad_mod/guard/manager-status.env"

# 3b) Experimental target (e.g. stallion) retains CANARY_DIAGNOSTIC_MODE=1 after OTA auto-rematerialization.
exp_mod="$tmp/exp-ota/module"
exp_data="$tmp/exp-ota/data"
exp_src="$tmp/exp-ota/source"
exp_cfg="$exp_data/config.env"
mkdir -p "$exp_mod/tools/core" "$exp_mod/guard" "$exp_mod/system/vendor/etc" "$exp_data" "$exp_src"
for path in \
  tools/core/platform-transition.sh \
  tools/core/auto-profile-switch.sh \
  tools/core/supported-build.sh \
  tools/core/outdoor-runtime-policy.sh \
  tools/core/thermal-layout.sh \
  tools/core/patch-thermal-vnext-core.sh \
  tools/core/patch-thermal.sh \
  tools/core/verify-outdoor-delta.sh \
  tools/core/validation-state.sh \
  tools/core/patch-thermal-validated-vnext.sh \
  tools/core/patch-thermal-validated.sh; do
  cp "$repo_root/$path" "$exp_mod/$path"
done
cp "$repo_root/supported_versions.json" "$exp_mod/supported_versions.json"
printf '%s\n' 'version=2.1.0-alpha.11' 'versionCode=1016261' > "$exp_mod/module.prop"
printf '%s\n' \
  'device=stallion' \
  'android=17' \
  'build_id=ZP11.260717.006' \
  'incremental=100' \
  'fingerprint=google/stallion/old' > "$exp_mod/install-state.txt"
cat > "$exp_cfg" <<'CFG'
THERMAL_DISABLED=0
THERMAL_POLLING_MODE=mod
THERMAL_OUTDOOR_PROFILE=stock
VNEXT_EXPERIMENTAL_PLATFORM=1
CANARY_DIAGNOSTIC_MODE=1
AUTO_PROFILE_SWITCH=1
VNEXT_OTA_POLICY=automatic_stock_rematerialization
CFG
for f in thermal_info_config.json thermal_info_config_charge.json thermal_info_config_lpm.json; do
  cat > "$exp_src/$f" <<'JSON'
{
  "Sensors": [
    {"Name": "VIRTUAL-SKIN", "HotThreshold": [39, 43], "PollingDelay": 300000}
  ]
}
JSON
done
(
  export MODDIR="$exp_mod" THERMAL_DATA_ROOT="$exp_data" CONFIG_FILE="$exp_cfg" THERMAL_CONFIG_FILE="$exp_cfg"
  export THERMAL_SOURCE_DIR="$exp_src" THERMAL_VENDOR_DIR="$exp_src"
  export THERMAL_DEVICE=stallion THERMAL_ANDROID=17 THERMAL_SDK=37 THERMAL_BUILD_ID=ZP11.260801.001
  export THERMAL_INCREMENTAL=101 THERMAL_FINGERPRINT=google/stallion/new
  sh "$exp_mod/tools/core/platform-transition.sh" prepare >/dev/null
  sh "$exp_mod/tools/core/auto-profile-switch.sh"
)
grep -q '^THERMAL_DISABLED=0$' "$exp_cfg"
grep -q '^CANARY_DIAGNOSTIC_MODE=1$' "$exp_cfg"

# 4) Verify action.sh state-sync & badge-refresh contract.
grep -Fq 'incremental=$CURRENT_INCREMENTAL' "$repo_root/action.sh"
grep -Fq 'fingerprint=$CURRENT_FINGERPRINT' "$repo_root/action.sh"
grep -Fq 'thermal_materialization_overlay_valid "$MODDIR" "$current_polling" "$current_outdoor" "$current_recovery"' "$repo_root/action.sh"
grep -Fq 'status-lib.sh" update' "$repo_root/action.sh"
grep -Fq 'chmod 0755 "$MODPATH/system" "$TARGET_PARENT" "$TARGET_DIR"' "$repo_root/tools/core/patch-thermal-vnext-core.sh"

printf '%s\n' 'PASS stable_transition_quarantines_dynamic_layout_and_allows_rematerialization'
printf '%s\n' 'PASS experimental_transition_quarantines_dynamic_layout_and_auto_revalidates'
printf '%s\n' 'PASS transition_pending_uses_one_attempt_bootguard_threshold'
printf '%s\n' 'PASS g6_ota_auto_rematerializes_and_fails_closed_on_incompatible_stock'
printf '%s\n' 'RESULT: VNEXT_OTA_TRANSITION_PASS'
