# vNext 2.1 device validation matrix

This matrix tracks the evidence level for the Android 17 vNext device-expansion line. Pixel 10, Pixel 10a, Pixel 9-series and the experimental Pixel 11-series targets are carried by the same module line.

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
| Pixel 11 | `cubs` | 17 | `platform_admitted` | bounded Include graph from `thermal_info_config.json` | No device-specific stock export/runtime package yet | **Stock only** | +1 C, exact `VIRTUAL-SKIN` only | blocked on experimental target | Stock graph + install/reboot + runtime package |
| Pixel 11 Pro | `grizzly` | 17 | `runtime_verified` Alpha7 family recovery/WebUI acceptance | bounded Include graph from `thermal_info_config.json` | Harish stock archive established the 10-file Thermal graph plus standalone `thermal_powerbudgets.json` and 35/35 stock `PollingDelay=300000` values. Exact PR #194 baseline candidate SHA-256 `461b150d6ebfc59dbb905fb0f29070c010a938a4b23dd490210e65a7ef83ff3f` passed on `CD1A.260714.001.A9`: module active, Bootguard `full_pass`, readiness `runtime_verified`, 35/35 classic `PollingDelay=300000` preserved and 0 `5000`. Harish later found `PassiveDelay 7000 -> 5000` caused severe prime-core/single-core regression; with recovery tuning retained and PassiveDelay Stock he reported about 2.3k single / 7k multi in Geekbench 7. The accepted Alpha7 candidate keeps both polling/timing fields Stock and exposes independent HotHysteresis and MaxReleaseStep recovery toggles; their four effective states are Stock, HotHysteresis-only (15 admitted slot changes), MaxReleaseStep-only (32 admitted binding changes), and both enabled (derived internal `combined`, 15+32); family-specific install/Action/WebUI controls and config-first page-cluster selection are aligned. | Classic `PollingDelay`: **Stock only**. `PassiveDelay`: **Stock only / no control**. | Outdoor Safe **+1 C max**, exact master `VIRTUAL-SKIN` only; real-layout regression proves CPU/SOC derivatives and WLAN/BT remain unchanged | blocked on experimental target | Keep Alpha7 as the Pixel 11 regression baseline; any later recovery, polling/timing, WebUI or Thermal-policy change must repeat the same-device four-state and exact-target checks before promotion |
| Pixel 11 Pro XL | `kodiak` | 17 | `platform_admitted` | bounded Include graph from `thermal_info_config.json` | No device-specific stock export/runtime package yet | **Stock only** | +1 C, exact `VIRTUAL-SKIN` only | blocked on experimental target | Stock graph + install/reboot + runtime package |
| Pixel 11 Pro Fold | `yogi` | 17 | `platform_admitted` | bounded Include graph from `thermal_info_config.json` | No device-specific stock export/runtime package yet | **Stock only** | +1 C, exact `VIRTUAL-SKIN` only | blocked on experimental target | Stock graph + install/reboot + runtime package |

## Pixel 11 initial safety envelope

Pixel 11 support does not reuse the old three-file assumption. The vNext materializer resolves a bounded Include closure rooted at `thermal_info_config.json`, accepts only known Thermal-config basenames under the local vendor Thermal directory, rejects missing includes and cycles, hashes/caches every controlled source file, and validates that only admitted bytes changed.

The initial Tensor G6 policy is deliberately narrower than Pixel 9/10:

1. classic `PollingDelay` remains mandatory Stock on Pixel 11; the existing global `300000 -> 5000` path stays blocked. `PassiveDelay` tuning has been removed after real-device performance regression and remains Stock-only. Family-local Recovery exposes independent HotHysteresis and MaxReleaseStep toggles; benchmark Stock, each toggle in isolation, and the derived both-enabled state;
2. Outdoor Safe is capped at `+1 C` and may change only the exact master `VIRTUAL-SKIN` sensor in the real G6 `thermal_info_config_common.json` layout; CPU/SOC derivative sensors, WLAN/BT/MMW, modem, charge and protection objects are explicit non-target regression guards;
3. `cellular-emergency`, `VIRTUAL-SKIN-*` derivative/model/charging sensors and `OVER-35C` sensors are not Outdoor targets on Pixel 11;
4. pTune coexistence override is blocked;
5. automatic OTA profile switching is disabled and firmware transitions require reinstall while Pixel 11 remains experimental;
6. local graph/materialization validation is not a runtime-verification claim.

The Pixel 11 Pro source archive established the new graph layout and the continued 300-second stock polling behavior. Runtime acceptance is tracked separately and is now complete for the exact PR #194 candidate on `grizzly` / build `CD1A.260714.001.A9`.

The integrated Alpha7 candidate subsequently completed the requested `grizzly` hardware matrix: Stock + ZRAM remained stock-no-overlay, HotHysteresis and MaxReleaseStep worked independently and together, WebUI/Action state stayed aligned, and the quick regression check passed. PR #199 was then integrated into the Alpha7 line without widening the Stock-only polling/timing policy.

The accepted Alpha7 candidate synchronizes the Pixel 11 installer, Action dashboard, standalone WebUI and manager-card markers around one family contract. ZRAM page-cluster becomes a persisted install/runtime sub-choice but remains post-Bootguard gated. The standalone capabilities payload deliberately stays on the pinned generic v1 schema (no top-level `device_family`) while runtime/status carries family context; this avoids the embedded-host startup failure observed in the earlier candidate.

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

## Existing Mustang runtime gate

The corrected Alpha4 dev.1 runtime package completed the final repository-owned device gate on Pixel 10 Pro XL / `mustang`, Android 17 build `CP2A.260805.005`: reinstall, reboot, WebUI runtime/API, Bootguard, Dynamic Thermal validation, ZRAM, LMKD and Support Snapshot all passed with zero final failures/warnings. That historical evidence remains the stable Pixel 10 regression anchor; it does not promote newly added Pixel 11 targets.

## Promotion rule

Experimental Pixel 9 / Pixel 10a / Pixel 11 targets remain capped at Stock / Outdoor Safe +1 C. Pixel 11 additionally remains Stock-polling-only. A local materialization pass, build-map entry, static stock archive, tester success report, single-device Stock-policy runtime pass, or read-only polling inventory does not automatically widen those limits. Higher Thermal profiles or Pixel 11 faster polling require a reviewed object-level policy change plus targeted device evidence on the exact final candidate.

The module writes `guard/support-readiness.env` at install time and refreshes it after boot. `runtime_verified` is only claimed when the active Dynamic overlay and boot/runtime contract are actually verified.

## Alpha11 Mustang hardware acceptance (2026-12-06)

Exact released prerelease: `2.1.0-alpha.11` (`1016261`), source commit `37a53075220eedd91ac1f1f9b11282c782ab5657`, ZIP SHA-256 `3315c196ba94809a35005d628314df5965284cb780bf92e03478e34eddf25cff` (2,738,041 bytes). [Exact-source CI](https://github.com/Lycidias93/pixel-10-pro-xl-thermal-fix/actions/runs/47577955576) passed. This is Pixel 10 Pro XL / `mustang`, Android 17, build `CP3A.261005.005` only; no new family-wide or Stable promotion.

- Installation: Magisk exit 0; 83/83 staged package files matched; 108/108 expected preboot runtime files matched; fresh verified Alpha10 rollback retained. After reboot, 83/83 installed package files matched, all 18 selected original settings were preserved, all three active vendor Thermal JSONs matched the validated module overlays. Thermal directory/file permissions passed (0755/0644). Device verifier baseline PASS, evidence complete, zero failures and warnings, support snapshot passed.
- Runtime: module polling 5 s, Outdoor Extended +3 C, ZRAM 100% adaptive `lz77eh`, swappiness 100, page-cluster policy Stock, Recovery Stock, LMKD 1% property and same-boot reload verified. Initial installer ZRAM-normalization warning did not reproduce on isolated before/after configs; actual boot normalization, layout reconciliation and postboot property reapply passed. The original warning cause remains unconfirmed.
- Bootguard #229: verbose first boot full PASS; explicit logging-only change to Silent preserved every other config line. Full boot at 21:04:16 CET, success at 21:05:03, new signature `7bebfd2730084b221993c7f59193329b604c127f85f3bc94875e075b91b5ffc1`. A separate unchanged manual reboot at 21:14:32 CET logged `mode=fast reason=unchanged_verified_state action=no_full_verify`. The stored signature and config digest remained identical, all three active vendor overlays matched, ZRAM/LMKD remained active, no pending module/guard flags, readiness `runtime_verified`, subsequent mode prediction fast. This proves the unchanged-config Fast path on this exact device; the configured page-cluster policy was Stock, not a separate forced-zero or OTA-transition test.
- WebUI Core 0.7.2 pinned to `438377217984c575d9caaa0ce401e990ca5cc343`: server self-test and loopback bootstrap PASS, all nine page-referenced JS/CSS assets HTTP 200; capabilities/status/log/jobs/notifications-status and both declared inventories passed. Unauthenticated status HTTP 401; foreign-Origin POST and missing request guard POST HTTP 403; valid typed debug-silent dry-run HTTP 200; request cleanup and unchanged config verified. Config capability disabled (Settings config round-trip not applicable); optional v03/v04 capability endpoints disabled. Android Chrome launch succeeded, but scoped DevTools browser-control/authoritative-reload automation timed out; no full interactive browser or production manager-environment parity verdict is claimed. No productive action or setting changed during these HTTP/browser checks. The final state is still fast-ready.

Acceptance: exact-device runtime and actual Fast-Bootguard **PASS**; WebUI server/API/security/static evidence **PASS**, interactive browser release audit **pending**. No actual OTA transition, forced-zero page-cluster or Stock-vs-5s A/B performance test was performed in this acceptance. Retain issue #217 for separate Thermal simplification/recovery work. Do not equate this evidence with full WebUI release readiness or Stable release approval.

### Alpha11 Mustang OMEN real-browser follow-up (2026-12-06)

The previously pending interactive browser path was exercised on the exact installed Alpha11 through OMEN/WSL (`codexremote`), sandboxed Chrome for Testing 158.0.8127.107, using a local-only SSH relay to the Pixel's actual production module WebUI server. The browser archive was reverified (SHA-256 `6cd5523dce2a8fe69e1578f36602afcee2ddda3d89ca8030abe25d60929353f7`); no system packages were installed.

- Actual Logging · Silent browser control (Preview only): click -> typed POST `debug-silent`, `dry_run=true`, HTTP 200 -> authoritative status GET HTTP 200 -> active Silent state and correct observability notice. Marker: `real_browser_typed_preview_http200_status_reload=PASS` (driver v5 SHA-256 `65ac7bbd5b761f4a7637b2e967a02f5efba9583dfe9f46e8843130a5c391ae0a`). The earlier driver timeouts were observer/notice/readiness assertions; the v5 immediate post-hard-reload assertion was superseded by a bounded readiness-aware follow-up, not a module change.
- Separate real-browser hard reload confirmed authoritative Silent state; Refresh, Logs, device-matrix and validation inventories, Jobs launcher rendering, Safety, Diagnostics, absent retired toolbar, disabled Settings, clean unload and no uncaught JS exception passed. Marker: `RESULT: THERMAL_ALPHA11_OMEN_REAL_BROWSER_RELOAD_NAV_PASS` (driver v6 SHA-256 `849cdd1723b648083ab2e2eb267b9a3b110a4048ddeb2d00da17b80fba422738`, exit 0). Both drivers used the same exact installed release and unchanged configuration; no productive action or job was triggered.
- Final device readback: config SHA-256 `42537e79bd3158e9c0ea720f507d9193063d42a340d0e4ae6578d3907f8cb787` and state signature `7bebfd2730084b221993c7f59193329b604c127f85f3bc94875e075b91b5ffc1` unchanged; `mode=fast reason=unchanged_verified_state`, `runtime_verified`, safe to reboot, no control lock, zero residual request files. Pixel audit server stopped and isolated WSL browser fixture cleanup PASS.

Superseding result for the earlier pending browser evidence: **real-browser Preview action + authoritative status/hard reload + navigation PASS**. Settings write round-trip is not applicable because the candidate disables config. This is bounded exact-device browser evidence through a loopback relay; actual Android root-manager embedded-host/environment parity and the full canonical shared-template release audit are not newly proven here. No Stable promotion, OTA test, forced-zero page-cluster test, or performance A/B claim.
