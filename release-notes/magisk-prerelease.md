# Pixel Thermal & Memory Control 2.1.0-alpha.11

This is a **public vNext prerelease** for supported Android 17 Pixel devices. Stable users can stay on 2.0.4. This update includes the Alpha10 changes for users updating directly from Alpha9.

## What's new since Alpha9

- **Sparse Thermal overlays on Pixel 9/10:** only files with actual admitted Thermal changes are overlaid. Stock settings use the vendor files directly where no changes are needed.
- **Automatic OTA Thermal revalidation:** firmware updates quarantine stale overlays and revalidate the new stock configuration. Incompatible Thermal changes are disabled while ZRAM remains available.
- **Pixel 11 support:** the Pixel 11 family now uses normal vNext verification instead of experimental/canary mode. Stock-only polling and timing, the bounded Outdoor Safe +1 °C master-skin target and pTune protection remain.
- **Tensor G6 ZRAM compatibility:** supported compression is negotiated, including lz4 where applicable. Unavailable Emerald Hill controls are disabled, and obsolete frequency-lock settings are migrated while preserving other supported user choices.
- **Bootguard:** unchanged verified reboots can use the fast path without unnecessary full validation. Debug and experimental modes retain full checks.
- **Action and Thermal status fixes:** overlay permissions, firmware-state synchronization and disabled Recovery status reporting are corrected. Unavailable Recovery controls are blocked in the WebUI.
- **WebUI Core 0.7.2:** the guarded loopback interface retains standalone and embedded launch support, visibility-safe caching and optional ntfy notifications.

## Compatibility and updating

- Pixel 9 / 9a / 10a remain experimental with conservative Thermal limits.
- Pixel 10 and Pixel 11 have distinct family policies; Pixel 11 retains Stock-only classic polling/timing and independent admitted recovery controls.
- Pixel 11 Emerald Hill frequency controls and pTune coexistence override remain unavailable.
- This is not a new Stable release or a claim that every supported device/build and root manager has been hardware tested.
- Prerelease-channel users can update through the normal module update flow. Reboot after flashing before judging runtime state.
- If validation fails, use the module's status/support information and the normal root-manager disable/reboot recovery path.

## Credits

- **Harish / Codecity001** — Pixel 11 / Tensor G6 testing, ZRAM compatibility, OTA diagnostics and Bootguard fixes.
- **Allen Chang** — Canary/device evidence and Thermal-profile feedback.
- **marx161** — original project foundation and earlier module work.
- **Lycidias93** — integration, validation and release maintenance.
- Shared WebUI foundation: **[Android Root Module Standalone WebUI Template](https://github.com/Lycidias93/android-root-module-webui-template)**.
