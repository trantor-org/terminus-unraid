#!/usr/bin/env bash
# Teaches Terminus's screen interrupter to treat a queued command of none,
# empty or unset (a button or EXT0 wake) as a normal playlist forward instead
# of the "Invalid device command" error screen. A no-op once upstream has the
# branch; fails the build if the anchor line moved, so the fix is never lost
# silently. scripts/check-interrupter.rb then proves the patched file behaves.
set -euo pipefail

file="${1:?usage: patch-interrupter.sh <interrupter.rb>}"

if grep -q 'when "none"' "$file"; then
  echo "interrupter already handles command none; leaving $file unchanged"
  exit 0
fi

sed -i '/when "screen_wipe" then wipe.call device/a\            when "none", nil, "" then reposition device, direction: :forward' "$file"
grep -q 'when "none"' "$file" || { echo "anchor not found in $file" >&2; exit 1; }
