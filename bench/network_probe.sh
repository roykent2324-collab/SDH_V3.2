#!/usr/bin/env bash
# SDH V3.2 M0 - network probe (4G / WiFi). Read-only: ping + optional small curl download only.
# Usage: bash bench/network_probe.sh [--iface wwan0] [--host 223.5.5.5] [--url https://...] [--seconds 10]
set -u

IFACE=""
HOST="223.5.5.5"
URL=""
DUR=10
while [ $# -gt 0 ]; do
  case "$1" in
    --iface) IFACE="$2"; shift 2;;
    --host) HOST="$2"; shift 2;;
    --url) URL="$2"; shift 2;;
    --seconds) DUR="$2"; shift 2;;
    -h|--help) sed -n '2,4p' "$0"; exit 0;;
    *) echo "unknown arg: $1"; exit 2;;
  esac
done

OUT="bench/results/network-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$OUT"
LOG="$OUT/network.log"

{
  echo "## date"; date -u
  echo "## interfaces"; ip -br a 2>/dev/null || true
  echo "## routes"; ip route 2>/dev/null || true
  echo "## usb net devices"
  lsusb 2>/dev/null | grep -Ei "quectel|ecm|rndis|cdc|ethernet|modem" || true
} 2>&1 | tee "$LOG"

if [ -n "$IFACE" ]; then
  echo "## ping via $IFACE ($DUR x 1s)" | tee -a "$LOG"
  ping -I "$IFACE" -c "$DUR" -i 1 "$HOST" 2>&1 | tail -5 | tee -a "$LOG"
fi

echo "## default-route ping (4 x 1s)" | tee -a "$LOG"
ping -c 4 -i 1 "$HOST" 2>&1 | tail -5 | tee -a "$LOG"

DEV=$(ip route get "$HOST" 2>/dev/null | sed -n 's/.* dev \([^ ]*\).*/\1/p' | head -1)
echo "route dev: ${DEV:-?}" | tee -a "$LOG"

if [ -n "$URL" ]; then
  echo "## curl $URL" | tee -a "$LOG"
  curl -sS -o /dev/null -m 30 \
    -w 'http_code=%{http_code} time_total=%{time_total} size_download=%{size_download} speed_download=%{speed_download}\n' \
    "$URL" 2>&1 | tee -a "$LOG"
fi

echo "saved $LOG"
