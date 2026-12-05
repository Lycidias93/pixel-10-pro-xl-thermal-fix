#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HELPER="$ROOT/tools/zram/page-cluster-control.sh"
NORMALIZE="$ROOT/tools/zram/config-normalize.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/state"
printf 'ENABLE_ZRAM_100P=1\nZRAM_RISK_ACK=explicit_user_enable\nZRAM_PAGE_CLUSTER_MODE=stock\nZRAM_PAGE_CLUSTER_RISK_ACK=none\n' > "$TMP/config.env"
printf '3' > "$TMP/page-cluster"
printf 'Filename Type Size Used Priority\n/dev/block/zram0 partition 1024 0 -2\n' > "$TMP/swaps"
printf 'boot-test-1\n' > "$TMP/boot_id"

env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" PAGE_CLUSTER_CALLER=test sh "$HELPER" apply-zero | grep -F 'RESULT: PAGE_CLUSTER_ZERO_PASS'
test "$(cat "$TMP/page-cluster")" = 0
grep -Fqx 'baseline=3' "$TMP/state/status.env"
grep -Fqx 'applied_by_module=yes' "$TMP/state/status.env"
grep -Fqx 'zram_swap_active=yes' "$TMP/state/status.env"
grep -Fqx 'ZRAM_PAGE_CLUSTER_MODE=zero' "$TMP/config.env"
grep -Fqx 'ZRAM_PAGE_CLUSTER_RISK_ACK=explicit_user_zero' "$TMP/config.env"

printf 'boot-test-2\n' > "$TMP/boot_id"
printf '3' > "$TMP/page-cluster"
env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" PAGE_CLUSTER_CALLER=test_reboot sh "$HELPER" reconcile | grep -F 'RESULT: PAGE_CLUSTER_RECONCILE_PASS desired=zero action=applied'
test "$(cat "$TMP/page-cluster")" = 0
grep -Fqx 'boot_id=boot-test-2' "$TMP/state/status.env"
grep -Fqx 'desired_mode=zero' "$TMP/state/status.env"
grep -Fqx 'applied_by_module=yes' "$TMP/state/status.env"
env ZRAM_CONFIG_FILE="$TMP/config.env" sh "$NORMALIZE" > /dev/null
cfg_sha="$(sha256sum "$TMP/config.env" | awk '{print $1}')"
printf '3' > "$TMP/page-cluster"
env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" PAGE_CLUSTER_CALLER=test_reboot_idempotent sh "$HELPER" reconcile | grep -F 'RESULT: PAGE_CLUSTER_RECONCILE_PASS desired=zero action=applied'
test "$(sha256sum "$TMP/config.env" | awk '{print $1}')" = "$cfg_sha"
env ZRAM_CONFIG_FILE="$TMP/config.env" sh "$NORMALIZE" > /dev/null
test "$(sha256sum "$TMP/config.env" | awk '{print $1}')" = "$cfg_sha"

env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" PAGE_CLUSTER_CALLER=test sh "$HELPER" restore | grep -F 'RESULT: PAGE_CLUSTER_RESTORE_PASS'
test "$(cat "$TMP/page-cluster")" = 3
grep -Fqx 'applied_by_module=no' "$TMP/state/status.env"
grep -Fqx 'ZRAM_PAGE_CLUSTER_MODE=stock' "$TMP/config.env"
grep -Fqx 'ZRAM_PAGE_CLUSTER_RISK_ACK=none' "$TMP/config.env"

printf 'Filename Type Size Used Priority\n/data/local/tmp/swapfile file 1024 0 -2\n' > "$TMP/swaps"
printf 'ZRAM_PAGE_CLUSTER_MODE=zero\nZRAM_PAGE_CLUSTER_RISK_ACK=explicit_user_zero\n' >> "$TMP/config.env"
set +e
env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" sh "$HELPER" apply-zero > "$TMP/non-zram.log" 2>&1
rc=$?
set -e
test "$rc" = 3 || { echo "FAIL: expected no-active-zram rc=3 actual=$rc" >&2; exit 1; }
grep -Fq 'RESULT: PAGE_CLUSTER_ZERO_BLOCKED reason=no_active_zram_swap' "$TMP/non-zram.log"
test "$(cat "$TMP/page-cluster")" = 3

printf 'Filename Type Size Used Priority\n/dev/block/zram0 partition 1024 0 -2\n' > "$TMP/swaps"
printf 'ENABLE_ZRAM_100P=0\nZRAM_RISK_ACK=disabled_by_user\nZRAM_PAGE_CLUSTER_MODE=stock\nZRAM_PAGE_CLUSTER_RISK_ACK=none\n' > "$TMP/config.env"
set +e
env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" sh "$HELPER" apply-zero > "$TMP/zram-disabled.log" 2>&1
rc=$?
set -e
test "$rc" = 2 || { echo "FAIL: expected zram-disabled rc=2 actual=$rc" >&2; exit 1; }
grep -Fq 'RESULT: PAGE_CLUSTER_ZERO_BLOCKED reason=zram_not_explicitly_enabled' "$TMP/zram-disabled.log"

printf 'ENABLE_ZRAM_100P=1\nZRAM_RISK_ACK=explicit_user_enable\nZRAM_PAGE_CLUSTER_MODE=zero\nZRAM_PAGE_CLUSTER_RISK_ACK=explicit_user_zero\n' > "$TMP/config.env"
printf 'invalid' > "$TMP/page-cluster"
set +e
env ZRAM_CONFIG_FILE="$TMP/config.env" PAGE_CLUSTER_STATE_DIR="$TMP/state" PAGE_CLUSTER_PATH="$TMP/page-cluster" PAGE_CLUSTER_SWAPS_FILE="$TMP/swaps" PAGE_CLUSTER_BOOT_ID_FILE="$TMP/boot_id" PAGE_CLUSTER_CALLER=test_reconcile_fail sh "$HELPER" reconcile > "$TMP/reconcile-fail.log" 2>&1
rc=$?
set -e
test "$rc" = 5 || { echo "FAIL: expected reconcile failure rc=5 actual=$rc" >&2; cat "$TMP/reconcile-fail.log" >&2; exit 1; }
grep -Fq 'RESULT: PAGE_CLUSTER_ZERO_BLOCKED reason=invalid_baseline' "$TMP/reconcile-fail.log"
grep -Fq 'RESULT: PAGE_CLUSTER_RECONCILE_FAIL command_exit_code=5' "$TMP/reconcile-fail.log"

printf '%s\n' 'RESULT: PAGE_CLUSTER_CONTROL_TEST_PASS'
