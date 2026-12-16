#!/usr/bin/env bash
# SDH V3.2 - TF card test. Writes a temporary test file ON THE TEST CARD ONLY, then deletes it.
# Usage: bash bench/tfcard_bench.sh <mount-point-on-TF-card> [SIZE_MB]
# Safety: refuses the root filesystem; refuses devices that are not mmcblk unless FORCE=1.
set -euo pipefail

MOUNT="${1:-}"
SIZE_MB="${2:-1024}"
[ -n "$MOUNT" ] || { echo "usage: $0 <mount-point-on-TF-card> [size_mb]"; exit 2; }
MOUNT=$(readlink -f "$MOUNT")
[ -d "$MOUNT" ] || { echo "not a directory: $MOUNT"; exit 2; }

SRC=$(findmnt -no SOURCE --target "$MOUNT" 2>/dev/null || true)
ROOT_SRC=$(findmnt -no SOURCE / 2>/dev/null || true)
echo "target=$MOUNT source=${SRC:-?} root_source=${ROOT_SRC:-?}"
if [ -z "$SRC" ] || [ "$SRC" = "$ROOT_SRC" ]; then
  echo "REFUSE: target is the root filesystem or not a separate mount."
  exit 3
fi

BASE=$(basename "$SRC")
# /dev/mmcblk1p1 -> parent block name mmcblk1 ; /dev/mmcblk0 -> mmcblk0
case "$BASE" in
  mmcblk*)
    ;;
  *)
    if [ "${FORCE:-0}" != "1" ]; then
      echo "REFUSE: $SRC does not look like a TF card (mmcblk*). Set FORCE=1 to override."
      exit 4
    fi
    ;;
esac

if [ -w "/sys/class/block/$BASE" ] && [ -r "/sys/class/block/$BASE/removable" ]; then
  echo "removable=$(cat "/sys/class/block/$BASE/removable" 2>/dev/null || echo '?')"
fi

df -h "$MOUNT"
F="$MOUNT/sdh_tf_test_$$.bin"
trap 'rm -f "$F"' EXIT
echo "--- write ${SIZE_MB} MiB -> $F"
dd if=/dev/zero of="$F" bs=1M count="$SIZE_MB" conv=fsync 2>&1 | tail -3
echo "--- read back ${SIZE_MB} MiB (may be page-cache; see note in bench/README.md)"
dd if="$F" of=/dev/null bs=1M 2>&1 | tail -3
echo "--- df after write:"
df -h "$MOUNT"
echo "OK: completed ${SIZE_MB} MiB write/read test on $MOUNT (test file removed on exit)."
