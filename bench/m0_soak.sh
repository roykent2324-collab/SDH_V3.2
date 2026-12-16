#!/usr/bin/env bash
# SDH V3.2 M0 soak: 2 UVC cameras (segment MP4 to TF) + 4G ping loop + optional ESP32 serial log + system stats.
# Run ON the RK3588 board (LubanCat 5). Writes ONLY under --out (put it on the TEST TF card).
#
# Usage:
#   bash bench/m0_soak.sh --cam <front-by-path> --cam <rear-by-path> --out /mnt/tfcard/sdh_m0/soak-1 \
#        [--seconds 7200] [--fps 5] [--size 640x480] [--enc h264_rkmpp] [--iface wwan0] [--serial /dev/ttyACM0] [--host 223.5.5.5]
set -u

SECONDS_TOTAL=7200
FPS=5
SIZE=640x480
ENC="h264_rkmpp"
IFACE=""
SERIAL=""
OUT=""
HOST="223.5.5.5"
CAMS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --cam) CAMS+=("$2"); shift 2;;
    --out) OUT="$2"; shift 2;;
    --seconds) SECONDS_TOTAL="$2"; shift 2;;
    --fps) FPS="$2"; shift 2;;
    --size) SIZE="$2"; shift 2;;
    --enc) ENC="$2"; shift 2;;
    --iface) IFACE="$2"; shift 2;;
    --serial) SERIAL="$2"; shift 2;;
    --host) HOST="$2"; shift 2;;
    -h|--help) sed -n '2,9p' "$0"; exit 0;;
    *) echo "unknown arg: $1"; exit 2;;
  esac
done

[ "${#CAMS[@]}" -ge 1 ] || { echo "need at least one --cam"; exit 2; }
[ -n "$OUT" ] || OUT="bench/results/m0_soak-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$OUT/stats" "$OUT/net" "$OUT/serial"
LOGF="$OUT/soak.log"
say() { echo "[$(date -u +%H:%M:%S)] $*" | tee -a "$LOGF"; }

PIDS=()
cleanup() {
  say "stopping..."
  for p in "${PIDS[@]:-}"; do kill "$p" 2>/dev/null || true; done
  wait 2>/dev/null || true
  say "stopped. output=$OUT"
}
trap cleanup EXIT INT TERM

say "start seconds=$SECONDS_TOTAL fps=$FPS size=$SIZE enc=$ENC out=$OUT"
say "cams=${CAMS[*]}"

# 1) system stats every 5 s
( while true; do
    t=$(date -u +%FT%TZ)
    mem=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null)
    load=$(cut -d' ' -f1-3 /proc/loadavg 2>/dev/null)
    temps=$(for z in /sys/class/thermal/thermal_zone*/temp; do printf '%s,' "$(cat "$z" 2>/dev/null)"; done)
    echo "$t memavail_kb=${mem:-?} load=${load:-?} temps_c=${temps:-?}" >> "$OUT/stats/stats.log"
    sleep 5
  done ) &
PIDS+=($!)

# 2) cameras -> 30 s MP4 segments
i=0
for cam in "${CAMS[@]}"; do
  i=$((i+1))
  mkdir -p "$OUT/cam$i"
  say "cam$i=$cam"
  ( ffmpeg -hide_banner -loglevel warning -nostdin \
      -f v4l2 -input_format mjpeg -video_size "$SIZE" -framerate "$FPS" -i "$cam" \
      -c:v "$ENC" -b:v 800k -g "$((FPS * 2))" \
      -f segment -segment_time 30 -reset_timestamps 1 -strftime 1 \
      "$OUT/cam$i/seg_%Y%m%d_%H%M%S.mp4" >> "$OUT/cam$i/ffmpeg.log" 2>&1 ) &
  PIDS+=($!)
done

# 3) network ping loop every 5 s
( while true; do
    ts=$(date -u +%FT%TZ)
    if [ -n "$IFACE" ]; then
      r=$(ping -I "$IFACE" -c 1 -W 2 "$HOST" 2>&1 | tail -1)
    else
      r=$(ping -c 1 -W 2 "$HOST" 2>&1 | tail -1)
    fi
    echo "$ts ${r:-no-output}" >> "$OUT/net/ping.log"
    sleep 5
  done ) &
PIDS+=($!)

# 4) optional ESP32 serial capture
if [ -n "$SERIAL" ]; then
  say "serial=$SERIAL"
  ( stty -F "$SERIAL" 115200 raw -echo 2>/dev/null; cat "$SERIAL" >> "$OUT/serial/serial.log" 2>&1 ) &
  PIDS+=($!)
fi

# main timer
END=$(( $(date +%s) + SECONDS_TOTAL ))
while [ "$(date +%s)" -lt "$END" ]; do
  left=$(( END - $(date +%s) ))
  if [ $(( left % 600 )) -lt 5 ]; then
    say "remaining ${left}s; ${OUT} df: $(df -Pm "$OUT" 2>/dev/null | awk 'NR==2 {print $4 "MB free"}')"
  fi
  sleep 5
done
say "duration reached"
