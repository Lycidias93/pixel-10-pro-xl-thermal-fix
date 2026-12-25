#!/system/bin/sh
# Unified Memory / ZRAM / Emerald Hill / page-cluster / LMKD helper (Pixel 10 & 11).

RESETPROP_RS="${MINI11_RESETPROP_RS:-$MODDIR/tools/resetprop-rs}"
SYSTEM_RESETPROP="${MINI11_SYSTEM_RESETPROP:-resetprop}"
FSTAB_SRC="$MODDIR/tools/fstab.zram.100p"
FSTAB_DST="$MODDIR/system/vendor/etc/fstab.zram.100p"
ZRAM_SYS="${MINI11_ZRAM_SYS:-/sys/block/zram0}"
SWAPS_FILE="${MINI11_SWAPS_FILE:-/proc/swaps}"
MEMINFO_FILE="${MINI11_MEMINFO:-/proc/meminfo}"
PAGE_CLUSTER_PATH="${MINI11_PAGE_CLUSTER_PATH:-/proc/sys/vm/page-cluster}"
PAGE_CLUSTER_BASELINE_FILE="$GUARD_DIR/page-cluster.baseline"
EH_DEVFREQ_ROOTS="${ZRAM_EH_DEVFREQ_ROOTS:-/sys/class/devfreq/* /sys/devices/platform/*/devfreq/*}"
EH_BASELINE_FILE="$GUARD_DIR/eh-baseline.tsv"
BIGMAX="2147483647"

zram_prop_set() {
  _k="$1"
  _v="$2"
  if [ -x "$RESETPROP_RS" ]; then
    "$RESETPROP_RS" -n "$_k" "$_v" >/dev/null 2>&1 && return 0
  fi
  if command -v "$SYSTEM_RESETPROP" >/dev/null 2>&1; then
    "$SYSTEM_RESETPROP" -n "$_k" "$_v" >/dev/null 2>&1 && return 0
  fi
  return 1
}

zram_resolve_algo() {
  _comp="$ZRAM_SYS/comp_algorithm"
  if is_pixel10; then
    if [ -r "$_comp" ]; then
      if grep -qw "lz77eh" "$_comp" 2>/dev/null; then
        printf '%s\n' lz77eh
        return 0
      fi
    else
      printf '%s\n' lz77eh
      return 0
    fi
  fi
  if [ -r "$_comp" ]; then
    if grep -qw "lz4" "$_comp" 2>/dev/null; then
      printf '%s\n' lz4
      return 0
    fi
    _active="$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' "$_comp" 2>/dev/null || true)"
    if [ -n "$_active" ]; then
      printf '%s\n' "$_active"
      return 0
    fi
  fi
  printf '%s\n' lz4
}

zram_is_active() {
  [ -r "$SWAPS_FILE" ] || return 1
  grep -Eq '(^|[[:space:]])(/dev/block/zram|/dev/zram|zram)[0-9]+[[:space:]]' "$SWAPS_FILE" 2>/dev/null
}

# Live zram0 is sized at ~100% of RAM (awk avoids 32-bit shell overflow).
zram_full_live() {
  zram_is_active || return 1
  _disk="$(cat "$ZRAM_SYS/disksize" 2>/dev/null || printf 0)"
  _mem_kb="$(awk '/^MemTotal:/{print $2}' "$MEMINFO_FILE" 2>/dev/null)"
  [ -n "$_mem_kb" ] || return 1
  awk -v d="$_disk" -v m="$_mem_kb" 'BEGIN { exit !(d + 0 >= m * 1024 * 0.9) }'
}

# ZRAM fstab choice differs from the live zram0 size (fstab is read only at boot).
zram_reboot_pending() {
  if [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ]; then
    ! zram_full_live
  else
    zram_full_live
  fi
}

# Reconciles system/vendor/etc/fstab.zram.100p with ENABLE_ZRAM_100P (safe for install & post-fs-data).
zram_reconcile_fstab() {
  _en="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_en" ] || _en=0
  if [ "$_en" = 1 ]; then
    [ -s "$FSTAB_SRC" ] || { log_line "ZRAM fstab_source_missing"; return 1; }
    mkdir -p "${FSTAB_DST%/*}" 2>/dev/null || return 1
    if [ -s "$FSTAB_DST" ] && cmp -s "$FSTAB_SRC" "$FSTAB_DST"; then
      chmod 0755 "$MODDIR/system" "$MODDIR/system/vendor" "${FSTAB_DST%/*}" 2>/dev/null || true
      chmod 0644 "$FSTAB_DST" 2>/dev/null || true
      return 0
    fi
    cp -fp "$FSTAB_SRC" "${FSTAB_DST}.tmp.$$" || return 1
    mv "${FSTAB_DST}.tmp.$$" "$FSTAB_DST" || return 1
    chmod 0755 "$MODDIR/system" "$MODDIR/system/vendor" "${FSTAB_DST%/*}" 2>/dev/null || true
    chmod 0644 "$FSTAB_DST" 2>/dev/null || true
    log_line "ZRAM fstab_installed"
  else
    rm -f "$FSTAB_DST" 2>/dev/null || true
    log_line "ZRAM fstab_removed"
  fi
  return 0
}

zram_apply_props() {
  _restart_mmd="${1:-0}"
  _algo="$(zram_resolve_algo)"
  _swappiness="$(cfg_get ZRAM_SWAPPINESS)"
  case "$_swappiness" in ''|*[!0-9]*) _swappiness=100 ;; esac
  [ "$_swappiness" -le 200 ] 2>/dev/null || _swappiness=100

  zram_prop_set mm.zram.maintenance.first_delay_seconds "$BIGMAX" || true
  zram_prop_set mm.zram.maintenance.periodic_delay_seconds "$BIGMAX" || true
  zram_prop_set mmd.zram.writeback.max_idle_seconds "$BIGMAX" || true
  zram_prop_set mmd.zram.comp_algorithm "$_algo" || true
  zram_prop_set mmd.zram.enabled true || true
  zram_prop_set mmd.zram.size 100% || true
  zram_prop_set vendor.zram.size 100p || true
  zram_prop_set persist.device_config.vendor_system_native_boot.zram_size 100p || true
  zram_prop_set persist.vendor.boot.zram.size 100p || true

  sysctl -w "vm.swappiness=$_swappiness" >/dev/null 2>&1 || zram_prop_set vm.swappiness "$_swappiness" || true

  if [ "$_restart_mmd" = 1 ]; then
    stop mmd 2>/dev/null || setprop ctl.stop mmd 2>/dev/null || true
    start mmd 2>/dev/null || setprop ctl.start mmd 2>/dev/null || true
  fi
  log_line "ZRAM props_applied algo=$_algo swappiness=$_swappiness restart_mmd=$_restart_mmd"
}

# LMKD 1% (ro.lmk.swap_free_low_percentage=1 + live reload).
lmkd_reload_daemon() {
  setprop lmkd.reinit 1 2>/dev/null || true
  _i=0
  while [ "$_i" -lt 5 ]; do
    if [ "$(getprop lmkd.reinit 2>/dev/null || true)" != 1 ] &&
       [ "$(getprop init.svc.lmkd 2>/dev/null || true)" = running ]; then
      log_line "LMKD reloaded method=aosp_reinit"
      return 0
    fi
    sleep 1
    _i=$((_i + 1))
  done

  setprop ctl.restart lmkd 2>/dev/null || {
    stop lmkd 2>/dev/null || setprop ctl.stop lmkd 2>/dev/null || true
    start lmkd 2>/dev/null || setprop ctl.start lmkd 2>/dev/null || true
  }
  sleep 1
  log_line "LMKD reloaded method=ctl_restart"
  return 0
}

lmkd_apply() {
  _orig="$(cfg_get LMKD_ORIGINAL_VALUE)"
  if [ -z "$_orig" ]; then
    _cur="$(getprop ro.lmk.swap_free_low_percentage 2>/dev/null || true)"
    case "$_cur" in
      '') cfg_set LMKD_ORIGINAL_VALUE __absent__ ;;
      1)  cfg_set LMKD_ORIGINAL_VALUE __unknown__ ;;
      *)  cfg_set LMKD_ORIGINAL_VALUE "$_cur" ;;
    esac
  fi

  _ok=0
  if command -v "$SYSTEM_RESETPROP" >/dev/null 2>&1; then
    "$SYSTEM_RESETPROP" ro.lmk.swap_free_low_percentage 1 >/dev/null 2>&1 || true
    [ "$(getprop ro.lmk.swap_free_low_percentage 2>/dev/null || true)" = 1 ] && _ok=1
  fi
  if [ "$_ok" != 1 ] && [ -x "$RESETPROP_RS" ]; then
    "$RESETPROP_RS" -n ro.lmk.swap_free_low_percentage 1 >/dev/null 2>&1 || true
    [ "$(getprop ro.lmk.swap_free_low_percentage 2>/dev/null || true)" = 1 ] && _ok=1
  fi
  [ "$_ok" = 1 ] || { log_line "LMKD fail reason=property_write_failed"; return 1; }

  lmkd_reload_daemon
  return 0
}

lmkd_restore() {
  _orig="$(cfg_get LMKD_ORIGINAL_VALUE)"
  case "$_orig" in
    ''|__unknown__)
      log_line "LMKD restore=reboot_required"
      return 0
      ;;
    __absent__)
      if [ -x "$RESETPROP_RS" ]; then
        "$RESETPROP_RS" -d ro.lmk.swap_free_low_percentage >/dev/null 2>&1 || true
      elif command -v "$SYSTEM_RESETPROP" >/dev/null 2>&1; then
        "$SYSTEM_RESETPROP" --delete ro.lmk.swap_free_low_percentage >/dev/null 2>&1 || true
      fi
      ;;
    *)
      zram_prop_set ro.lmk.swap_free_low_percentage "$_orig" || true
      ;;
  esac
  lmkd_reload_daemon
  return 0
}

# vm.page-cluster=0 (lowers 4 KB single-page swap-in latency on CPU lz4).
page_cluster_apply() {
  zram_is_active || { log_line "PAGE_CLUSTER skip reason=zram_inactive"; return 1; }
  [ -w "$PAGE_CLUSTER_PATH" ] || { log_line "PAGE_CLUSTER skip reason=path_not_writable"; return 1; }

  _cur="$(tr -d '\r\n' < "$PAGE_CLUSTER_PATH" 2>/dev/null || true)"
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  if [ ! -r "$PAGE_CLUSTER_BASELINE_FILE" ] && [ -n "$_cur" ]; then
    printf '%s\n' "$_cur" > "$PAGE_CLUSTER_BASELINE_FILE"
  fi

  printf '%s' 0 > "$PAGE_CLUSTER_PATH" 2>/dev/null || return 1
  _after="$(tr -d '\r\n' < "$PAGE_CLUSTER_PATH" 2>/dev/null || true)"
  [ "$_after" = 0 ] || return 1
  log_line "PAGE_CLUSTER applied before=$_cur after=0"
  return 0
}

page_cluster_restore() {
  [ -r "$PAGE_CLUSTER_BASELINE_FILE" ] || return 0
  [ -w "$PAGE_CLUSTER_PATH" ] || return 0
  _base="$(tr -d '\r\n' < "$PAGE_CLUSTER_BASELINE_FILE" 2>/dev/null || true)"
  case "$_base" in ''|*[!0-9]*) return 0 ;; esac
  printf '%s' "$_base" > "$PAGE_CLUSTER_PATH" 2>/dev/null || return 1
  rm -f "$PAGE_CLUSTER_BASELINE_FILE" 2>/dev/null || true
  log_line "PAGE_CLUSTER restored baseline=$_base"
  return 0
}

# Optional Emerald Hill devfreq max-frequency min lock (Pixel 10 Tensor G5 lz77eh).
eh_is_node() {
  _dir="$1"
  [ -d "$_dir" ] && [ -r "$_dir/min_freq" ] && [ -w "$_dir/min_freq" ] && [ -r "$_dir/max_freq" ] || return 1
  _lbl="${_dir##*/} $(cat "$_dir/name" 2>/dev/null || true)"
  _low="$(printf '%s' "$_lbl" | tr 'A-Z' 'a-z')"
  case "$_low" in
    *emerald*|*lz77*|eh|eh.*|*.eh|*.eh.*|eh_freq|eh_freq\ *|eh-freq|eh-freq\ *|*eh-devfreq*) return 0 ;;
    *) return 1 ;;
  esac
}

eh_freq_available() {
  _file="$1/available_frequencies"
  _target="$2"
  [ -s "$_file" ] || return 0
  for _v in $(cat "$_file" 2>/dev/null || true); do
    [ "$_v" = "$_target" ] && return 0
  done
  return 1
}

emerald_hill_apply() {
  is_pixel10 || return 0
  mkdir -p "$GUARD_DIR" 2>/dev/null || true
  _seen="$GUARD_DIR/.eh-seen.tmp.$$"
  : > "$_seen"
  _applied=0

  for _cand in $EH_DEVFREQ_ROOTS; do
    eh_is_node "$_cand" || continue
    _canon="$(readlink -f "$_cand" 2>/dev/null || (CDPATH= cd -- "$_cand" 2>/dev/null && pwd -P) || printf '%s' "$_cand")"
    grep -Fxq "$_canon" "$_seen" 2>/dev/null && continue
    printf '%s\n' "$_canon" >> "$_seen"

    _cur_min="$(tr -d '\r\n ' < "$_canon/min_freq" 2>/dev/null || true)"
    _cur_max="$(tr -d '\r\n ' < "$_canon/max_freq" 2>/dev/null || true)"
    case "$_cur_min" in ''|*[!0-9]*) continue ;; esac
    case "$_cur_max" in ''|*[!0-9]*) continue ;; esac
    eh_freq_available "$_canon" "$_cur_max" || continue

    if [ ! -r "$EH_BASELINE_FILE" ] || ! grep -Fq "${_canon}	" "$EH_BASELINE_FILE" 2>/dev/null; then
      printf '%s\t%s\n' "$_canon" "$_cur_min" >> "$EH_BASELINE_FILE"
      chmod 0600 "$EH_BASELINE_FILE" 2>/dev/null || true
    fi

    printf '%s' "$_cur_max" > "$_canon/min_freq" 2>/dev/null || continue
    _after="$(tr -d '\r\n ' < "$_canon/min_freq" 2>/dev/null || true)"
    if [ "$_after" = "$_cur_max" ]; then
      _applied=$((_applied + 1))
      log_line "EH_LOCK applied path=$_canon orig_min=$_cur_min target=$_cur_max"
    fi
  done

  rm -f "$_seen" 2>/dev/null || true
  [ "$_applied" -gt 0 ] || { log_line "EH_LOCK skip reason=no_eh_devfreq_node"; return 1; }
  return 0
}

emerald_hill_restore() {
  [ -r "$EH_BASELINE_FILE" ] || return 0
  _tab="$(printf '\t')"
  _failed=0
  while IFS="$_tab" read -r _dir _orig _rest; do
    [ -n "$_dir" ] || continue
    case "$_orig" in ''|*[!0-9]*) continue ;; esac
    if [ -w "$_dir/min_freq" ]; then
      printf '%s' "$_orig" > "$_dir/min_freq" 2>/dev/null || _failed=1
      log_line "EH_LOCK restored path=$_dir min_freq=$_orig"
    fi
  done < "$EH_BASELINE_FILE"
  [ "$_failed" = 0 ] && rm -f "$EH_BASELINE_FILE" 2>/dev/null || true
  return "$_failed"
}

memory_boot_early() {
  [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ] || return 0
  zram_apply_props 0
}

memory_boot_verified() {
  [ "$(cfg_get ENABLE_ZRAM_100P)" = 1 ] || return 0
  zram_apply_props 0
  if is_pixel10; then
    if [ "$(cfg_get ZRAM_EMERALD_OC)" = 1 ]; then
      emerald_hill_apply || true
    else
      emerald_hill_restore || true
    fi
  fi
  if [ "$(cfg_get LMKD_SWAP_LOW_1PCT)" = 1 ]; then
    lmkd_apply || true
  fi
  if [ "$(cfg_get ZRAM_PAGE_CLUSTER_ZERO)" = 1 ]; then
    page_cluster_apply || true
  fi
}

memory_status() {
  _z="$(cfg_get ENABLE_ZRAM_100P)"; [ -n "$_z" ] || _z=0
  _pc="$(cfg_get ZRAM_PAGE_CLUSTER_ZERO)"; [ -n "$_pc" ] || _pc=0
  _lmk="$(cfg_get LMKD_SWAP_LOW_1PCT)"; [ -n "$_lmk" ] || _lmk=0

  _disk="n/a"
  [ -r "$ZRAM_SYS/disksize" ] && _disk="$(cat "$ZRAM_SYS/disksize" 2>/dev/null || printf n/a)"
  _algo="n/a"
  [ -r "$ZRAM_SYS/comp_algorithm" ] && _algo="$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' "$ZRAM_SYS/comp_algorithm" 2>/dev/null || printf n/a)"
  _pc_cur="n/a"
  [ -r "$PAGE_CLUSTER_PATH" ] && _pc_cur="$(tr -d '\r\n' < "$PAGE_CLUSTER_PATH" 2>/dev/null || printf n/a)"
  _lmk_cur="$(getprop ro.lmk.swap_free_low_percentage 2>/dev/null || printf unset)"
  [ -n "$_lmk_cur" ] || _lmk_cur="unset"

  msg "  ZRAM 100%:         $([ "$_z" = 1 ] && printf ON || printf OFF) (algo=$_algo, disksize=$_disk)"
  if is_pixel10; then
    _eh="$(cfg_get ZRAM_EMERALD_OC)"; [ -n "$_eh" ] || _eh=0
    msg "  Emerald Hill Lock: $([ "$_eh" = 1 ] && printf ON || printf OFF)"
  fi
  msg "  page-cluster=0:    $([ "$_pc" = 1 ] && printf ON || printf OFF) (live=$_pc_cur)"
  msg "  LMKD 1%:           $([ "$_lmk" = 1 ] && printf ON || printf OFF) (live=$_lmk_cur)"
}
