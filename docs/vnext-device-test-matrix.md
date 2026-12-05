# vNext 2.1 device validation matrix

This matrix tracks the evidence level for the Android 17 vNext device-expansion line. Pixel 10 and the promoted Pixel 11 series are on the stable line (with Tensor G6 safety caps retained on Pixel 11), while Pixel 10a and Pixel 9-series remain experimental targets carried by the same module line.

It deliberately separates platform admission, real stock-layout evidence and post-reboot runtime verification.

## Evidence states

- `platform_admitted`: the device/codename may enter local stock validation, but no device-specific stock or runtime proof is implied.
- `layout_evidenced`: a real-device support snapshot or stock export established the Thermal layout and source inventory.
- `runtime_verified`: install, reboot, Bootguard and active overlay/runtime checks passed on the stated device/build/root combination.

Community tester reports that do not include the required post-boot readiness/runtime package are recorded separately and do not automatically promote a device to `runtime_verified`.

## Current matrix

| Device | Codename | Android | Evidence state | Controlled layout | Runtime/source evidence | Polling policy | Outdoor cap | pTune policy | Next proof |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pixel 10 Pro XL | `mustang` | 17 | `runtime_verified` | `base + charge + throttling` | Corrected Alpha4 dev.1 package passed reinstall → reboot → WebUI self-test/API → Bootguard → Thermal → ZRAM → LMKD → support snapshot on `CP2A.260805.005`; final failures 0, warnings 0 | Stock or module 5 s | +3 C | guarded override available | Keep as byte/runtime regression gate |
| Pixel 10 Pro | `blazer` | 17 | `platform_admitted` + existing Pixel 10 corpus | `base + charge + throttling` expected/locally validated | Existing Dynamic V2 build registrations | Stock or module 5 s | +3 C after normal local validation | guarded override available | Current vNext install/reboot evidence |
| Pixel 10 | `frankel` | 17 | `platform_admitted` + existing Pixel 10 corpus | `base + charge + throttling` expected/locally validated | Existing Dynamic V2 build registrations | Stock or module 5 s | +3 C after normal local validation | guarded override available | Current vNext install/reboot evidence |
| Pixel 10 Pro Fold | `rango` | 17 | `platform_admitted` + existing Pixel 10 corpus | `base + charge + throttling` expected/locally validated | Existing Dynamic V2 build registrations | Stock or module 5 s | +3 C after normal local validation | guarded override available | Current vNext install/reboot evidence |
| Pixel 10a | `stallion` | 17 | `layout_evidenced` + tester-reported alpha.2 pass | `base + charge + lpm` | Allen Chang support snapshot on `ZP11.260717.006`; 37 stock `PollingDelay=300000` values. Public alpha.2 also reported working on August Canary with WildKSU + HybridMount, without the complete post-boot evidence package | Stock or module 5 s | +1 C | blocked on experimental target | Post-boot Support Snapshot + readiness/runtime evidence |
| Pixel 9 | `tokay` | 17 | `platform_admitted` | local detection required | Pending | Stock or module 5 s | +1 C | blocked on experimental target | Stock layout + install/reboot evidence |
| Pixel 9 Pro | `caiman` | 17 | `platform_admitted` | local detection required | Pending | Stock or module 5 s | +1 C | blocked on experimental target | Stock layout + install/reboot evidence |
| Pixel 9 Pro XL | `komodo` | 17 | `platform_admitted` | local detection required | `CP2A.260805.005` registered; registration alone is not runtime verification | Stock or module 5 s | +1 C | blocked on experimental target | Stock layout + install/reboot evidence |
| Pixel 9 Pro Fold | `comet` | 17 | `platform_admitted` | local detection required | Pending | Stock or module 5 s | +1 C | blocked on experimental target | Stock layout + install/reboot evidence |
| Pixel 9a | `tegu` | 17 | `platform_admitted` | local detection required | Pending | Stock or module 5 s | +1 C | blocked on experimental target | Stock layout + install/reboot evidence |
| Pixel 11 | `cubs` | 17 | `platform_admitted` | bounded Include graph from `thermal_info_config.json` | No device-specific stock export/runtime package yet | **Stock only** | +1 C, exact `VIRTUAL-SKIN` only | blocked on Pixel 11 family | Stock graph + install/reboot + runtime package |
| Pixel 11 Pro | `grizzly` | 17 | `runtime_verified` baseline + `test_candidate_pending` family recovery/WebUI tuning | bounded Include graph from `thermal_info_config.json` | Harish stock archive established the 10-file Thermal graph plus standalone `thermal_powerbudgets.json` and 35/35 stock `PollingDelay=300000` values. Exact PR #194 baseline candidate SHA-256 `461b150d6ebfc59dbb905fb0f29070c010a938a4b23dd490210e65a7ef83ff3f` passed on `CD1A.260714.001.A9`: module active, Bootguard `full_pass`, readiness `runtime_verified`, 35/35 classic `PollingDelay=300000` preserved and 0 `5000`. Harish later found `PassiveDelay 7000 -> 5000` caused severe prime-core/single-core regression; with recovery tuning retained and PassiveDelay Stock he reported about 2.3k single / 7k multi in Geekbench 7. The current replacement candidate keeps both polling/timing fields Stock and exposes independent HotHysteresis and MaxReleaseStep recovery toggles; their four effective states are Stock, HotHysteresis-only (15 admitted slot changes), MaxReleaseStep-only (32 admitted binding changes), and both enabled (derived internal `combined`, 15+32); family-specific install/Action/WebUI controls and config-first page-cluster selection are aligned. | Classic `PollingDelay`: **Stock only**. `PassiveDelay`: **Stock only / no control**. | Outdoor Safe **+1 C max**, exact master `VIRTUAL-SKIN` only; real-layout regression proves CPU/SOC derivatives and WLAN/BT remain unchanged | blocked on Pixel 11 family | Install one exact-head replacement candidate and run the same-device four-state matrix: Stock baseline -> HotHysteresis only -> MaxReleaseStep only -> both toggles enabled, with Thermal Stock + ZRAM disabled/page-cluster Stock throughout. For each mode verify exact recovery-field inventory, Bootguard/readiness/overlay, unchanged PollingDelay/PassiveDelay and benchmark/recovery behavior; then verify WebUI/Action/manager surfaces and Thermal Stock -> +1 -> Stock changes only exact `VIRTUAL-SKIN` before any clean integration merge |
| Pixel 11 Pro XL | `kodiak` | 17 | `platform_admitted` | bounded Include graph from `thermal_info_config.json` | No device-specific stock export/runtime package yet | **Stock only** | +1 C, exact `VIRTUAL-SKIN` only | blocked on Pixel 11 family | Stock graph + install/reboot + runtime package |
| Pixel 11 Pro Fold | `yogi` | 17 | `platform_admitted` | bounded Include graph from `thermal_info_config.json` | No device-specific stock export/runtime package yet | **Stock only** | +1 C, exact `VIRTUAL-SKIN` only | blocked on Pixel 11 family | Stock graph + install/reboot + runtime package |

## Alpha8 sparse-overlay acceptance gate

Alpha8 narrows Tensor G6 module materialization without widening the Thermal policy: only Pixel 11 Thermal JSON files with an actual admitted policy mutation are placed under the module overlay. Unmodified graph members are preserved byte-for-byte, including source files without a trailing newline, so AWK stream reconstruction cannot create false sparse-overlay diffs. Outdoor Safe is file-scoped to the master `VIRTUAL-SKIN` definition in `thermal_info_config_common.json`; same-named entries in stats, forecast, background-task, or other peripheral graph files remain stock. Full Stock continues to use `stock-no-overlay`. Pixel 9/10-family targets remain on the established full three-file `overlay` contract.

The exact Alpha8 head must repeat the `grizzly` hardware gate before merge: Stock baseline, HotHysteresis-only, MaxReleaseStep-only, both recovery toggles, Outdoor Safe +1 C -> Stock, Bootguard/readiness/active-file verification, WebUI/Action parity and a quick performance regression check. Static CI proves sparse selection and unchanged-file absence; it does not replace same-head device evidence.

## Pixel 11 initial safety envelope

Pixel 11 support does not reuse the old three-file assumption. The vNext materializer resolves a bounded Include closure rooted at `thermal_info_config.json`, accepts only known Thermal-config basenames under the local vendor Thermal directory, rejects missing includes and cycles, hashes/caches every controlled source file, and validates that only admitted bytes changed.

The initial Tensor G6 policy is deliberately narrower than Pixel 9/10:

1. classic `PollingDelay` remains mandatory Stock on Pixel 11; the existing global `300000 -> 5000` path stays blocked. `PassiveDelay` tuning has been removed after real-device performance regression and remains Stock-only. Family-local Recovery exposes independent HotHysteresis and MaxReleaseStep toggles; benchmark Stock, each toggle in isolation, and the derived both-enabled state;
2. Outdoor Safe is capped at `+1 C` and may change only the exact master `VIRTUAL-SKIN` sensor in the real G6 `thermal_info_config_common.json` layout; CPU/SOC derivative sensors, WLAN/BT/MMW, modem, charge and protection objects are explicit non-target regression guards;
3. `cellular-emergency`, `VIRTUAL-SKIN-*` derivative/model/charging sensors and `OVER-35C` sensors are not Outdoor targets on Pixel 11;
4. pTune coexistence override is blocked;
5. Pixel 11 is promoted to the stable line (`VNEXT_EXPERIMENTAL_PLATFORM=0`, `CANARY_DIAGNOSTIC_MODE=0`, normal fast Bootguard on unchanged boots); firmware transitions auto-quarantine stale overlays and automatically revalidate locally on boot via `auto-profile-switch.sh` (using 1-strike full Bootguard on transitions and failing closed to `THERMAL_DISABLED=1` if stock validation fails);
6. local graph/materialization validation is not a runtime-verification claim.

The Pixel 11 Pro source archive established the new graph layout and the continued 300-second stock polling behavior. Runtime acceptance is tracked separately and is now complete for the exact PR #194 candidate on `grizzly` / build `CD1A.260714.001.A9`.

The current replacement candidate also synchronizes the Pixel 11 installer, Action dashboard, standalone WebUI and manager-card markers around one family contract. ZRAM page-cluster becomes a persisted install/runtime sub-choice but remains post-Bootguard gated. The standalone capabilities payload deliberately stays on the pinned generic v1 schema (no top-level `device_family`) while runtime/status carries family context; this avoids the embedded-host startup failure observed in the earlier candidate.

## Selective G6 polling evidence gate

Before any Pixel 11 faster-polling policy is implemented, `tools/debug/g6-polling-inventory.sh` provides a read-only object-level inventory from the module's cached stock G6 Include graph. It reports the source file, nearest enclosing sensor `Name`, exact `PollingDelay`, and a coarse review classification for every polling entry. Every row remains `blocked_pending_review`; the diagnostic does not change stock files, module configuration, the active overlay, or runtime state.

The inventory fails closed when the device is not Tensor G6, the stock cache/layout cannot be resolved, no polling entries are present, or any `PollingDelay` cannot be mapped to a sensor object. The classification is review context only, not an allowlist: `direct_virtual_skin`, `safety_or_protection`, `derived_or_model`, and `unclassified` all remain blocked until the exact object map is reviewed together with runtime behavior.

A future faster-polling experiment must therefore start from the exact inventory, select the smallest justified object allowlist, keep all non-selected and safety/protection objects at stock cadence, and repeat exact-head `grizzly` installation/reboot/Bootguard/readiness/Thermal verification. Merely unblocking the existing global `mod` path is not an accepted Tensor G6 implementation because that path would otherwise replace every admitted stock `300000` occurrence.

## 2026-09-03 tester-feedback acceptance

Harish reported four behavior/UX issues after the first Pixel 11 candidate: `page-cluster=0` did not survive reboot, the WebUI lacked a Silent/Verbose logging control, the Android keyboard could cover the confirmation field, and the ZIP contained a duplicate ZRAM fstab path. He also reported that battery temperature appeared to remain around 36 C longer with the module installed.

The follow-up changed the page-cluster post-boot path and the pinned WebUI Core, so runtime acceptance of the earlier PR #192 candidate was invalidated. The clean PR #194 integration was rebuilt from the Alpha5 target, passed exact-head CI run `33711788431`, and produced candidate SHA-256 `461b150d6ebfc59dbb905fb0f29070c010a938a4b23dd490210e65a7ef83ff3f`.

Fresh Pixel 11 Pro hardware evidence on `grizzly` then closed the runtime gate: the module remained active after reboot with no disable/skip_mount/remove flags, Bootguard reported `full_pass`, readiness reached `runtime_verified`, the 10-file `include_graph_g6` overlay remained validated with Stock polling, and the final ZRAM test recorded `ZRAM_PAGE_CLUSTER_MODE=zero`, `RESULT: PAGE_CLUSTER_ZERO_PASS ... persistence=post_bootguard_reapply`, `RESULT: PAGE_CLUSTER_RECONCILE_PASS desired=zero action=applied`, and `SERVICE_PAGE_CLUSTER result=reconciled_after_verified_boot`. Harish directly confirmed the requested final check set worked and Codecity001 reviewed the integration as ready to proceed. PR #194 was merged into `vnext-2.1.0-alpha.5` as `4bf8d16dcf38f5eb7e87f19a97c1c388d51f34b6`.

The duplicate fstab was package hygiene debt but only 74 bytes; measured candidate size remains dominated by the standalone WebUI server rather than duplicate text files.

The temperature observation remains `reported_unisolated`: the accepted Pixel 11 candidate preserves stock Thermal polling, and the available captures do not provide a matched long-window A/B attribution. Any temperature investigation continues separately from this acceptance, starting with Polling Stock + Thermal Stock + ZRAM disabled + LMKD Stock + Emerald Hill Adaptive + page-cluster Stock + Logging Silent and changing one optional feature at a time under comparable conditions.

## Tensor G6 (Pixel 11 Family) ZRAM & Emerald Hill baseline

Live kernel telemetry on rooted Pixel 11 Pro (`grizzly` via KernelSU Next, Android 17) verified that Google retired the Emerald Hill (`eh` / `lz77eh`) hardware block on Tensor G6:
- **Kernel modules & symbols:** `zram_gs` is backed exclusively by `zcomp_gs_cpu` and `zsmalloc`; `zcomp_eh` and `CONFIG_EH` are absent.
- **Sysfs compressor nodes:** `/sys/block/zram0/comp_algorithm` exposes `deflate zstd lz4hc [lz4] lzo lzo-rle` with `[lz4]` active by default. Zero Emerald Hill devfreq nodes exist in `/sys/class/devfreq`.
- **ZRAM 100% baseline:** Verified with `[lz4]`, `vm.page-cluster=0`, and 2 GiB `mmd` writeback on `grizzly`: 15.29 GiB disksize, 7326.3 MiB orig_data_size, 1832.6 MiB compr_data_size, 1912.1 MiB total physical RAM used (4.3% zsmalloc overhead), achieving ~3.83x effective compression ratio with single-page low-latency CPU decompression.
- **Dynamic negotiation:** Module scripts dynamically resolve supported algorithms (`lz77eh` -> `lz4` -> active bracketed algorithm) rather than hardcoding `lz77eh`. Emerald Hill frequency lock routines and controls are cleanly gated off as `Unsupported / N/A (No EH Hardware)` on Tensor G6.

## Existing Mustang runtime gate

The corrected Alpha4 dev.1 runtime package completed the final repository-owned device gate on Pixel 10 Pro XL / `mustang`, Android 17 build `CP2A.260805.005`: reinstall, reboot, WebUI runtime/API, Bootguard, Dynamic Thermal validation, ZRAM, LMKD and Support Snapshot all passed with zero final failures/warnings. That historical evidence remains the stable Pixel 10 regression anchor; it does not promote newly added Pixel 11 targets.

## Promotion rule

Pixel 11 targets are promoted to the stable line while retaining Stock-only classic polling, the `+1 C` exact `VIRTUAL-SKIN` Outdoor Safe cap, and the Pixel 11 pTune block. Experimental Pixel 9 / Pixel 10a targets remain capped at Stock / Outdoor Safe +1 C with forced canary diagnostics. A local materialization pass, build-map entry, static stock archive, tester success report, single-device Stock-policy runtime pass, or read-only polling inventory does not automatically widen those limits. Higher Thermal profiles or Pixel 11 faster polling require a reviewed object-level policy change plus targeted device evidence on the exact final candidate.

The module writes `guard/support-readiness.env` at install time and refreshes it after boot. `runtime_verified` is only claimed when the active Dynamic overlay and boot/runtime contract are actually verified.
