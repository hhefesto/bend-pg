#!/usr/bin/env bash
# Pg on a throwaway PostgreSQL (its own data directory in a temp dir, a
# Unix socket only, log_statement = 'all'; never a real database): runs
# probe/Statements.bend, compiled as $1, and checks that what it printed is
# probe/statements.out and that the statements pg.raw sent are, in the
# server's log, the texts given, byte for byte (probe/statements.expected).
# initdb, pg_ctl, psql in PATH. From the repo root.
set -euo pipefail
bin=$1
t=$(mktemp -d)
trap 'pg_ctl -D "$t/pg" -m immediate stop > /dev/null 2>&1 || true; rm -rf "$t"' EXIT
initdb -D "$t/pg" --no-locale -E UTF8 -U postgres > /dev/null 2>&1
mkdir "$t/sock"
printf "listen_addresses = ''\nunix_socket_directories = '%s'\nlog_statement = 'all'\nlog_line_prefix = '@@ '\n" "$t/sock" >> "$t/pg/postgresql.conf"
pg_ctl -D "$t/pg" -l "$t/pg.log" -w start > /dev/null
psql -X -q -h "$t/sock" -U postgres -d postgres -c "CREATE DATABASE stm"
DATABASE_URL="host=$t/sock user=postgres dbname=stm" "$bin" > "$t/printed"
pg_ctl -D "$t/pg" -m fast -w stop > /dev/null
# the statements' texts: a record from each "@@ LOG:  statement: " line to
# the next "@@ " line (the log puts a tab after each newline of a message:
# taken off); those from BEGIN to COMMIT are pg.raw's
awk '/^@@ / { on = 0 } /^@@ LOG:  statement: / { on = 1; sub(/^@@ LOG:  statement: /, ""); print "--"; print; next } on { sub(/^\t/, ""); print }' "$t/pg.log" \
  | awk '/^--$/ { getline s; if (s == "BEGIN") take = 1; if (take) { print "--"; print s }; if (s == "COMMIT") take = 0; next } take { print }' > "$t/sent"
ok=0
diff probe/statements.out "$t/printed" && echo "printed: as expected" || ok=1
diff probe/statements.expected "$t/sent" && echo "statements: the same bytes" || ok=1
exit $ok
