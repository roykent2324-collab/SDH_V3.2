#!/usr/bin/env bash
# SDH V3.2 M0 - UVC camera probe. Read-only on devices; logs under bench/results/camera-<UTC>.
# Usage: bash bench/camera_probe.sh [--seconds N] [--fps F] [--size WxH] /dev/video0 [/dev/video2 ...]
set -u

DUR=10
FPS=5
SIZE=640x480
DEVS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --seconds) DUR="$2"; shift 2;;
    --fps) FPS="$2"; shift 2;;
    --size) SIZE="$2"; shift 2;;
    -h|--help) sed -n '2,4p' "$0"; exit 0;;
    *) DEVS+=("$1"); shift;;
  esac
done
[ "${#DEVS[@]}" -gt 0 ] || { echo "usage: $0 [--seconds N] [--fps F] [--size 640x480] /dev/video0 ..."; exit 2; }

OUT="bench/results/camera-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$OUT"
echo "output dir: $OUT"

command -v v4l2-ctl >/dev/null 2>&1 || echo "NOTE: v4l2-ctl not found (apt install v4l-utils)"
command -v ffmpeg >/dev/null 2>&1 || { echo "ERROR: ffmpeg not found"; exit 1; }

for dev in "${DEVS[@]}"; do
  safe=$(echo "$dev" | tr '/' '_')
  echo "===== $dev ====="
  {
    echo "## device: $dev"
    ls -l "$dev" 2>&1 || true
    echo "## by-path matches:"
    ls -l /dev/v4l/by-path/ 2>/dev/null | grep "$(basename "$dev")" || true
    if command -v v4l2-ctl >/dev/null 2>&1; then
      echo "## formats:"
      v4l2-ctl -d "$dev" --list-formats-ext 2>&1 | head -60
    fi
    echo "## capture ${SIZE}@${FPS} for ${DUR}s (frames to null):"
    ffmpeg -hide_banner -loglevel error -nostdin -f v4l2 -input_format mjpeg \
      -video_size "$SIZE" -framerate "$FPS" -i "$dev" -t "$DUR" \
      -progress pipe:1 -f null - 2>&1 | grep -E "^(frame|fps|out_time_us|progress)=" | tail -12
  } 2>&1 | tee "$OUT/${safe}.log"
done

echo "done. see $OUT"
