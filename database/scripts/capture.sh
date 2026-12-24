#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${L:?Set absolute isolated MySQL laboratory directory}"
case "${1:-}" in apply|check|benchmark) ;; *) exit 2;; esac
d=$(mktemp -d "$L/run/accept.XXXXXX")
echo "$d"
mkdir -m 700 "$d/export"
[[ $d =~ ^/[a-zA-Z0-9_./-]+$ ]] || exit 2
{
  echo 'CREATE DATABASE ghorba_test_a;'
  echo 'USE ghorba_test_a;'
  if [[ $1 == benchmark ]]; then bash emit.sh check; else bash emit.sh "$1"; fi
  sed "s|__OUTPUT__|$d/export|g" tests/catalog.sql
  if [[ $1 == benchmark ]]; then
    cat tests/benchmark.sql
    echo "SELECT domain_name,sample,elapsed_us,result_count FROM bench_times ORDER BY domain_name,sample INTO OUTFILE '$d/export/timings.tsv';"
  fi
  echo 'CREATE TABLE verified_slice(id INT);'
} > "$d/input.sql"
"$L/local/usr/sbin/mysqld" --no-defaults --basedir="$L/local/usr" --datadir="$d/data" --initialize-insecure --skip-networking --mysqlx=0 --secure-file-priv="$d/export" --init-file="$d/input.sql" --log-error="$d/log.err" || { tail -6 "$d/log.err"; exit 1; }
test -f "$d/data/ghorba_test_a/verified_slice.ibd"
cd "$d/export"
sha256sum *.jsonl > SHA256SUMS
sha256sum SHA256SUMS
wc -l *.jsonl
echo PASS
