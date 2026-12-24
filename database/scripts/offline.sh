#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${L:?Set L to your isolated MySQL laboratory directory}"
for mode in "$@"; do
  d=$(mktemp -d "$L/run/gh.XXXXXX")
  echo "$mode $d"
  {
    echo "CREATE DATABASE ghorba_test_a;"
    echo "USE ghorba_test_a;"
    bash emit.sh "$mode"
    echo 'CREATE TABLE verified_slice (id INT);'
  } > "$d/input.sql"
  rc=0
  "$L/local/usr/sbin/mysqld" --no-defaults --basedir="$L/local/usr" --datadir="$d/data" --initialize-insecure --skip-networking --mysqlx=0 --secure-file-priv=NULL --init-file="$d/input.sql" --log-error="$d/log.err" || rc=$?
  case "$mode" in
    lock-*) test "$rc" != 0 && grep '1242 ' "$d/log.err" && test ! -e "$d/data/ghorba_test_a/schema_migrations.ibd" || exit 1 ;;
    checksum) test "$rc" != 0 && grep '1644  Dirty migration' "$d/log.err" || exit 1 ;;
    *) if ((rc)); then tail -6 "$d/log.err"; exit 1; fi
       test -f "$d/data/ghorba_test_a/verified_slice.ibd" ;;
  esac
  echo PASS
done
