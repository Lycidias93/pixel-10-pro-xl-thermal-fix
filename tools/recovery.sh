#!/system/bin/sh
# Unified Pixel 10 (Tensor G5) & Pixel 11 (Tensor G6) Thermal & Recovery controls:
#   - HotHysteresis (7 VIRTUAL-SKIN* sensors, 15 slots -> 1.0)
#   - MaxReleaseStep (5 CPU/SOC sensors, 32 bindings on G6 / 44 on G5 -> 2)
#   - Outdoor Thermal Profile (+1C / +2C / +3C on 6 CPU/SOC + Skin sensors,
#     15 lower/mid HotThreshold slots; EMERGENCY/SHUTDOWN/EXTREME stay stock)
# Uses sparse overlay (only modified target file(s)) or stock-no-overlay.

recovery_target_file() {
  case "$(device_codename)" in
    yogi|rango) printf '%s\n' "thermal_info_config.json" ;;
    frankel|blazer|mustang) printf '%s\n' "thermal_info_config_throttling.json" ;;
    *) printf '%s\n' "thermal_info_config_common.json" ;;
  esac
}

recovery_target_files() {
  case "$(device_codename)" in
    frankel|blazer) printf '%s\n' "thermal_info_config_throttling.json thermal_info_config.json" ;;
    *) recovery_target_file ;;
  esac
}

recovery_patch_profile() {
  _file="${1:-$(recovery_target_file)}"
  case "$(device_family)" in
    pixel10)
      case "$(device_codename):$_file" in
        frankel:thermal_info_config.json|blazer:thermal_info_config.json)
          printf '%s\n' "p10_light_override"
          ;;
        *)
          printf '%s\n' "p10_full"
          ;;
      esac
      ;;
    *)
      printf '%s\n' "p11"
      ;;
  esac
}

recovery_has_active_overlay() {
  for _f in $(recovery_target_files); do
    [ -s "$MODDIR/system/vendor/etc/$_f" ] && return 0
  done
  return 1
}

recovery_sha() {
  sha256sum "$1" 2>/dev/null | awk '{print $1}'
}

recovery_mode() {
  _hys="$(cfg_get RECOVERY_HYSTERESIS)"; [ -n "$_hys" ] || _hys=0
  _mrs="$(cfg_get RECOVERY_MAX_RELEASE_STEP)"; [ -n "$_mrs" ] || _mrs=0
  if [ "$_hys" = 1 ] && [ "$_mrs" = 1 ]; then
    printf '%s\n' combined
  elif [ "$_hys" = 1 ]; then
    printf '%s\n' hysteresis
  elif [ "$_mrs" = 1 ]; then
    printf '%s\n' max-release-step
  else
    printf '%s\n' stock
  fi
}

thermal_outdoor_delta() {
  _d="$(cfg_get THERMAL_OUTDOOR_DELTA)"
  case "$_d" in
    1|2|3) printf '%s\n' "$_d" ;;
    *) printf '%s\n' 0 ;;
  esac
}

thermal_outdoor_label() {
  case "${1:-$(thermal_outdoor_delta)}" in
    1) printf '%s\n' "Outdoor Safe (+1°C)" ;;
    2) printf '%s\n' "Outdoor Plus (+2°C)" ;;
    3) printf '%s\n' "Outdoor Extended (+3°C)" ;;
    *) printf '%s\n' "Stock" ;;
  esac
}

recovery_remove_overlay() {
  for _f in $(recovery_target_files); do
    rm -f "$MODDIR/system/vendor/etc/$_f" 2>/dev/null || true
  done
}

recovery_cache_path() {
  _file="${1:-$(recovery_target_file)}"
  _dev="$(device_codename)"
  _bld="$(device_build | tr -c 'A-Za-z0-9._-' '_')"
  printf '%s\n' "$DATA_DIR/originals/$_dev/$_bld/$_file"
}

recovery_find_stock() {
  _file="${1:-$(recovery_target_file)}"
  _cache="$(recovery_cache_path "$_file")"
  _cache_sha="${_cache}.sha256"

  if [ -s "$_cache" ] && [ -r "$_cache_sha" ]; then
    _expected="$(cat "$_cache_sha" 2>/dev/null || true)"
    if [ -n "$_expected" ] && [ "$(recovery_sha "$_cache")" = "$_expected" ]; then
      printf '%s\n' "$_cache"
      return 0
    fi
  fi

  _src=""
  if [ -n "${MINI11_STOCK_VENDOR_ETC:-}" ]; then
    [ -s "$MINI11_STOCK_VENDOR_ETC/$_file" ] && _src="$MINI11_STOCK_VENDOR_ETC/$_file"
  else
    for _dir in \
      /data/adb/magisk/mirror/vendor/etc \
      /data/adb/magisk/mirror/system/vendor/etc \
      /sbin/.magisk/mirror/vendor/etc \
      /sbin/.magisk/mirror/system/vendor/etc \
      /vendor/etc \
      /system/vendor/etc; do
      [ -s "$_dir/$_file" ] || continue
      if [ "$_dir" = /vendor/etc ] || [ "$_dir" = /system/vendor/etc ]; then
        _ov="$MODDIR/system/vendor/etc/$_file"
        if [ -s "$_ov" ] && [ "$(recovery_sha "$_dir/$_file")" = "$(recovery_sha "$_ov")" ]; then
          continue
        fi
      fi
      _src="$_dir/$_file"
      break
    done
  fi

  [ -n "$_src" ] || return 1

  mkdir -p "${_cache%/*}" 2>/dev/null || return 1
  cp -fp "$_src" "${_cache}.tmp.$$" || return 1
  mv "${_cache}.tmp.$$" "$_cache" || return 1
  recovery_sha "$_cache" > "$_cache_sha" || return 1
  chmod 0600 "$_cache" "$_cache_sha" 2>/dev/null || true
  printf '%s\n' "$_cache"
}

# Strict AWK patcher for Tensor G5/G6 thermal config JSONs.
# Supports Recovery (HotHysteresis / MaxReleaseStep) and Outdoor (+1/+2/+3 C on
# VIRTUAL-SKIN + 5 CPU/SOC PID sensors, keeping EMERGENCY/SHUTDOWN tiers stock).
# Fails closed (exit 40) if stock values, counts, or ascending order do not match.
recovery_patch_file() {
  _src="$1"
  _dst="$2"
  _mode="$3"
  _delta="${4:-0}"
  _profile="${5:-p11}"

  [ -s "$_src" ] || return 2
  case "$_mode" in stock|hysteresis|max-release-step|combined) ;; *) return 3 ;; esac
  case "$_delta" in 0|1|2|3) ;; *) return 4 ;; esac
  case "$_profile" in p11|p10_full|p10_light_override) ;; *) return 6 ;; esac
  if [ "$_mode" = stock ] && [ "$_delta" = 0 ]; then
    return 5
  fi

  LC_ALL=C awk -v recovery_mode="$_mode" -v outdoor_delta="$_delta" -v profile="$_profile" '
    function sensor_name(line, name) {
      if (!match(line, /"Name"[[:space:]]*:[[:space:]]*"[^"]+"/)) return ""
      name = substr(line, RSTART, RLENGTH)
      sub(/^.*:[[:space:]]*"/, "", name)
      sub(/"$/, "", name)
      return name
    }
    function is_target(name) {
      return name == "VIRTUAL-SKIN" ||
        name == "VIRTUAL-SKIN-HINT" ||
        name == "VIRTUAL-SKIN-CPU-LIGHT-ODPM" ||
        name == "VIRTUAL-SKIN-CPU-MID" ||
        name == "VIRTUAL-SKIN-CPU-ODPM" ||
        name == "VIRTUAL-SKIN-CPU-HIGH" ||
        name == "VIRTUAL-SKIN-SOC"
    }
    function is_cpu_target(name) {
      return name == "VIRTUAL-SKIN-CPU-LIGHT-ODPM" ||
        name == "VIRTUAL-SKIN-CPU-MID" ||
        name == "VIRTUAL-SKIN-CPU-ODPM" ||
        name == "VIRTUAL-SKIN-CPU-HIGH"
    }
    function is_mrs_target(name) {
      return is_cpu_target(name) || name == "VIRTUAL-SKIN-SOC"
    }
    function is_hot_target(name) {
      return name == "VIRTUAL-SKIN" || is_mrs_target(name)
    }
    function hys_enabled() { return recovery_mode == "hysteresis" || recovery_mode == "combined" }
    function mrs_enabled() { return recovery_mode == "max-release-step" || recovery_mode == "combined" }
    function mod_hot(name, idx) {
      if (name == "VIRTUAL-SKIN") return idx >= 2 && idx <= 5
      if (is_cpu_target(name)) return idx == 2 || idx == 3
      if (name == "VIRTUAL-SKIN-SOC") return idx >= 2 && idx <= 4
      return 0
    }
    function expected_hys(name, idx) {
      if (name == "VIRTUAL-SKIN" || name == "VIRTUAL-SKIN-HINT") {
        if (idx == 1) return "0"
        if (idx == 2 || idx == 3 || idx == 4) return "1.9"
        if (idx == 5) return "1.4"
        if (idx == 6 || idx == 7) return "1.9"
      }
      if (is_cpu_target(name)) {
        if (idx == 1 || idx == 2 || idx == 4 || idx == 5 || idx == 6 || idx == 7) return "0"
        if (idx == 3) return "1.9"
      }
      if (name == "VIRTUAL-SKIN-SOC") {
        if (idx == 1 || idx == 2) return "0"
        if (idx == 3 || idx == 4 || idx == 5) return "1.9"
        if (idx == 6) return "1.4"
        if (idx == 7) return "1.9"
      }
      return "__invalid__"
    }
    function mod_hys(name, idx) {
      if (name == "VIRTUAL-SKIN" || name == "VIRTUAL-SKIN-HINT") return idx >= 2 && idx <= 5
      if (is_cpu_target(name)) return idx == 3
      if (name == "VIRTUAL-SKIN-SOC") return idx >= 3 && idx <= 5
      return 0
    }
    function process_hys_text(text, name, out, tok, expected) {
      out = ""
      while (match(text, /[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)/)) {
        tok = substr(text, RSTART, RLENGTH)
        hys_idx++
        expected = expected_hys(name, hys_idx)
        if (expected == "__invalid__" || (tok + 0) != (expected + 0)) bad = 1
        if (hys_enabled() && mod_hys(name, hys_idx)) {
          out = out substr(text, 1, RSTART - 1) "1.0"
          if ((tok + 0) != 1.0) hys_changes++
        } else {
          out = out substr(text, 1, RSTART - 1) tok
        }
        text = substr(text, RSTART + RLENGTH)
      }
      return out text
    }
    function process_hot_text(text, name, out, tok, dot, dec, fmt, v) {
      out = ""
      while (match(text, /("NAN"|[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+))/)) {
        tok = substr(text, RSTART, RLENGTH)
        hot_idx++
        if (tok == "\"NAN\"") {
          if (mod_hot(name, hot_idx)) bad = 1
          out = out substr(text, 1, RSTART - 1) tok
        } else {
          v = tok + 0
          if (mod_hot(name, hot_idx)) {
            v = v + outdoor_delta
            if (tok ~ /[.]/) {
              dot = index(tok, ".")
              dec = length(tok) - dot
              fmt = "%." dec "f"
              tok = sprintf(fmt, v)
            } else if (v == int(v)) {
              tok = sprintf("%d", v)
            } else {
              tok = sprintf("%.1f", v)
            }
            hot_changes++
          }
          if (prev_hot_set && v <= prev_hot_val) bad = 1
          prev_hot_val = v
          prev_hot_set = 1
          out = out substr(text, 1, RSTART - 1) tok
        }
        text = substr(text, RSTART + RLENGTH)
      }
      return out text
    }
    function patch_mrs_line(line, enabled, out, token, val) {
      out = ""
      while (match(line, /"MaxReleaseStep"[[:space:]]*:[[:space:]]*[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)/)) {
        token = substr(line, RSTART, RLENGTH)
        val = token
        sub(/^.*:[[:space:]]*/, "", val)
        mrs_per_sensor[current]++
        mrs_seen++
        if ((val + 0) != 1 && (val + 0) != 2) {
          bad = 1
        } else if (enabled && (val + 0) == 1) {
          sub(/[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)$/, 2, token)
          mrs_changes++
        }
        out = out substr(line, 1, RSTART - 1) token
        line = substr(line, RSTART + RLENGTH)
      }
      return out line
    }
    BEGIN {
      current = ""; in_hys = 0; hys_idx = 0; in_hot = 0; hot_idx = 0; hot_name = ""
      prev_hot_set = 0; prev_hot_val = 0
      hys_seen = 0; mrs_seen = 0; hys_changes = 0; mrs_changes = 0
      hot_seen = 0; hot_changes = 0; bad = 0
    }
    {
      line = $0
      name = sensor_name(line)
      if (name != "") current = name

      if (recovery_mode != "stock") {
        if (in_hys) {
          closing = index(line, "]")
          if (closing > 0) {
            line = process_hys_text(substr(line, 1, closing - 1), hys_name) substr(line, closing)
            if (hys_idx != 7) bad = 1
            in_hys = 0; hys_idx = 0; hys_name = ""
          } else {
            line = process_hys_text(line, hys_name)
          }
        } else if (is_target(current) && line ~ /"HotHysteresis"[[:space:]]*:/) {
          if (seen_hys[current]++) bad = 1
          hys_seen++
          hys_name = current
          hys_idx = 0
          field_pos = index(line, "\"HotHysteresis\"")
          rel_open = index(substr(line, field_pos), "[")
          open = rel_open > 0 ? field_pos + rel_open - 1 : 0
          if (open < 1) {
            bad = 1
          } else {
            rest = substr(line, open + 1)
            closing = index(rest, "]")
            if (closing > 0) {
              line = substr(line, 1, open) process_hys_text(substr(rest, 1, closing - 1), current) substr(rest, closing)
              if (hys_idx != 7) bad = 1
              hys_idx = 0; hys_name = ""
            } else {
              line = substr(line, 1, open) process_hys_text(rest, current)
              in_hys = 1
            }
          }
        }

        if (is_mrs_target(current) && line ~ /"MaxReleaseStep"[[:space:]]*:/) {
          line = patch_mrs_line(line, mrs_enabled())
        }
      }

      if (outdoor_delta > 0) {
        if (in_hot) {
          closing = index(line, "]")
          if (closing > 0) {
            line = process_hot_text(substr(line, 1, closing - 1), hot_name) substr(line, closing)
            if (hot_idx != 7) bad = 1
            in_hot = 0; hot_idx = 0; hot_name = ""; prev_hot_set = 0
          } else {
            line = process_hot_text(line, hot_name)
          }
        } else if (is_hot_target(current) && line ~ /"HotThreshold"[[:space:]]*:/) {
          if (seen_hot[current]++) bad = 1
          hot_seen++
          hot_name = current
          hot_idx = 0
          prev_hot_set = 0
          field_pos = index(line, "\"HotThreshold\"")
          rel_open = index(substr(line, field_pos), "[")
          open = rel_open > 0 ? field_pos + rel_open - 1 : 0
          if (open < 1) {
            bad = 1
          } else {
            rest = substr(line, open + 1)
            closing = index(rest, "]")
            if (closing > 0) {
              line = substr(line, 1, open) process_hot_text(substr(rest, 1, closing - 1), current) substr(rest, closing)
              if (hot_idx != 7) bad = 1
              hot_idx = 0; hot_name = ""; prev_hot_set = 0
            } else {
              line = substr(line, 1, open) process_hot_text(rest, current)
              in_hot = 1
            }
          }
        }
      }

      print line
    }
    END {
      if (in_hys || in_hot) bad = 1
      if (profile == "p10_light_override") {
        if (recovery_mode != "stock") {
          if (mrs_per_sensor["VIRTUAL-SKIN-CPU-LIGHT-ODPM"] != 6) bad = 1
          if (hys_seen != 1 || mrs_seen != 6) bad = 1
          if (hys_enabled() && hys_changes != 1) bad = 1
          if (!hys_enabled() && hys_changes != 0) bad = 1
          if (mrs_enabled() && (mrs_changes < 5 || mrs_changes > 6)) bad = 1
          if (!mrs_enabled() && mrs_changes != 0) bad = 1
        }
        if (outdoor_delta > 0) {
          if (hot_seen != 1 || hot_changes != 2) bad = 1
        }
      } else {
        if (recovery_mode != "stock") {
          if (mrs_per_sensor["VIRTUAL-SKIN-CPU-LIGHT-ODPM"] < 1 ||
              mrs_per_sensor["VIRTUAL-SKIN-CPU-MID"] < 1 ||
              mrs_per_sensor["VIRTUAL-SKIN-CPU-ODPM"] < 1 ||
              mrs_per_sensor["VIRTUAL-SKIN-CPU-HIGH"] < 1 ||
              mrs_per_sensor["VIRTUAL-SKIN-SOC"] < 1) bad = 1
          if (profile == "p10_full") {
            if (hys_seen != 7 || mrs_seen != 44) bad = 1
            if (mrs_enabled() && (mrs_changes < 33 || mrs_changes > 44)) bad = 1
          } else {
            if (hys_seen != 7 || mrs_seen != 32) bad = 1
            if (mrs_enabled() && (mrs_changes < 31 || mrs_changes > 32)) bad = 1
          }
          if (hys_enabled() && hys_changes != 15) bad = 1
          if (!hys_enabled() && hys_changes != 0) bad = 1
          if (!mrs_enabled() && mrs_changes != 0) bad = 1
        }
        if (outdoor_delta > 0) {
          if (hot_seen != 6 || hot_changes != 15) bad = 1
        }
      }
      if (bad) exit 40
    }
  ' "$_src" > "$_dst"
}

recovery_write_state() {
  _mode="$1"
  _delta="$2"
  _out_sha="$3"
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  _tmp="$GUARD_DIR/recovery-state.env.tmp.$$"
  {
    printf 'device=%s\n' "$(device_codename)"
    printf 'build_id=%s\n' "$(device_build)"
    printf 'incremental=%s\n' "$(device_incremental)"
    printf 'fingerprint=%s\n' "$(device_fingerprint)"
    printf 'mode=%s\n' "$_mode"
    printf 'outdoor_delta=%s\n' "$_delta"
    printf 'output_sha256=%s\n' "$_out_sha"
  } > "$_tmp"
  chmod 0600 "$_tmp" 2>/dev/null || true
  mv "$_tmp" "$GUARD_DIR/recovery-state.env"
}

recovery_overlay_sha_signature() {
  _sig=""
  for _f in $(recovery_target_files); do
    _t="$MODDIR/system/vendor/etc/$_f"
    [ -s "$_t" ] || return 1
    _h="$(recovery_sha "$_t")"
    [ -n "$_h" ] || return 1
    if [ -z "$_sig" ]; then
      _sig="$_h"
    else
      _sig="${_sig}:${_h}"
    fi
  done
  printf '%s\n' "$_sig"
}

recovery_apply() {
  _mode="$(recovery_mode)"
  _delta="$(thermal_outdoor_delta)"

  if ! is_pixel11 && ! is_pixel10; then
    recovery_remove_overlay
    cfg_set RECOVERY_DISABLED 1
    log_line "RECOVERY skip reason=unsupported_device device=$(device_codename)"
    return 1
  fi

  if [ "$_mode" = stock ] && [ "$_delta" = 0 ]; then
    recovery_remove_overlay
    cfg_set RECOVERY_DISABLED 0
    recovery_write_state stock 0 none
    log_line "RECOVERY applied mode=stock outdoor_delta=0 materialization=stock-no-overlay"
    return 0
  fi

  _target_dir="$MODDIR/system/vendor/etc"
  mkdir -p "$GUARD_DIR" "$_target_dir" 2>/dev/null || return 1

  _staged_sig=""
  for _file in $(recovery_target_files); do
    _src="$(recovery_find_stock "$_file")" || {
      for _cf in $(recovery_target_files); do rm -f "$GUARD_DIR/.${_cf}.tmp.$$" 2>/dev/null || true; done
      recovery_remove_overlay
      cfg_set RECOVERY_DISABLED 1
      log_line "RECOVERY fail reason=stock_source_missing file=$_file"
      return 1
    }

    _tmp="$GUARD_DIR/.${_file}.tmp.$$"
    _prof="$(recovery_patch_profile "$_file")"
    if ! recovery_patch_file "$_src" "$_tmp" "$_mode" "$_delta" "$_prof"; then
      for _cf in $(recovery_target_files); do rm -f "$GUARD_DIR/.${_cf}.tmp.$$" 2>/dev/null || true; done
      recovery_remove_overlay
      cfg_set RECOVERY_DISABLED 1
      log_line "RECOVERY fail reason=validation_rejected file=$_file profile=$_prof mode=$_mode outdoor_delta=$_delta"
      return 1
    fi

    _src_sha="$(recovery_sha "$_src")"
    _out_sha="$(recovery_sha "$_tmp")"
    if [ -z "$_out_sha" ] || [ "$_out_sha" = "$_src_sha" ]; then
      for _cf in $(recovery_target_files); do rm -f "$GUARD_DIR/.${_cf}.tmp.$$" 2>/dev/null || true; done
      recovery_remove_overlay
      cfg_set RECOVERY_DISABLED 1
      log_line "RECOVERY fail reason=empty_or_unchanged_output file=$_file"
      return 1
    fi

    if [ -z "$_staged_sig" ]; then
      _staged_sig="$_out_sha"
    else
      _staged_sig="${_staged_sig}:${_out_sha}"
    fi
  done

  for _file in $(recovery_target_files); do
    _tmp="$GUARD_DIR/.${_file}.tmp.$$"
    _target="$_target_dir/$_file"
    mv "$_tmp" "$_target" || {
      for _cf in $(recovery_target_files); do rm -f "$GUARD_DIR/.${_cf}.tmp.$$" 2>/dev/null || true; done
      recovery_remove_overlay
      return 1
    }
    chmod 0644 "$_target" 2>/dev/null || true
  done
  chmod 0755 "$MODDIR/system" "$MODDIR/system/vendor" "$_target_dir" 2>/dev/null || true

  cfg_set RECOVERY_DISABLED 0
  recovery_write_state "$_mode" "$_delta" "$_staged_sig"
  log_line "RECOVERY applied mode=$_mode outdoor_delta=$_delta materialization=sparse-overlay sha=$_staged_sig"
  return 0
}

# Called in post-fs-data: auto-revalidates after an OTA or overlay drift.
recovery_ota_check() {
  _mode="$(recovery_mode)"
  _delta="$(thermal_outdoor_delta)"
  _state="$GUARD_DIR/recovery-state.env"

  if [ "$_mode" = stock ] && [ "$_delta" = 0 ]; then
    recovery_remove_overlay
    cfg_set RECOVERY_DISABLED 0
    return 0
  fi

  _needs=0
  if [ ! -r "$_state" ]; then
    _needs=1
  else
    _s_bld="$(sed -n 's/^build_id=//p' "$_state" | tail -n 1)"
    _s_inc="$(sed -n 's/^incremental=//p' "$_state" | tail -n 1)"
    _s_fp="$(sed -n 's/^fingerprint=//p' "$_state" | tail -n 1)"
    _s_mode="$(sed -n 's/^mode=//p' "$_state" | tail -n 1)"
    _s_delta="$(sed -n 's/^outdoor_delta=//p' "$_state" | tail -n 1)"
    _s_sha="$(sed -n 's/^output_sha256=//p' "$_state" | tail -n 1)"

    [ "$_s_bld" = "$(device_build)" ] || _needs=1
    [ "$_s_inc" = "$(device_incremental)" ] || _needs=1
    [ "$_s_fp" = "$(device_fingerprint)" ] || _needs=1
    [ "$_s_mode" = "$_mode" ] || _needs=1
    [ "$_s_delta" = "$_delta" ] || _needs=1
    _cur_sig="$(recovery_overlay_sha_signature 2>/dev/null || true)"
    if [ -z "$_cur_sig" ] || [ "$_cur_sig" != "$_s_sha" ]; then
      _needs=1
    fi
  fi

  if [ "$_needs" = 1 ]; then
    log_line "RECOVERY ota_or_drift_detected action=rematerialize"
    recovery_remove_overlay
    recovery_apply || return 1
  fi
  return 0
}

recovery_status() {
  _mode="$(recovery_mode)"
  _delta="$(thermal_outdoor_delta)"
  _rdis="$(cfg_get RECOVERY_DISABLED)"; [ -n "$_rdis" ] || _rdis=0
  _ov="absent"
  recovery_has_active_overlay && _ov="present"
  msg "  Recovery mode:     $_mode (disabled=$_rdis)"
  msg "  HotHysteresis:     $([ "$(cfg_get RECOVERY_HYSTERESIS)" = 1 ] && printf ON || printf OFF)"
  msg "  MaxReleaseStep:    $([ "$(cfg_get RECOVERY_MAX_RELEASE_STEP)" = 1 ] && printf ON || printf OFF)"
  msg "  Thermal profile:   $(thermal_outdoor_label "$_delta")"
  msg "  Sparse overlay:    $_ov"
}
