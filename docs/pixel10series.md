# Pixel 10 Series (Tensor G5) — Guide & Reference

## Supported Devices

| Device | Codename | Target Thermal Config(s) |
| :--- | :--- | :--- |
| Pixel 10 | `frankel` | `/vendor/etc/thermal_info_config_throttling.json` + `/vendor/etc/thermal_info_config.json` (`VIRTUAL-SKIN-CPU-LIGHT-ODPM` override) |
| Pixel 10 Pro | `blazer` | `/vendor/etc/thermal_info_config_throttling.json` + `/vendor/etc/thermal_info_config.json` (`VIRTUAL-SKIN-CPU-LIGHT-ODPM` override) |
| Pixel 10 Pro XL | `mustang` | `/vendor/etc/thermal_info_config_throttling.json` |
| Pixel 10 Pro Fold | `rango` | `/vendor/etc/thermal_info_config.json` |

All 4 devices were verified against stock `CP4A.261205.008.B3` Google OTA images (36/36 mode matrix pass).

> **Note on Pixel 10a (`stallion`):** `stallion` runs on Tensor G4 (`zumapro`) with the Pixel 9 single-file thermal layout (`thermal-cpufreq-*`, `thermal-gpufreq-0`, `tpu_cooling`) rather than Tensor G5 (`laguna`), so it is intentionally excluded from the `pixel10` family.

---

## Thermal & Recovery Details (`tools/recovery.sh`)

- **HotHysteresis (`1.0 °C`):** Lowers hysteresis across 7 `VIRTUAL-SKIN*` sensors (15 slots) so throttling steps down ~0.9 °C sooner once skin cools after a burst.
- **MaxReleaseStep (`2`):** Raises release step from `1` to `2` across 5 CPU/SOC `VIRTUAL-SKIN*` sensors (**44 total bindings** across Tensor G5's 4 uclamp clusters + `cpufreq-cpu0/2` + `big_and_big_mid` + `gpu` + `tpu`; stock already sets 10 base bindings to `2`, and the remaining **34** `Profile` / `LIGHT-ODPM` / `big_and_big_mid` / `SOC` bindings are raised from `1` → `2`).
- **Thermal Profile (`Stock / +1 °C / +2 °C / +3 °C`):** Shifts 15 lower/mid `HotThreshold` slots across the 6 CPU/SOC + Skin PID sensors while keeping **bold** safety tiers (`CRITICAL` on SOC, `EMERGENCY`, `SHUTDOWN`) and all other sensors (`VIRTUAL-SKIN-SOC-EXTREME`, `VIRTUAL-SKIN-HINT`, modem, battery, charging, USB, speaker) **100% stock**:

| Sensor | Controls | Stock | +1 °C | +2 °C | +3 °C |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `VIRTUAL-SKIN` | Skin callback (`aurora`) | `NAN, 39, 43, 45, 46.5,` **`52, 55.0`**\* | `NAN, 40, 44, 46, 47.5,` **`52, 55.0`**\* | `NAN, 41, 45, 47, 48.5,` **`52, 55.0`**\* | `NAN, 42, 46, 48, 49.5,` **`52, 55.0`**\* |
| `VIRTUAL-SKIN-CPU-LIGHT-ODPM` | CPU freqs (`cpu0/2`, `big_and_big_mid`) | `NAN, 37.0, 39.0, NAN, NAN, NAN, NAN`\*\* | `NAN, 38.0, 40.0, NAN, NAN, NAN, NAN`\*\* | `NAN, 39.0, 41.0, NAN, NAN, NAN, NAN`\*\* | `NAN, 40.0, 42.0, NAN, NAN, NAN, NAN`\*\* |
| `VIRTUAL-SKIN-CPU-MID` | CPU uclamp (`0/2/5/7`) | `NAN, 39.0, 41.0, NAN, NAN, NAN, NAN` | `NAN, 40.0, 42.0, NAN, NAN, NAN, NAN` | `NAN, 41.0, 43.0, NAN, NAN, NAN, NAN` | `NAN, 42.0, 44.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-CPU-ODPM` | CPU freqs (`cpu0/2`, `big_and_big_mid`) | `NAN, 39.0, 41.0, NAN, NAN, NAN, NAN` | `NAN, 40.0, 42.0, NAN, NAN, NAN, NAN` | `NAN, 41.0, 43.0, NAN, NAN, NAN, NAN` | `NAN, 42.0, 44.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-CPU-HIGH` | CPU uclamp (`0/2/5/7`) | `NAN, 41.0, 43.0, NAN, NAN, NAN, NAN` | `NAN, 42.0, 44.0, NAN, NAN, NAN, NAN` | `NAN, 43.0, 45.0, NAN, NAN, NAN, NAN` | `NAN, 44.0, 46.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-SOC` | CPU + GPU + TPU | `NAN, 37.0, 39.0, 41.0,` **`45.0, 46.5, 52.0`** | `NAN, 38.0, 40.0, 42.0,` **`45.0, 46.5, 52.0`** | `NAN, 39.0, 41.0, 43.0,` **`45.0, 46.5, 52.0`** | `NAN, 40.0, 42.0, 44.0,` **`45.0, 46.5, 52.0`** |

\* On `rango` (Pixel 10 Pro Fold), stock `VIRTUAL-SKIN` `EMERGENCY` / `SHUTDOWN` tiers are **`53.0, 56.5`** and remain 100% stock.  
\*\* On `frankel` (Pixel 10) and `blazer` (Pixel 10 Pro), `thermal_info_config.json` overrides `VIRTUAL-SKIN-CPU-LIGHT-ODPM` with stock `36.0, 39.0` → shifted to `37.0, 40.0` (`+1 °C`), `38.0, 41.0` (`+2 °C`), or `39.0, 42.0` (`+3 °C`). Both files are patched and fail-closed validated atomically.

---

## Memory & Emerald Hill (`tools/memory.sh`)

- **ZRAM 100% (`lz77eh`):** Tensor G5 includes Google's **Emerald Hill (`lz77eh`)** hardware ZRAM compression engine. `tools/memory.sh` automatically selects `lz77eh` on `pixel10` (while `pixel11` stays on CPU `lz4`), mounts `fstab.zram.100p` (100% RAM + 2 GiB backing device), and sets `vm.swappiness=100`.
- **Emerald Hill Max-Freq Lock (`ZRAM_EMERALD_OC`, optional):**
  - Default is **OFF (Adaptive / Stock)**.
  - When enabled, applies **post-Bootguard** (`service.sh`) by locking the Emerald Hill devfreq node's `min_freq` to its kernel-exposed `max_freq` OPP (never overclocking above kernel OPP).
  - Saves the original `min_freq` baseline in `guard/eh-baseline.tsv` and restores it live when disabled.
  - Trade-off: eliminates Emerald Hill ramp-up latency under heavy memory churn, at the cost of slightly higher idle/active power draw.

---

## Recommended Daily Setup

| Option | Recommended | Notes |
| :--- | :--- | :--- |
| **HotHysteresis** | **ON (`1.0 °C`)** | Releases throttling sooner after warm bursts. |
| **MaxReleaseStep** | **ON (`2`)** | Zero extra heat; speeds up frequency recovery across the 34 remaining `1`-step bindings. |
| **Thermal Profile** | **`+2 °C` (Outdoor Plus)** | Balanced sustained performance and safety (`+1 °C` for cooler skin, `+3 °C` for heavy sustained loads). |
| **ZRAM 100% (`lz77eh`)** | **ON** | Doubles compressed swap (~100% RAM) using Tensor G5's Emerald Hill hardware accelerator. |
| **Emerald Hill Max-Freq Lock** | **OFF (Adaptive)** | Optional: turn ON if you prefer maximum ZRAM throughput over adaptive power saving. |
| **`vm.page-cluster=0`** | **ON** | Reduces 4 KB swap-in latency on ZRAM (applies live). |
| **LMKD `1%`** | **ON** | Reduces premature background app kills while ZRAM has free space (applies live). |

---

## Verifying the Mod Is Live on Your Device

1. **Check Manager badges:** `🟢` means active in ThermalHAL/kernel; `🟡` means staged (reboot required); `🔴` means fail-closed; `⚪` means Stock.
2. **Verify loaded ThermalHAL thresholds via ADB:**
   ```sh
   adb shell su -c "dumpsys android.hardware.thermal.IThermal/default | grep -iE 'Name: VIRTUAL-SKIN( |-CPU-|-SOC ).*hotThrottlingThreshold'"
   ```
   With `+2 °C`, `VIRTUAL-SKIN` should show `[nan 41 45 47 48.5 52 55]` (`53 56.5` on `rango`) and `VIRTUAL-SKIN-SOC` should show `[nan 39 41 43 45 46.5 52]`.
3. **Verify ZRAM (`lz77eh`) & Emerald Hill via ADB:**
   ```sh
   adb shell su -c "cat /sys/block/zram0/disksize /sys/block/zram0/comp_algorithm /proc/sys/vm/page-cluster; getprop ro.lmk.swap_free_low_percentage"
   ```
   Check that `[lz77eh]` is active in `comp_algorithm`. If Emerald Hill Max-Freq Lock is enabled, verify `min_freq` matches `max_freq` under `/sys/class/devfreq/*emerald*` (or `*eh*`).
