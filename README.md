# Pixel Thermal & Memory Control V3

Lean, volume-button-driven V3 architecture — starting with the **Google Pixel 11 series** (Tensor G6: `cubs`, `grizzly`, `kodiak`, `yogi`), with additional Pixel families planned to be added back cleanly one by one.

No WebUI, no bloated multi-script wrappers — just clean, consolidated function-based shell libraries.

## Features

### 1. Tensor G6 Thermal Recovery (`tools/recovery.sh`)
- **HotHysteresis (`1.0 °C`):** Lowers hysteresis across the 7 `VIRTUAL-SKIN*` sensors (15 slots) so throttling steps down sooner once the phone cools.
- **MaxReleaseStep (`2`):** Raises release step from `1` to `2` across the 5 CPU/SOC `VIRTUAL-SKIN*` sensors (32 bindings) for faster recovery.
- **Sparse / Stock-No-Overlay:** Only modifies `thermal_info_config_common.json` when at least one toggle is enabled; when both are OFF, zero thermal files are mounted.
- **Fail-Closed OTA Auto-Revalidation:** Automatically detects firmware changes on boot, re-validates against the new stock file, and fails closed to Stock without affecting ZRAM if Google changes the stock layout.

### 2. Memory & ZRAM (`tools/memory.sh`)
- **ZRAM 100% (`lz4`):** Mounts `fstab.zram.100p` (100% RAM + 2 GiB backing device), configures `mmd` properties, and sets `vm.swappiness=100`.
- **`vm.page-cluster=0`:** Persisted post-boot to reduce 4 KB single-page swap-in latency on CPU `lz4`.
- **LMKD 1%:** Optional `ro.lmk.swap_free_low_percentage=1` with live `lmkd.reinit` (and `ctl.restart lmkd` fallback).

### 3. Volume-Button Controls & Safety (`tools/common.sh`)
- **Installer (`customize.sh`):** Interactive volume-button prompts (`Vol+` next, `Vol-` select, 30s timeout keeps current selection).
- **Magisk / KSU Action (`action.sh`):** Pure volume-button menu to toggle Recovery or Memory options and inspect live status.
- **3-Strike Bootguard:** Automatically disables the module if 3 consecutive boots fail to reach `sys.boot_completed=1`.

## Layout

```text
customize.sh          Volume-button installer
post-fs-data.sh       Bootguard check, ZRAM fstab reconcile, OTA recovery revalidation
service.sh            Boot completion verify, post-boot ZRAM/LMKD/page-cluster apply, badges
action.sh             Volume-button runtime settings & live status menu
uninstall.sh          Clean removal of config and guard state
sepolicy.rule         Read-only hal_thermal_default access for sparse overlay
tools/
  common.sh             Device-agnostic helpers, family dispatcher, volume-key UI, Bootguard
  families/
    pixel11.sh          Pixel 11 (Tensor G6) menus, boot hooks, and status badges
  recovery.sh           HotHysteresis + MaxReleaseStep patcher & OTA check
  memory.sh             ZRAM 100%, vm.page-cluster=0, LMKD 1%
  fstab.zram.100p       ZRAM 100% fstab overlay
  resetprop-rs          Property helper binary
```

## Recovery / Rollback

- Disable or remove the module in Magisk / KernelSU and reboot, or:
  ```sh
  su -c 'touch /data/adb/modules/pixel-10-pro-xl-thermal-fix/disable && reboot'
  ```
