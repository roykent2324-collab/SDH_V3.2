#!/usr/bin/env bash
# SDH V3.2 M0 - read-only board probe. Run ON the RK3588 board (LubanCat 5).
# Usage: bash bench/board_probe.sh [OUT_DIR]
# Read-only: collects system info into OUT_DIR/board_probe.log (default bench/results/board-<UTC>).
set -u

OUT="${1:-bench/results/board-$(date -u +%Y%m%dT%H%M%SZ)}"
mkdir -p "$OUT"
LOG="$OUT/board_probe.log"
: > "$LOG"

run_show() {
  local title="$1" cmd="$2"
  {
    echo
    echo "===== ${title} ====="
    echo "\$ ${cmd}"
    bash -c "$cmd" 2>&1 || echo "[exit $?]"
  } >> "$LOG"
}

echo "SDH V3.2 board probe (read-only) — $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOG"

run_show "hostname / date / uptime" 'hostname; date -u; uptime'
run_show "device-tree model" 'for f in /proc/device-tree/model /sys/firmware/devicetree/base/model; do [ -r "$f" ] && { tr -d "\0" < "$f"; echo; }; done'
run_show "os-release" 'cat /etc/os-release 2>/dev/null'
run_show "uname" 'uname -a'
run_show "cpu" 'nproc; lscpu 2>/dev/null | head -30'
run_show "memory" 'free -h; grep -E "^(MemTotal|MemAvailable|SwapTotal)" /proc/meminfo 2>/dev/null'
run_show "disk" 'df -h; echo; lsblk -o NAME,SIZE,TYPE,TRAN,MODEL,LABEL,MOUNTPOINT 2>/dev/null || lsblk 2>/dev/null'
run_show "root mount" 'findmnt -no SOURCE,FSTYPE,OPTIONS / 2>/dev/null'
run_show "usb" 'lsusb 2>/dev/null; echo; lsusb -t 2>/dev/null'
run_show "video devices" 'ls -l /dev/video* 2>/dev/null; echo; ls -l /dev/v4l/by-path/ 2>/dev/null; echo; ls -l /dev/v4l/by-id/ 2>/dev/null'
run_show "thermal" 'for z in /sys/class/thermal/thermal_zone*; do [ -d "$z" ] && printf "%s %s %s\n" "$(basename "$z")" "$(cat "$z/type" 2>/dev/null)" "$(cat "$z/temp" 2>/dev/null)"; done'
run_show "cpufreq" 'for p in /sys/devices/system/cpu/cpufreq/policy*; do [ -d "$p" ] && echo "$(basename "$p"): governor=$(cat "$p/scaling_governor" 2>/dev/null) cur=$(cat "$p/scaling_cur_freq" 2>/dev/null) avail=$(head -c 160 "$p/scaling_available_frequencies" 2>/dev/null)"; done'
run_show "network" 'ip -br a 2>/dev/null; echo; ip route 2>/dev/null; echo; grep -v "^#" /etc/resolv.conf 2>/dev/null | head'
run_show "npu / dri" 'ls -l /dev/rknpu* /dev/dri 2>/dev/null; cat /sys/kernel/debug/rknpu/version 2>/dev/null || echo "(rknpu version unavailable without root or absent)"'
run_show "media stack" 'ffmpeg -hide_banner -version 2>/dev/null | head -2; ffmpeg -hide_banner -encoders 2>/dev/null | grep -Ei "h264|hevc|rkmpp|mpp" | head; ffmpeg -hide_banner -hwaccels 2>/dev/null; command -v gst-inspect-1.0 v4l2-ctl 2>/dev/null'
run_show "tools" 'python3 --version 2>&1; dpkg -l 2>/dev/null | grep -Ei "rknpu|rknn|ffmpeg|gstreamer|v4l" | head -20'
run_show "dmesg tail" 'dmesg 2>/dev/null | tail -60 || echo "(dmesg needs root)"'
run_show "journal boot tail" 'journalctl -b --no-pager 2>/dev/null | tail -60 || echo "(journalctl needs permission)"'

echo "Saved: $LOG (copy to evidence/v0.1-m0/board/ when used as M0 evidence)"
