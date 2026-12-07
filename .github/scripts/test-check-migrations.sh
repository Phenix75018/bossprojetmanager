#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
CHECK="$ROOT/.github/scripts/check-migrations.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

new_case() {
  rm -rf "$TMP/case"
  mkdir -p "$TMP/case/supabase/migrations" "$TMP/case/drizzle/migrations"
}

assert_result() {
  local expected=$1
  local name=$2
  set +e
  (cd "$TMP/case" && bash "$CHECK") >"$TMP/output" 2>&1
  local actual=$?
  set -e
  if [[ "$actual" -ne "$expected" ]]; then
    echo "FAIL: $name (expected $expected, got $actual)"
    cat "$TMP/output"
    exit 1
  fi
  echo "PASS: $name"
}

new_case
cat >"$TMP/case/supabase/migrations/001_create.sql" <<'SQL'
CREATE TABLE public.projects (id uuid PRIMARY KEY);
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
SQL
cat >"$TMP/case/drizzle/migrations/002_grants.sql" <<'SQL'
GRANT SELECT ON public.projects TO authenticated;
SQL
assert_result 0 "a later corrective migration supplies the grant"

new_case
cat >"$TMP/case/supabase/migrations/001_create.sql" <<'SQL'
CREATE TABLE public.projects (id uuid PRIMARY KEY);
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
SQL
assert_result 1 "a table without any grant is rejected"

new_case
cat >"$TMP/case/supabase/migrations/001_create.sql" <<'SQL'
CREATE TABLE public.projects (id uuid PRIMARY KEY);
GRANT SELECT ON public.projects TO authenticated;
SQL
assert_result 1 "a table without row-level security is rejected"

echo "All migration-check tests passed."
