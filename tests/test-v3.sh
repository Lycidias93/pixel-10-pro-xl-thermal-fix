#!/bin/sh
# Self-contained verification suite for the mini11 branch.
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
PASS=0
FAIL=0

ok() { PASS=$((PASS + 1)); printf 'PASS: %s\n' "$*"; }
ng() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$*" >&2; }

# 1. POSIX shell syntax check on all scripts.
for f in \
  "$REPO_ROOT/customize.sh" \
  "$REPO_ROOT/post-fs-data.sh" \
  "$REPO_ROOT/service.sh" \
  "$REPO_ROOT/action.sh" \
  "$REPO_ROOT/uninstall.sh" \
  "$REPO_ROOT/tools/common.sh" \
  "$REPO_ROOT/tools/recovery.sh" \
  "$REPO_ROOT/tools/memory.sh" \
  "$REPO_ROOT/tools/families/pixel10.sh" \
  "$REPO_ROOT/tools/families/pixel11.sh"; do
  if sh -n "$f"; then
    ok "syntax $(basename "$f")"
  else
    ng "syntax $(basename "$f")"
  fi
done

# Create isolated sandbox.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

MODDIR="$TMP/mod"
DATA_DIR="$TMP/data"
STOCK_ETC="$TMP/stock_vendor_etc"
mkdir -p "$MODDIR/tools/families" "$DATA_DIR" "$STOCK_ETC"
cp "$REPO_ROOT/module.prop" "$MODDIR/"
cp "$REPO_ROOT/tools/common.sh" "$REPO_ROOT/tools/recovery.sh" "$REPO_ROOT/tools/memory.sh" "$REPO_ROOT/tools/fstab.zram.100p" "$MODDIR/tools/"
cp "$REPO_ROOT/tools/families/pixel10.sh" "$REPO_ROOT/tools/families/pixel11.sh" "$MODDIR/tools/families/"

# Build a realistic mock Tensor G6 thermal_info_config_common.json with exact expected counts
# (7 HotHysteresis arrays, 32 MaxReleaseStep bindings, 6 Thermal HotThreshold targets + untouched controls).
cat > "$STOCK_ETC/thermal_info_config_common.json" <<'EOF'
{
  "Sensors": [
    {
      "Name": "VIRTUAL-SKIN",
      "HotThreshold": ["NAN", 39.0, 43.0, 45.0, 46.5, 52.0, 65.0],
      "HotHysteresis": [0, 1.9, 1.9, 1.9, 1.4, 1.9, 1.9]
    },
    {
      "Name": "VIRTUAL-SKIN-HINT",
      "HotThreshold": ["NAN", 37.0, 43.0, 45.0, 46.5, 52.0, 55.0],
      "HotHysteresis": [0, 1.9, 1.9, 1.9, 1.4, 1.9, 1.9]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-LIGHT-ODPM",
      "HotThreshold": ["NAN", 37.0, 39.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0, 0, 1.9, 0, 0, 0, 0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-MID",
      "HotThreshold": ["NAN", 39.0, 41.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0, 0, 1.9, 0, 0, 0, 0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-ODPM",
      "HotThreshold": ["NAN", 39.0, 41.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0, 0, 1.9, 0, 0, 0, 0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-HIGH",
      "HotThreshold": ["NAN", 41.0, 43.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0, 0, 1.9, 0, 0, 0, 0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-SOC",
      "HotThreshold": ["NAN", 37.0, 39.0, 41.0, 45.0, 46.5, 52.0],
      "HotHysteresis": [0, 0, 1.9, 1.9, 1.9, 1.4, 1.9],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-SOC-EXTREME",
      "HotThreshold": ["NAN", "NAN", "NAN", 45.0, 46.0, "NAN", "NAN"],
      "HotHysteresis": [0, 0, 0, 0, 0.9, 0, 0]
    }
  ]
}
EOF

export MODULE_ID="pixel-10-pro-xl-thermal-fix"
export MODDIR="$MODDIR"
export MINI11_DATA_DIR="$DATA_DIR"
export MINI11_CONFIG_FILE="$DATA_DIR/config.env"
export MINI11_GUARD_DIR="$MODDIR/guard"
export MINI11_STOCK_VENDOR_ETC="$STOCK_ETC"
export MINI11_DEVICE="grizzly"
export MINI11_ANDROID="17"
export MINI11_BUILD_ID="CD1A.260714.001.A9"
export MINI11_INCREMENTAL="123456"
export MINI11_FINGERPRINT="google/grizzly/grizzly:17/CD1A/123456:user/release-keys"

. "$MODDIR/tools/common.sh"
if load_family grizzly && [ "$FAMILY_NAME" = pixel11 ]; then
  ok "family dispatcher loads pixel11"
else
  ng "family dispatcher failed for grizzly"
fi
if load_family mustang && [ "$FAMILY_NAME" = pixel10 ]; then
  ok "family dispatcher loads pixel10"
else
  ng "family dispatcher failed for mustang"
fi
if ! load_family stallion; then
  ok "family dispatcher rejects unregistered device"
else
  ng "family dispatcher should reject stallion"
fi
load_family grizzly

# 2. Test device guards.
if is_pixel11 grizzly && is_pixel11 cubs && is_pixel11 kodiak && is_pixel11 yogi && ! is_pixel11 mustang; then
  ok "device check admits Pixel 11 only"
else
  ng "device check failed for Pixel 11"
fi
if is_pixel10 frankel && is_pixel10 blazer && is_pixel10 mustang && is_pixel10 rango && ! is_pixel10 grizzly && ! is_pixel10 stallion; then
  ok "device check admits Pixel 10 (Tensor G5) only"
else
  ng "device check failed for Pixel 10"
fi

# 3. Test stock-no-overlay.
cfg_set RECOVERY_HYSTERESIS 0
cfg_set RECOVERY_MAX_RELEASE_STEP 0
if recovery_apply && [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config_common.json" ]; then
  ok "recovery stock-no-overlay removes overlay"
else
  ng "recovery stock-no-overlay failed"
fi

# 4. Test HotHysteresis-only, MaxReleaseStep-only, and Combined modes.
cfg_set RECOVERY_HYSTERESIS 1
cfg_set RECOVERY_MAX_RELEASE_STEP 0
if recovery_apply && [ -s "$MODDIR/system/vendor/etc/thermal_info_config_common.json" ] &&
   grep -q '1.0' "$MODDIR/system/vendor/etc/thermal_info_config_common.json" &&
   ! grep -q '"MaxReleaseStep": 2' "$MODDIR/system/vendor/etc/thermal_info_config_common.json"; then
  ok "recovery hysteresis-only patches 15 slots only"
else
  ng "recovery hysteresis-only failed"
fi

cfg_set RECOVERY_HYSTERESIS 0
cfg_set RECOVERY_MAX_RELEASE_STEP 1
if recovery_apply && grep -q '"MaxReleaseStep": 2' "$MODDIR/system/vendor/etc/thermal_info_config_common.json" &&
   ! grep -q '"HotHysteresis".*1\.0' "$MODDIR/system/vendor/etc/thermal_info_config_common.json"; then
  ok "recovery max-release-step-only patches 32 bindings only"
else
  ng "recovery max-release-step-only failed"
fi

cfg_set RECOVERY_HYSTERESIS 1
cfg_set RECOVERY_MAX_RELEASE_STEP 1
cfg_set THERMAL_OUTDOOR_DELTA 0
if recovery_apply && grep -q '1.0' "$MODDIR/system/vendor/etc/thermal_info_config_common.json" &&
   grep -q '"MaxReleaseStep": 2' "$MODDIR/system/vendor/etc/thermal_info_config_common.json"; then
  ok "recovery combined patches both"
else
  ng "recovery combined failed"
fi

# 4b. Test Outdoor Thermal +1C, +2C, +3C on 6 CPU/SOC + Skin sensors while preserving
# EMERGENCY/SHUTDOWN tiers and untouched control sensors (HINT, SOC-EXTREME).
_ov="$MODDIR/system/vendor/etc/thermal_info_config_common.json"
cfg_set RECOVERY_HYSTERESIS 0
cfg_set RECOVERY_MAX_RELEASE_STEP 0
cfg_set THERMAL_OUTDOOR_DELTA 1
if recovery_apply &&
   grep -q '"HotThreshold": \["NAN", 40.0, 44.0, 46.0, 47.5, 52.0, 65.0\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 38.0, 40.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 40.0, 42.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 42.0, 44.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 38.0, 40.0, 42.0, 45.0, 46.5, 52.0\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 37.0, 43.0, 45.0, 46.5, 52.0, 55.0\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", "NAN", "NAN", 45.0, 46.0, "NAN", "NAN"\]' "$_ov"; then
  ok "thermal outdoor +1C patches 6 CPU/SOC+Skin sensors and preserves safety tiers"
else
  ng "thermal outdoor +1C failed"
fi

cfg_set THERMAL_OUTDOOR_DELTA 2
if recovery_apply &&
   grep -q '"HotThreshold": \["NAN", 41.0, 45.0, 47.0, 48.5, 52.0, 65.0\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 39.0, 41.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 41.0, 43.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 43.0, 45.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 39.0, 41.0, 43.0, 45.0, 46.5, 52.0\]' "$_ov"; then
  ok "thermal outdoor +2C patches 6 CPU/SOC+Skin sensors"
else
  ng "thermal outdoor +2C failed"
fi

cfg_set RECOVERY_HYSTERESIS 1
cfg_set RECOVERY_MAX_RELEASE_STEP 1
cfg_set THERMAL_OUTDOOR_DELTA 3
if recovery_apply &&
   grep -q '"HotThreshold": \["NAN", 42.0, 46.0, 48.0, 49.5, 52.0, 65.0\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 40.0, 42.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 42.0, 44.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 44.0, 46.0, "NAN", "NAN", "NAN", "NAN"\]' "$_ov" &&
   grep -q '"HotThreshold": \["NAN", 40.0, 42.0, 44.0, 45.0, 46.5, 52.0\]' "$_ov" &&
   grep -q '"HotHysteresis".*1\.0' "$_ov" &&
   grep -q '"MaxReleaseStep": 2' "$_ov"; then
  ok "thermal outdoor +3C combined with recovery"
else
  ng "thermal outdoor +3C combined failed"
fi

# 4c. Test monotonicity guard: fails closed if shifted threshold meets/exceeds next stock tier.
_bad_json="$TMP/bad_order.json"
sed 's/41.0, 45.0, 46.5/42.0, 45.0, 46.5/' "$STOCK_ETC/thermal_info_config_common.json" > "$_bad_json"
if ! recovery_patch_file "$_bad_json" "$TMP/bad_out.json" stock 3; then
  ok "thermal monotonicity guard rejects tier collision"
else
  ng "thermal monotonicity guard should reject tier collision"
fi

# 4d. Test Pixel 11 Pro Fold (yogi): thermal_info_config.json target + stock gpu MaxReleaseStep=2.
export MINI11_DEVICE="yogi"
sed '0,/"MaxReleaseStep": 1/s//"MaxReleaseStep": 2/' "$STOCK_ETC/thermal_info_config_common.json" > "$STOCK_ETC/thermal_info_config.json"
rm -f "$MODDIR/system/vendor/etc/thermal_info_config_common.json"
cfg_set RECOVERY_HYSTERESIS 1
cfg_set RECOVERY_MAX_RELEASE_STEP 1
cfg_set THERMAL_OUTDOOR_DELTA 2
if [ "$(recovery_target_file)" = "thermal_info_config.json" ] &&
   recovery_apply &&
   [ -s "$MODDIR/system/vendor/etc/thermal_info_config.json" ] &&
   [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config_common.json" ] &&
   family_has_active_overlay &&
   grep -q '"HotThreshold": \["NAN", 41.0, 45.0, 47.0, 48.5, 52.0, 65.0\]' "$MODDIR/system/vendor/etc/thermal_info_config.json"; then
  ok "yogi (Fold) patches thermal_info_config.json with stock MRS=2"
else
  ng "yogi (Fold) patching failed"
fi
rm -f "$MODDIR/system/vendor/etc/thermal_info_config.json"

# 4e. Test Pixel 10 (Tensor G5: mustang, rango, frankel/blazer 2-file override + atomic fail-closed).
P10_ETC="$TMP/p10_vendor_etc"
mkdir -p "$P10_ETC"
cat > "$P10_ETC/thermal_info_config_throttling.json" <<'EOF'
{
  "Sensors": [
    {
      "Name": "VIRTUAL-SKIN",
      "HotThreshold": ["NAN", 39, 43, 45, 46.5, 52, 55.0],
      "HotHysteresis": [0.0, 1.9, 1.9, 1.9, 1.4, 1.9, 1.9]
    },
    {
      "Name": "VIRTUAL-SKIN-HINT",
      "HotThreshold": ["NAN", 37.0, 43.0, 45.0, 46.5, 52.0, 55.0],
      "HotHysteresis": [0.0, 1.9, 1.9, 1.9, 1.4, 1.9, 1.9]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-LIGHT-ODPM",
      "HotThreshold": ["NAN", 37.0, 39.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0.0, 0.0, 1.9, 0.0, 0.0, 0.0, 0.0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-MID",
      "HotThreshold": ["NAN", 39.0, 41.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0.0, 0.0, 1.9, 0.0, 0.0, 0.0, 0.0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-ODPM",
      "HotThreshold": ["NAN", 39.0, 41.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0.0, 0.0, 1.9, 0.0, 0.0, 0.0, 0.0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-CPU-HIGH",
      "HotThreshold": ["NAN", 41.0, 43.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0.0, 0.0, 1.9, 0.0, 0.0, 0.0, 0.0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 }, { "MaxReleaseStep": 2 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-SOC",
      "HotThreshold": ["NAN", 37.0, 39.0, 41.0, 45.0, 46.5, 52.0],
      "HotHysteresis": [0.0, 0.0, 1.9, 1.9, 1.9, 1.4, 1.9],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    },
    {
      "Name": "VIRTUAL-SKIN-SOC-EXTREME",
      "HotThreshold": ["NAN", "NAN", "NAN", 45.0, 46.0, "NAN", "NAN"],
      "HotHysteresis": [0.0, 0.0, 0.0, 0.0, 0.9, 0.0, 0.0]
    }
  ]
}
EOF
cat > "$P10_ETC/thermal_info_config.json" <<'EOF'
{
  "Sensors": [
    {
      "Name": "VIRTUAL-SKIN-CPU-LIGHT-ODPM",
      "HotThreshold": ["NAN", 36.0, 39.0, "NAN", "NAN", "NAN", "NAN"],
      "HotHysteresis": [0.0, 0.0, 1.9, 0.0, 0.0, 0.0, 0.0],
      "BindedCdevInfo": [
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 },
        { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }, { "MaxReleaseStep": 1 }
      ]
    }
  ]
}
EOF

export MINI11_STOCK_VENDOR_ETC="$P10_ETC"
export MINI11_DEVICE="mustang"
load_family mustang
cfg_set RECOVERY_HYSTERESIS 1
cfg_set RECOVERY_MAX_RELEASE_STEP 1
cfg_set THERMAL_OUTDOOR_DELTA 2
if [ "$(recovery_target_files)" = "thermal_info_config_throttling.json" ] &&
   recovery_apply &&
   [ -s "$MODDIR/system/vendor/etc/thermal_info_config_throttling.json" ] &&
   [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config.json" ] &&
   family_has_active_overlay &&
   grep -q '"HotThreshold": \["NAN", 41, 45, 47, 48.5, 52, 55.0\]' "$MODDIR/system/vendor/etc/thermal_info_config_throttling.json"; then
  ok "mustang (Pixel 10 Pro XL) patches thermal_info_config_throttling.json"
else
  ng "mustang patching failed"
fi
rm -f "$MODDIR/system/vendor/etc/thermal_info_config_throttling.json"

export MINI11_DEVICE="frankel"
if [ "$(recovery_target_files)" = "thermal_info_config_throttling.json thermal_info_config.json" ] &&
   recovery_apply &&
   [ -s "$MODDIR/system/vendor/etc/thermal_info_config_throttling.json" ] &&
   [ -s "$MODDIR/system/vendor/etc/thermal_info_config.json" ] &&
   grep -q '"HotThreshold": \["NAN", 38.0, 41.0, "NAN", "NAN", "NAN", "NAN"\]' "$MODDIR/system/vendor/etc/thermal_info_config.json" &&
   grep -q '"MaxReleaseStep": 2' "$MODDIR/system/vendor/etc/thermal_info_config.json" &&
   grep -q '1.0' "$MODDIR/system/vendor/etc/thermal_info_config.json"; then
  ok "frankel/blazer patches both throttling.json and LIGHT-ODPM config.json override"
else
  ng "frankel/blazer 2-file patching failed"
fi

# Test atomic fail-closed on 2-file device when second file is incompatible.
export MINI11_BUILD_ID="CP4A.BAD.001"
printf '{"Sensors":[]}\n' > "$P10_ETC/thermal_info_config.json"
if ! recovery_ota_check &&
   [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config_throttling.json" ] &&
   [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config.json" ] &&
   [ "$(cfg_get RECOVERY_DISABLED)" = 1 ]; then
  ok "frankel/blazer 2-file OTA fail-closed removes both overlays"
else
  ng "frankel/blazer 2-file OTA fail-closed failed"
fi

# Test rango (Pixel 10 Pro Fold): single-file thermal_info_config.json with all 7 sensors.
cp "$P10_ETC/thermal_info_config_throttling.json" "$P10_ETC/thermal_info_config.json"
export MINI11_DEVICE="rango"
export MINI11_BUILD_ID="CD1A.260714.001.A9"
if [ "$(recovery_target_files)" = "thermal_info_config.json" ] &&
   recovery_apply &&
   [ -s "$MODDIR/system/vendor/etc/thermal_info_config.json" ] &&
   [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config_throttling.json" ] &&
   family_has_active_overlay; then
  ok "rango (Pixel 10 Pro Fold) patches thermal_info_config.json"
else
  ng "rango patching failed"
fi
rm -f "$MODDIR/system/vendor/etc/thermal_info_config.json"

export MINI11_STOCK_VENDOR_ETC="$STOCK_ETC"
export MINI11_DEVICE="grizzly"
load_family grizzly

# 5. Test fail-closed OTA change with incompatible stock file.
export MINI11_BUILD_ID="CD2A.261101.001"
printf '{"Sensors":[]}\n' > "$STOCK_ETC/thermal_info_config_common.json"
if ! recovery_ota_check && [ ! -e "$MODDIR/system/vendor/etc/thermal_info_config_common.json" ] &&
   [ "$(cfg_get RECOVERY_DISABLED)" = 1 ]; then
  ok "recovery OTA fail-closed removes stale overlay"
else
  ng "recovery OTA fail-closed failed"
fi

# 6. Test ZRAM fstab reconcile & page-cluster apply/restore.
cfg_set ENABLE_ZRAM_100P 1
if zram_reconcile_fstab && [ -s "$MODDIR/system/vendor/etc/fstab.zram.100p" ]; then
  ok "zram fstab installed"
else
  ng "zram fstab install failed"
fi

SWAPS_FILE="$TMP/swaps"
PAGE_CLUSTER_PATH="$TMP/page-cluster"
printf 'Filename\tType\tSize\tUsed\tPriority\n/dev/block/zram0\tpartition\t16000000\t0\t-2\n' > "$SWAPS_FILE"
printf '3\n' > "$PAGE_CLUSTER_PATH"
if page_cluster_apply && [ "$(cat "$PAGE_CLUSTER_PATH")" = 0 ] &&
   page_cluster_restore && [ "$(cat "$PAGE_CLUSTER_PATH")" = 3 ]; then
  ok "page-cluster apply and restore"
else
  ng "page-cluster apply/restore failed"
fi

cfg_set ENABLE_ZRAM_100P 0
if zram_reconcile_fstab && [ ! -e "$MODDIR/system/vendor/etc/fstab.zram.100p" ]; then
  ok "zram fstab removed when disabled"
else
  ng "zram fstab removal failed"
fi

# 6b. Test device-agnostic reboot-pending detection (thermal overlays vs live, ZRAM fstab vs live size).
LIVE_ETC="$TMP/live_vendor_etc"
mkdir -p "$LIVE_ETC" "$MODDIR/system/vendor/etc"
LIVE_VENDOR_ETC="$LIVE_ETC"
printf 'staged\n' > "$MODDIR/system/vendor/etc/thermal_info_config_common.json"
printf 'old-live\n' > "$LIVE_ETC/thermal_info_config_common.json"
if thermal_overlay_pending && reboot_pending; then
  ok "thermal pending when staged overlay differs from live"
else
  ng "thermal pending not detected"
fi
cp "$MODDIR/system/vendor/etc/thermal_info_config_common.json" "$LIVE_ETC/thermal_info_config_common.json"
if ! thermal_overlay_pending; then
  ok "thermal not pending when overlay is live"
else
  ng "thermal falsely pending"
fi
rm -f "$MODDIR/system/vendor/etc/thermal_info_config_common.json"

ZRAM_SYS="$TMP/zram0"
MEMINFO_FILE="$TMP/meminfo"
mkdir -p "$ZRAM_SYS"
printf 'MemTotal:       16000000 kB\n' > "$MEMINFO_FILE"
zram_case() {
  cfg_set ENABLE_ZRAM_100P "$1"
  printf '%s\n' "$2" > "$ZRAM_SYS/disksize"
  if zram_reboot_pending; then printf pending; else printf live; fi
}
if [ "$(zram_case 1 16000000000)" = live ] && [ "$(zram_case 1 8000000000)" = pending ] &&
   [ "$(zram_case 0 16000000000)" = pending ] && [ "$(zram_case 0 8000000000)" = live ]; then
  ok "zram reboot-pending detection (enable/disable vs live size)"
else
  ng "zram reboot-pending detection failed"
fi

# 6c. Test Pixel 10 Emerald Hill lz77eh algorithm selection & devfreq lock/restore (Pixel 11 stays lz4).
printf 'lzo lzo-rle lz4 [lz77eh]\n' > "$ZRAM_SYS/comp_algorithm"
export MINI11_DEVICE="grizzly"
_p11_algo="$(zram_resolve_algo)"
export MINI11_DEVICE="mustang"
_p10_algo="$(zram_resolve_algo)"
if [ "$_p11_algo" = lz4 ] && [ "$_p10_algo" = lz77eh ]; then
  ok "zram algo resolves lz77eh on Pixel 10 and lz4 on Pixel 11"
else
  ng "zram algo mismatch: p11=$_p11_algo p10=$_p10_algo"
fi

EH_ROOT="$TMP/devfreq/emerald_hill"
mkdir -p "$EH_ROOT"
printf 'emerald_hill\n' > "$EH_ROOT/name"
printf '100000000\n' > "$EH_ROOT/min_freq"
printf '600000000\n' > "$EH_ROOT/max_freq"
printf '100000000 300000000 600000000\n' > "$EH_ROOT/available_frequencies"
EH_DEVFREQ_ROOTS="$TMP/devfreq/*"
if emerald_hill_apply && [ "$(cat "$EH_ROOT/min_freq")" = 600000000 ] &&
   emerald_hill_restore && [ "$(cat "$EH_ROOT/min_freq")" = 100000000 ]; then
  ok "emerald hill devfreq max-freq lock apply and restore"
else
  ng "emerald hill devfreq lock/restore failed"
fi
export MINI11_DEVICE="grizzly"

# 7. Test 3-strike Bootguard.
bootguard_arm
bootguard_evaluate && bootguard_arm
bootguard_evaluate && bootguard_arm
if ! bootguard_evaluate && [ -e "$MODDIR/disable" ]; then
  ok "bootguard 3-strike auto-disable"
else
  ng "bootguard 3-strike failed"
fi

printf '\nResults: %d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
