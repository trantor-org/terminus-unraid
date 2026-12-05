#!/usr/bin/env bash
# Runs scripts/patch-log-create.sh on upstream's log create.rb (fixture from
# ghcr.io/usetrmnl/terminus:latest) and checks it changes exactly the lookup
# line, is idempotent, fails on a moved anchor, and that the patched file passes
# scripts/check-log-create.rb under the upstream image's Ruby.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0

check() { # description, condition exit status
  if [ "$2" = 0 ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi
}

# 1. Only the lookup line changes.
cp "$ROOT/tests/fixtures/log_create.rb" "$TMP/c.rb"
"$ROOT/scripts/patch-log-create.sh" "$TMP/c.rb" >/dev/null
changed="$(diff "$ROOT/tests/fixtures/log_create.rb" "$TMP/c.rb" | grep -c '^>')"
check "one line changed" "$([ "$changed" = 1 ] && grep -q 'find_by api_key: .*it unless' "$TMP/c.rb" && echo 0 || echo 1)"

# 2. Second run is a no-op.
cp "$TMP/c.rb" "$TMP/again.rb"
"$ROOT/scripts/patch-log-create.sh" "$TMP/again.rb" >/dev/null
check "idempotent" "$(cmp -s "$TMP/c.rb" "$TMP/again.rb"; echo $?)"

# 3. Anchor gone: the build must fail.
echo 'device = device_repository.find_by mac_address: id' > "$TMP/moved.rb"
if "$ROOT/scripts/patch-log-create.sh" "$TMP/moved.rb" >/dev/null 2>&1; then status=1; else status=0; fi
check "missing anchor fails" "$status"

# 4. A blank token finds the keyless device; other lookups are unchanged.
docker run --rm --user "$(id -u)" -v "$ROOT/scripts:/s:ro" -v "$TMP:/p:ro" --entrypoint ruby \
  ghcr.io/usetrmnl/terminus:latest /s/check-log-create.rb /p/c.rb
check "patched log create accepts a blank token (ruby)" "$?"

exit "$fail"
