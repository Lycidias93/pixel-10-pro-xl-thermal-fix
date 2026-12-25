# Pixel 11 Series (Tensor G6) — Guide & Test Findings

## Supported Devices

| Device | Codename | Target Thermal Config |
| :--- | :--- | :--- |
| Pixel 11 | `cubs` | `/vendor/etc/thermal_info_config_common.json` |
| Pixel 11 Pro | `grizzly` | `/vendor/etc/thermal_info_config_common.json` |
| Pixel 11 Pro XL | `kodiak` | `/vendor/etc/thermal_info_config_common.json` |
| Pixel 11 Pro Fold | `yogi` | `/vendor/etc/thermal_info_config.json` |

All 4 devices were verified against stock `CP4A.261205.008.B2` Google factory images.

---

## Thermal & Recovery Details (`tools/recovery.sh`)

- **HotHysteresis (`1.0 °C`):** Lowers hysteresis across 7 `VIRTUAL-SKIN*` sensors (15 slots) so throttling steps down ~0.9 °C sooner once skin cools after a burst.
- **MaxReleaseStep (`2`):** Raises release step from `1` to `2` across 5 CPU/SOC `VIRTUAL-SKIN*` sensors (32 bindings; `yogi`'s stock `gpu=2` is preserved) for 2x faster frequency recovery.
- **Thermal Profile (`Stock / +1 °C / +2 °C / +3 °C`):** Shifts 15 lower/mid `HotThreshold` slots across the 6 CPU/SOC + Skin PID sensors while keeping **bold** safety tiers (`CRITICAL` on SOC, `EMERGENCY`, `SHUTDOWN`) and all other sensors (`VIRTUAL-SKIN-SOC-EXTREME`, `VIRTUAL-SKIN-HINT`, modem, battery, charging, USB, speaker) **100% stock**:

| Sensor | Controls | Stock | +1 °C | +2 °C | +3 °C |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `VIRTUAL-SKIN` | Skin callback (`aurora`) | `NAN, 39.0, 43.0, 45.0, 46.5,` **`52.0, 65.0`** | `NAN, 40.0, 44.0, 46.0, 47.5,` **`52.0, 65.0`** | `NAN, 41.0, 45.0, 47.0, 48.5,` **`52.0, 65.0`** | `NAN, 42.0, 46.0, 48.0, 49.5,` **`52.0, 65.0`** |
| `VIRTUAL-SKIN-CPU-LIGHT-ODPM` | CPU freqs (`cpu0/2/6`) | `NAN, 37.0, 39.0, NAN, NAN, NAN, NAN` | `NAN, 38.0, 40.0, NAN, NAN, NAN, NAN` | `NAN, 39.0, 41.0, NAN, NAN, NAN, NAN` | `NAN, 40.0, 42.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-CPU-MID` | CPU uclamp (`cpu0/2/6`) | `NAN, 39.0, 41.0, NAN, NAN, NAN, NAN` | `NAN, 40.0, 42.0, NAN, NAN, NAN, NAN` | `NAN, 41.0, 43.0, NAN, NAN, NAN, NAN` | `NAN, 42.0, 44.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-CPU-ODPM` | CPU freqs (`cpu0/2/6`) | `NAN, 39.0, 41.0, NAN, NAN, NAN, NAN` | `NAN, 40.0, 42.0, NAN, NAN, NAN, NAN` | `NAN, 41.0, 43.0, NAN, NAN, NAN, NAN` | `NAN, 42.0, 44.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-CPU-HIGH` | CPU uclamp (`cpu0/2/6`) | `NAN, 41.0, 43.0, NAN, NAN, NAN, NAN` | `NAN, 42.0, 44.0, NAN, NAN, NAN, NAN` | `NAN, 43.0, 45.0, NAN, NAN, NAN, NAN` | `NAN, 44.0, 46.0, NAN, NAN, NAN, NAN` |
| `VIRTUAL-SKIN-SOC` | CPU + GPU + TPU | `NAN, 37.0, 39.0, 41.0,` **`45.0, 46.5, 52.0`** | `NAN, 38.0, 40.0, 42.0,` **`45.0, 46.5, 52.0`** | `NAN, 39.0, 41.0, 43.0,` **`45.0, 46.5, 52.0`** | `NAN, 40.0, 42.0, 44.0,` **`45.0, 46.5, 52.0`** |

- Strict ascending-order validation fails closed to Stock on any OTA layout mismatch.

---

## Recommended Daily Setup

| Option | Recommended | Notes |
| :--- | :--- | :--- |
| **HotHysteresis** | **ON (`1.0 °C`)** | Releases throttling sooner after warm bursts; held a higher steady-state floor in 10-min testing. |
| **MaxReleaseStep** | **ON (`2`)** | Zero extra heat; doubles frequency recovery speed on cooldown. |
| **Thermal Profile** | **`+2 °C` (Outdoor Plus)** | Best balance of sustained smoothness and safety. Use `+1 °C` for a cooler phone, or `+3 °C` for heavy sustained gaming. |
| **ZRAM 100% (`lz4`)** | **ON** | Doubles compressed swap (~100% RAM) on fast CPU `lz4`. |
| **`vm.page-cluster=0`** | **ON** | Reduces 4 KB swap-in latency on ZRAM (applies live). |
| **LMKD `1%`** | **ON** | Reduces premature background app kills while ZRAM has free space (applies live). |

---

## Testing & Real-World Findings (What to Check)

### Why short benchmarks (like a single Geekbench run) barely change
A single cool-phone Geekbench 6 run lasts ~2.5 minutes and typically peaks around `~37–38 °C` `VIRTUAL-SKIN` right at the end. Even on Stock, heavier CPU/SOC skin throttling only ramps up at `37 / 39 / 41 °C`, so single burst runs are mostly limited by Tensor G6's peak clocks/power ceiling rather than skin thermal throttling.

### How to actually test the thermal mod
Use a **sustained 10–15 minute load** where skin temp actually sits in the `38–43 °C` band:
- **CPU Throttling Test (10–15 min)** — look at how long it holds >80%, the recovery after the initial dip, and the steady-state floor in the final 4 minutes.
- **3DMark Wild Life Extreme Stress Test (20 loops)** — tests CPU + GPU together (`VIRTUAL-SKIN-SOC`).
- **Back-to-back Geekbench runs** (run #2 and #3 while already warm).

> **Tip:** Run unplugged and start from roughly the same cool idle temp (~30–32 °C) when comparing profiles so charging heat doesn't skew results.

### Reference Hardware Results (Pixel 11 Pro `grizzly`, Android 17 `CP4A.261205.008.B2`)
10-minute CPU Throttling Test comparing `HotHysteresis ON (1.0 °C)` vs `Stock (1.9 °C)` (both with `MaxReleaseStep=2` and `+2 °C`):

| Metric | `Combined` (`HotHysteresis 1.0 °C` + `MRS 2` + `+2 °C`) | `HotHysteresis Stock` (`1.9 °C` + `MRS 2` + `+2 °C`) |
| :--- | :---: | :---: |
| **10-min Average** | **65.84%** | 65.61% |
| **Minutes 1–3** | Held **81–98%** for 3 full minutes | Held **81–98%** |
| **Steady State (Min 7–10)** | **57.24%** (`56–59%` tight band, zero oscillation) | 56.36% (dipped to **52%** in Min 9) |

---

## Verifying the Mod Is Live on Your Device

1. **Check Manager badges:** `🟢` means active in ThermalHAL/kernel; `🟡` means staged (reboot required); `🔴` means fail-closed; `⚪` means Stock.
2. **Verify loaded ThermalHAL thresholds via ADB:**
   ```sh
   adb shell su -c "dumpsys android.hardware.thermal.IThermal/default | grep -iE 'Name: VIRTUAL-SKIN( |-CPU-|-SOC ).*hotThrottlingThreshold'"
   ```
   With `+2 °C`, `VIRTUAL-SKIN` should show `[nan 41 45 47 48.5 52 65]` and `VIRTUAL-SKIN-SOC` should show `[nan 39 41 43 45 46.5 52]`.
3. **Verify Memory & ZRAM via ADB:**
   ```sh
   adb shell su -c "cat /sys/block/zram0/disksize /sys/block/zram0/comp_algorithm /proc/sys/vm/page-cluster; getprop ro.lmk.swap_free_low_percentage"
   ```
