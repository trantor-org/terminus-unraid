#!/usr/bin/env bash
# Creates the configured database in a freshly initialised cluster, using a
# temporary socket-only server because supervisord has not started Postgres yet.
# Usage (as postgres, PGDATA and PGPASSWORD set): create-database.sh <user> <database>
set -euo pipefail

POSTGRES_USER="$1"
POSTGRES_DB="$2"

# initdb already made this one.
[ "${POSTGRES_DB}" = "postgres" ] && exit 0

pg_ctl -D "${PGDATA}" -o "-c listen_addresses=''" -w start
createdb -U "${POSTGRES_USER}" "${POSTGRES_DB}"
pg_ctl -D "${PGDATA}" -w stop
