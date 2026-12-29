#!/usr/bin/env bash
set -eu
P=$(python -c "import pgserver,pathlib;print(pathlib.Path(pgserver.__file__).parent / 'pginstall/bin')")
export PGDATA=$(mktemp -d)
export PGPASSWORD=$(python -c "import secrets;print(secrets.token_urlsafe(36))")
"$P/initdb" -D "$PGDATA" --auth-local=trust --auth-host=scram-sha-256 --pwfile=<(printf "%s\n" "$PGPASSWORD") -U postgres >/dev/null
"$P/pg_ctl" -D "$PGDATA" -l "$PGDATA/log" -o "-k '' -h 127.0.0.1 -p 55931" start
trap '"$P/pg_ctl" -D "$PGDATA" stop' EXIT
python qa/pc-easy-01/testpg.py
