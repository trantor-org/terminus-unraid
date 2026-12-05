#!/usr/bin/env bash
# Runs scripts/create-database.sh with stubbed pg_ctl and createdb and checks
# the configured database is created while a temporary server is up.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0

cat > "$TMP/pg_ctl" <<'STUB'
#!/usr/bin/env bash
echo "pg_ctl ${*: -1}" >> "$CALLS"
STUB
cat > "$TMP/createdb" <<'STUB'
#!/usr/bin/env bash
echo "createdb $*" >> "$CALLS"
exit "${CREATEDB_EXIT:-0}"
STUB
chmod +x "$TMP/pg_ctl" "$TMP/createdb"

run() {
  : > "$TMP/calls"
  CALLS="$TMP/calls" PATH="$TMP:$PATH" PGDATA="$TMP/data" \
    bash "$ROOT/scripts/create-database.sh" "$@"
}

check() {
  local name="$1" want="$2" got
  got=$(cat "$TMP/calls")
  if [ "$got" != "$want" ]; then
    echo "FAIL: $name: expected '$want', got '$got'"
    fail=1
  else
    echo "ok: $name"
  fi
}

run terminus terminus
check "database named like its user is created" \
  $'pg_ctl start\ncreatedb -U terminus terminus\npg_ctl stop'

run postgres postgres
check "the built-in postgres database is not recreated" ""

if CREATEDB_EXIT=1 run terminus terminus; then
  echo "FAIL: a failed createdb must fail the script"
  fail=1
else
  echo "ok: a failed createdb fails the script"
fi

exit "$fail"
