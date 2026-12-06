# Release notes

Release notes are repository documentation and are never included in the flashable Magisk ZIP.

## Stable
- [2.0.4](2.0.4.md) — current stable release.
- [2.0.3](2.0.3.md) — previous stable release.
- [2.0.2](2.0.2.md) — previous stable release.
- [2.0.1](2.0.1.md) — historical stable release.

## V2 alpha line
- [2.1.0-alpha.11](2.1.0-alpha.11.md) — current public prerelease with automatic OTA Thermal revalidation, Tensor G6 support refinements and reliable unchanged-reboot Bootguard.
- [2.1.0-alpha.10](2.1.0-alpha.10.md) — previous public prerelease extending sparse/no-overlay Thermal materialization to Pixel 9/10.
- [2.1.0-alpha.9](2.1.0-alpha.9.md) — previous public prerelease with hardware-accepted Tensor G6 sparse Thermal overlays and byte-exact preservation of untouched stock files.
- [2.1.0-alpha.7](2.1.0-alpha.7.md) — previous public prerelease with integrated Pixel 11 recovery controls, stock-no-overlay behavior and corrected prerelease updates.
- [2.1.0-alpha.6](2.1.0-alpha.6.md) — previous public prerelease with experimental Pixel 11 support, HUP-safe standalone WebUI launch and post-Alpha5 reliability fixes.
- [2.1.0-alpha.5](2.1.0-alpha.5.md) — previous public prerelease with KsuWebUI embedded launch plus the complete user-facing Alpha4 WebUI and reliability changes.
- [2.1.0-alpha.4](2.1.0-alpha.4.md) — superseded Alpha4 notes retained for history; its user-facing changes are included cumulatively in Alpha5.
- [2.1.0-alpha.3](2.1.0-alpha.3.md) — previous public vNext prerelease with reboot-safe ZRAM Action enable/disable and the expanded single-device-family line.
- [2.0.0-alpha.3-dev.21](2.0.0-alpha.3-dev.21.md) — historical public device-tested prerelease with Magisk resetprop-first LMKD behavior.

- [2.0.0-alpha.3-dev.19](2.0.0-alpha.3-dev.19.md) — unreleased guarded LMKD early-test and V2 cleanup source.
- [2.0.0-alpha.3-dev.18](2.0.0-alpha.3-dev.18.md) — unreleased EH UX/evidence hardening and controlled `v2` to `main` promotion preparation.
- [2.0.0-alpha.3-dev.17 — public cumulative prerelease](2.0.0-alpha.3-dev.17-public.md) — public Alpha changes and verified Mustang evidence since dev.10.
- [2.0.0-alpha.3-dev.17](2.0.0-alpha.3-dev.17.md) — private install-state preservation and choice-aware verification correction.
- [Next public prerelease — cumulative changes since dev.10](public-prerelease-next-since-dev.10.md) — retained preparation draft and release gate evidence.
- [2.0.0-alpha.3-dev.16](2.0.0-alpha.3-dev.16.md) — private Magisk staging and packaged-debug correction preserving the dev.15 defaults/menu work.
- [2.0.0-alpha.3-dev.15](2.0.0-alpha.3-dev.15.md) — private menu/defaults corrective build with transactional ZRAM layout changes and full route-matrix verification.
- [2.0.0-alpha.3-dev.14](2.0.0-alpha.3-dev.14.md) — private corrective test build with physical EH alias deduplication, migration-safe restore, adaptive defaults, stock LMK policy, and distinct risk observability.
- [2.0.0-alpha.3-dev.6](2.0.0-alpha.3-dev.6.md) — Dynamic V2 alignment with runtime validation and guarded profile changes.
- [2.0.0-alpha.3-dev.2](2.0.0-alpha.3-dev.2.md) — earlier public lean development prerelease.
- [2.0.0-alpha.2](2.0.0-alpha.2.md) — previous public guarded Android 17 Pixel 10 prerelease.
- [1.5.2-universal-v2-alpha.2-candidate.1](1.5.2-universal-v2-alpha.2-candidate.1.md) — internal Bootguard and pTune correction candidate.
- [1.5.2-universal-v2-alpha.1](1.5.2-universal-v2-alpha.1.md) — first public Dynamic V2 alpha.

## Layout contract

- New release notes belong in this directory.
- Root-level `RELEASE_NOTES_*` files are rejected by CI.
- The deterministic module builder excludes the entire `release-notes/` directory.
- Immutable changelog URLs already published for older releases remain valid at their historical commit references.
