#!/usr/bin/env bash
# Runs scripts/patch-interrupter.sh on upstream's interrupter.rb (fixture from
# ghcr.io/usetrmnl/terminus:latest) and checks it adds exactly one line, is
# idempotent, fails on a moved anchor, and that the patched file passes
# scripts/check-interrupter.rb under the upstream image's Ruby.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0
want='+            when "none", nil, "" then reposition device, direction: :forward'

check() { # description, condition exit status
  if [ "$2" = 0 ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi
}

# 1. Exactly one line added, right after screen_wipe, nothing else changed.
cp "$ROOT/tests/fixtures/interrupter.rb" "$TMP/i.rb"
"$ROOT/scripts/patch-interrupter.sh" "$TMP/i.rb" >/dev/null
added="$(diff "$ROOT/tests/fixtures/interrupter.rb" "$TMP/i.rb" | sed 's/^> /+/' | grep -v '^[0-9]')"
after="$(grep -B1 'when "none"' "$TMP/i.rb" | head -1)"
check "one line added after screen_wipe" "$([ "$added" = "$want" ] && [[ "$after" == *'"screen_wipe"'* ]] && echo 0 || echo 1)"

# 2. Second run is a no-op.
cp "$TMP/i.rb" "$TMP/again.rb"
"$ROOT/scripts/patch-interrupter.sh" "$TMP/again.rb" >/dev/null
check "idempotent" "$(cmp -s "$TMP/i.rb" "$TMP/again.rb"; echo $?)"

# 3. Anchor gone and branch absent: the build must fail.
echo 'case x when "other" then 1 end' > "$TMP/moved.rb"
if "$ROOT/scripts/patch-interrupter.sh" "$TMP/moved.rb" >/dev/null 2>&1; then status=1; else status=0; fi
check "missing anchor fails" "$status"

# 4. Button/EXT0 wake with command none, nil or "" forwards the playlist.
# mktemp is 0700 and the image's uid 1000 need not be ours (CI runner is not).
docker run --rm --user "$(id -u):$(id -g)" -v "$ROOT/scripts:/s:ro" -v "$TMP:/p:ro" --entrypoint ruby \
  ghcr.io/usetrmnl/terminus:latest /s/check-interrupter.rb /p/i.rb
check "patched interrupter forwards on none (ruby)" "$?"

exit "$fail"
