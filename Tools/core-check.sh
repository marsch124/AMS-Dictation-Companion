#!/bin/bash
# 0.20 core-path check: the real Recorder must keep > 1.5 s of a 2-second recording. Needs a microphone and
# microphone permission for the program that runs it. Run from the repository: Tools/core-check.sh
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/dictation-core-check"
if ! swiftc -O -o "$OUT" Tools/core-check/main.swift App/Sources/Recorder.swift \
     Core/Sources/DictationCore/MicPick.swift > "$OUT.log" 2>&1; then
  cat "$OUT.log"; echo "CORE CHECK FAILED: could not build the check"; exit 1
fi
"$OUT"
