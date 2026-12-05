#!/usr/bin/env bash
set -euo pipefail

repo_root="$(git rev-parse --show-toplevel)"
menu="$repo_root/tools/menu/install-options-menu.sh"
guard="$repo_root/tools/ptune/ptune-guard.sh"
readiness="$repo_root/tools/debug/vnext-readiness-summary.sh"
policy="$repo_root/tools/core/outdoor-runtime-policy.sh"
customize="$repo_root/customize.sh"
service="$repo_root/service.sh"
status="$repo_root/tools/debug/status-lib.sh"
module_prop="$repo_root/module.prop"
update_meta="$repo_root/update-prerelease.json"
supported="$repo_root/supported_versions.json"
matrix="$repo_root/docs/vnext-device-test-matrix.md"
publisher="$repo_root/.github/workflows/vnext-2.1-prerelease.yml"
release_delta_guard="$repo_root/dev_tools/verify-release-notes-delta.sh"
release_notes="$repo_root/release-notes/2.1.0-alpha.11.md"
ci="$repo_root/.github/workflows/vnext-2.1-ci.yml"

for file in "$menu" "$guard" "$readiness" "$policy" "$customize" "$service" "$status"; do
  sh -n "$file"
done
bash -n "$release_delta_guard"

grep -Fq 'thermal_outdoor_experimental_platform' "$menu"
for device in tokay caiman komodo comet tegu stallion; do
  grep -Fq "$device:17" "$policy"
  grep -Fq "$device:17" "$guard"
  grep -Fq "$device:17" "$readiness"
  grep -Fq "\`$device\`" "$matrix"
done

grep -Fq 'PTUNE_OVERRIDE_POLICY blocked_experimental_platform' "$menu"
grep -Fq 'pTune Override: unavailable on experimental vNext target' "$menu"
grep -Fq 'PTUNE_OVERRIDE_NAME="blocked_experimental_platform"' "$guard"
grep -Fq 'PTUNE_OVERRIDE_ALLOWED=0' "$guard"
grep -Fq 'config_set PTUNE_OVERRIDE_POLICY blocked_experimental_platform' "$customize"
grep -Fq 'config_set ALLOW_THERMAL_WITH_PTUNE 0' "$customize"

grep -Fq 'schema=pixel-thermal-vnext-readiness-v1' "$readiness"
grep -Fq 'readiness_state=runtime_verified' "$readiness"
grep -Fq 'support-readiness.env' "$service"
grep -Fq 'VNEXT_READINESS state=' "$service"

grep -Fq 'version=2.1.0-alpha.11' "$module_prop"
grep -Fq 'versionCode=1016261' "$module_prop"
# A promoted public prerelease must bind its branch-local release metadata and
# one-shot publisher to the same user-confirmed public version.
grep -Fq '"version": "2.1.0-alpha.11"' "$update_meta"
grep -Fq '"versionCode": 1016261' "$update_meta"
grep -Fq '/v2.1.0-alpha.11/pixel-thermal-memory-control-2.1.0-alpha.11.zip' "$update_meta"
grep -Fq '/v2.1.0-alpha.11/release-notes/2.1.0-alpha.11.md' "$update_meta"
grep -Fq "RELEASE_TAG: 'v2.1.0-alpha.11'" "$publisher"
grep -Fq "RELEASE_ASSET: 'pixel-thermal-memory-control-2.1.0-alpha.11.zip'" "$publisher"
grep -Fq "test \"\$GITHUB_REF_NAME\" = 'vnext-2.1.0-alpha.11'" "$publisher"
grep -Fq "test \"\$RELEASE_CONFIRMATION\" = 'PUBLISH_V2_1_0_ALPHA_11'" "$publisher"
grep -Fq 'test "$GITHUB_SHA" = "$EXPECTED_TARGET_SHA"' "$publisher"
grep -Fq "SOURCE_DATE_EPOCH: '1790928453'" "$publisher"
grep -Fq "SOURCE_DATE_EPOCH: '1790928453'" "$ci"
grep -Fq "grep -Fq '## Supported families' \"\$RELEASE_NOTES\"" "$publisher"
grep -Fq '## WebUI and shared core' "$release_notes"
! grep -Fq 'WebUI Core 0.7.2 is retained' "$release_notes"
test "$(grep -Fc 'dev_tools/verify-release-notes-delta.sh "$RELEASE_NOTES" "$RELEASE_TAG"' "$publisher")" -ge 1
grep -Fq 'dev_tools/verify-release-notes-delta.sh "$public_notes" "$RELEASE_TAG"' "$publisher"
! grep -Fq "## Pixel 11 support" "$publisher"
grep -Fq 'test "$(sha256sum "$zip_path" | awk' "$publisher"
grep -Fq -- '--draft --prerelease' "$publisher"
grep -Fq 'gh release download "$RELEASE_TAG"' "$publisher"
! grep -Fq -- '--clobber' "$publisher"
! grep -Fq 'v2.1.0-alpha.10' "$publisher"

grep -Fq '"komodo": {' "$supported"
grep -Fq '"CP2A.260805.005"' "$supported"
grep -Fq 'desc="description=Polling ' "$status"
! grep -Fq 'description=P:' "$status"
grep -Fq 'mc_cycle2 "Memory Killer" "Stock" "EXPERIMENTAL 1%"' "$menu"
grep -Fq 'cfg_set LMKD_SWAP_LOW_RELOAD 0' "$menu"

grep -Fq 'layout_evidenced' "$matrix"
grep -Fq 'runtime_verified' "$matrix"

printf '%s\n' 'PASS experimental_ptune_override_guarded'
printf '%s\n' 'PASS vnext_readiness_state_wired'
printf '%s\n' 'PASS alpha11_public_release_identity_bound'
printf '%s\n' 'PASS alpha11_publisher_user_confirmed_draft_first'
printf '%s\n' 'PASS alpha11_reproducible_release_epoch_bound'
printf '%s\n' 'PASS komodo_august_runtime_evidence_recorded'
printf '%s\n' 'PASS readable_status_and_zram_gated_memory_killer'
printf '%s\n' 'RESULT: VNEXT_ALPHA11_PUBLIC_HARDENING_PASS'
