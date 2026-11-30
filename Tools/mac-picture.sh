#!/bin/bash
# Photographs one page of a look-only copy of the Mac app, behind the owner's work.
#   Tools/mac-picture.sh <built .app> <out.png> <launch words…>
# The copy must be built under its own bundle id (…​.lookcheck) without the sandbox, see Docs/SPEC.md.
# Needs Tools/winid (swiftc -O -o Tools/winid Tools/winid.swift).
set -e
APP="$1"; OUT="$2"; shift 2
BIN="$APP/Contents/MacOS/AMSDictationCompanion"
HERE="$(cd "$(dirname "$0")" && pwd)"
pkill -f "$BIN" 2>/dev/null || true
sleep 0.5
open -n -g "$APP" --args -ApplePersistenceIgnoreState YES -sample "$@"
# The window needs a moment; a picture taken too early is an empty 500 × 500 square. Try up to five times.
for try in 1 2 3 4 5; do
  sleep 3
  PID=$(pgrep -n -f "$BIN")
  WID=$("$HERE/winid" "$PID")
  if [ -n "$WID" ]; then
    screencapture -x -o -l"$WID" "$OUT"
    WIDE=$(sips -g pixelWidth "$OUT" | awk '/pixelWidth/{print $2}')
    if [ "$WIDE" -gt 1200 ]; then break; fi
  fi
done
pkill -f "$BIN" 2>/dev/null || true
echo "$(basename "$OUT") $WIDE"
