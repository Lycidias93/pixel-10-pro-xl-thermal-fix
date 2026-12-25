# Pixel Thermal & Memory Control V3

Lean, volume-button-driven, family-dispatched V3 architecture — supporting the **Google Pixel 10 (Tensor G5)** and **Pixel 11 (Tensor G6)** series, with additional Pixel families planned to be added cleanly one by one.

No WebUI, no bloated multi-script wrappers — just clean, consolidated function-based shell libraries.

## Supported Pixel Families

| Family | Devices | Documentation & Test Findings |
| :--- | :--- | :--- |
| **Pixel 10 Series** (Tensor G5) | `frankel`, `blazer`, `mustang`, `rango` | [docs/pixel10series.md](docs/pixel10series.md) |
| **Pixel 11 Series** (Tensor G6) | `cubs`, `grizzly`, `kodiak`, `yogi` | [docs/pixel11series.md](docs/pixel11series.md) |

## Core Features

### 1. Family-Dispatched Thermal & Recovery
- **Recovery Toggles:** Faster thermal cooldown (`HotHysteresis`) and frequency recovery (`MaxReleaseStep`) tailored per Pixel family.
- **Thermal Profiles (`Stock / +1 °C / +2 °C / +3 °C`):** Shifts lower/mid CPU/SOC + Skin throttling tiers while keeping `EMERGENCY`, `SHUTDOWN`, and charging/battery/modem safety configs 100% stock.
- **Sparse / Stock-No-Overlay:** Only mounts modified thermal config(s) when enabled; when set to Stock, zero thermal files are mounted.
- **Fail-Closed OTA Auto-Revalidation:** Automatically detects firmware changes on boot, re-validates against the new stock file, and fails closed to Stock without affecting ZRAM on layout mismatch.

### 2. Memory & ZRAM (`tools/memory.sh`)
- **ZRAM 100% (`lz77eh` on Pixel 10 / `lz4` on Pixel 11):** Mounts `fstab.zram.100p` (100% RAM + 2 GiB backing device), configures `mmd` properties (using Emerald Hill hardware `lz77eh` on Tensor G5 and CPU `lz4` on Tensor G6), and sets `vm.swappiness=100` (enabled by default on fresh install).
- **Emerald Hill Max-Freq Lock (Pixel 10 only):** Optional post-Bootguard devfreq `min_freq = max_freq` lock for the Tensor G5 Emerald Hill accelerator, with baseline capture and live restore (`OFF` / Adaptive by default).
- **`vm.page-cluster=0`:** Persisted post-boot to reduce 4 KB single-page swap-in latency (applies live).
- **LMKD 1%:** Optional `ro.lmk.swap_free_low_percentage=1` with live `lmkd.reinit` (and `ctl.restart lmkd` fallback).

### 3. Volume-Button Controls & Safety (`tools/common.sh`)
- **Installer (`customize.sh`):** Interactive volume-button prompts (`Vol+` next, `Vol-` select, 30s timeout keeps current selection). All options default to **Stock (`OFF`)** except **ZRAM 100%** (`ON`).
- **Magisk / KSU Action (`action.sh`):** Pure volume-button menu to toggle Recovery, Thermal Profile, or Memory options and inspect live status.
- **Manager Status Badges (`module.prop`):** Compact icon-first status (`🟢` live · `🟡` reboot pending · `🔴` fail-closed · `⚪` stock).
- **3-Strike Bootguard:** Automatically disables the module if 3 consecutive boots fail to reach `sys.boot_completed=1`.

## Layout

```text
customize.sh          Volume-button installer
post-fs-data.sh       Bootguard check, ZRAM fstab reconcile, OTA recovery revalidation
service.sh            Boot completion verify, post-boot ZRAM/LMKD/page-cluster apply, badges
action.sh             Volume-button runtime settings & live status menu
uninstall.sh          Clean removal of config and guard state
sepolicy.rule         Read-only hal_thermal_default access for sparse overlay
docs/
  pixel10series.md      Pixel 10 (Tensor G5) thermal tables, Emerald Hill ZRAM & verification guide
  pixel11series.md      Pixel 11 (Tensor G6) thermal tables, recommended setup & test findings
tools/
  common.sh             Device-agnostic helpers, family dispatcher, volume-key UI, Bootguard
  families/
    pixel10.sh          Pixel 10 (Tensor G5) menus, boot hooks, and status badges
    pixel11.sh          Pixel 11 (Tensor G6) menus, boot hooks, and status badges
  recovery.sh           Pixel 10 & 11 HotHysteresis + MaxReleaseStep + Thermal Profile patcher
  memory.sh             ZRAM 100% (lz77eh / lz4), Emerald Hill lock, vm.page-cluster=0, LMKD 1%
  fstab.zram.100p       ZRAM 100% fstab overlay
  resetprop-rs          Property helper binary
```

## Recovery / Rollback

- Disable or remove the module in Magisk / KernelSU and reboot, or:
  ```sh
  su -c 'touch /data/adb/modules/pixel-10-pro-xl-thermal-fix/disable && reboot'
  ```
