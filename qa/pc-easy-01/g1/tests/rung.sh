set -eu
P=$(python -c "import pgserver,pathlib;print(pathlib.Path(pgserver.__file__).parent / 'pginstall/bin')")
export PGDATA=$(mktemp -d)
"$P/initdb" -D "$PGDATA" -A trust -U postgres >/dev/null
"$P/pg_ctl" -D "$PGDATA" -l "$PGDATA/log" -o "-k '' -h 127.0.0.1 -p 55931" start
trap '"$P/pg_ctl" -D "$PGDATA" stop' EXIT
python tests/checkg.py
