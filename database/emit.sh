#!/usr/bin/env bash
# Emit SQL only. Use one fail-fast connection for the entire stream.
set -euo pipefail
cd "$(dirname "$0")"
emit() {
  for file in "$@"; do
    hash=$(sha256sum "$file")
    echo "SET @migration_sha=UNHEX('${hash%% *}');"
    grep -qxF "SET @locked = GET_LOCK(CONCAT('gh:',LEFT(SHA2(DATABASE(),256),56)),10);" "$file"
    awk '{print} /^SET @locked = GET_LOCK/ {
      print "SET @gh_lock_guard = IF(@locked <=> 1, 1, (SELECT 1 UNION ALL SELECT 2));"
    }' "$file"
  done
}
first() { echo 'SET @first=(SELECT GROUP_CONCAT(applied_at ORDER BY version_no) FROM schema_migrations);'; }
foundation() {
  emit migrations/V00[1-4].sql
  first
  emit migrations/V00[1-4].sql
  cat tests/tests.sql
}
case "${1:-apply}" in
  foundation) foundation ;;
  lock-zero|lock-null)
    value=0
    if [[ $1 == lock-null ]]; then value=NULL; fi
    emit migrations/V001.sql | sed "s/^SET @locked = GET_LOCK.*/SET @locked = $value;/"
    ;;
  checksum)
    emit migrations/V00[1-4].sql
    emit migrations/V002.sql | sed "s/^SET @migration_sha=UNHEX.*/SET @migration_sha=REPEAT('x',32);/"
    ;;
  apply) emit migrations/V00[1-9].sql migrations/V01[0-9].sql migrations/V020.sql ;;
  check|phase2|phase3|phase4|phase5|phase6)
    foundation
    emit migrations/V00[5-7].sql
    first
    emit migrations/V00[1-7].sql
    cat tests/tests-phase2.sql
    if [[ $1 != phase2 ]]; then
      emit migrations/V008.sql
      first
      emit migrations/V00[1-8].sql
      cat tests/tests-phase3.sql
    fi
    if [[ $1 == check || $1 == phase4 || $1 == phase5 || $1 == phase6 ]]; then
      emit migrations/V009.sql migrations/V010.sql
      first
      emit migrations/V00[1-9].sql migrations/V010.sql
      cat tests/tests-phase4.sql
    fi
    if [[ $1 == check || $1 == phase5 || $1 == phase6 ]]; then
      emit migrations/V011.sql
      cat tests/tests-guards.sql
      emit migrations/V012.sql
      first
      emit migrations/V00[1-9].sql migrations/V01[0-2].sql
      cat tests/tests-phase5.sql
    fi
    if [[ $1 == check || $1 == phase6 ]]; then
      emit migrations/V013.sql migrations/V014.sql
      first
      emit migrations/V00[1-9].sql migrations/V01[0-4].sql
      cat tests/tests-phase6.sql
    fi
    if [[ $1 == check ]]; then
      emit migrations/V01[5-7].sql
      first
      emit migrations/V00[1-9].sql migrations/V01[0-7].sql
      cat tests/tests-phase7.sql
      emit migrations/V018.sql
      emit migrations/V018.sql
      emit migrations/V019.sql
      emit migrations/V019.sql
      emit migrations/V020.sql
      emit migrations/V020.sql
    fi ;;
  *) exit 2 ;;
esac
