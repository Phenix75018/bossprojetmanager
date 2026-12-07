#!/usr/bin/env bash
set -euo pipefail

shopt -s nullglob
migration_files=(supabase/migrations/*.sql drizzle/migrations/*.sql)

if ((${#migration_files[@]} == 0)); then
  echo "No migration files found; nothing to check."
  exit 0
fi

# Validate the cumulative schema: older applied migrations are immutable, so a
# later corrective migration may supply grants missing from the original one.
tables=$(grep -Eiho 'create table[[:space:]]+(if not exists[[:space:]]+)?public\.[a-z_][a-z0-9_]*' "${migration_files[@]}" \
  | sed -E 's/.*public\.//I' \
  | tr '[:upper:]' '[:lower:]' \
  | sort -u || true)

fail=0
while IFS= read -r table; do
  [[ -z "$table" ]] && continue

  if ! grep -Eiq "alter table[[:space:]]+(only[[:space:]]+)?public\.${table}[[:space:]]+enable row level security" "${migration_files[@]}"; then
    echo "::error::Table public.${table} has no ENABLE ROW LEVEL SECURITY in the migration history"
    fail=1
  fi

  if ! grep -Eiq "grant[[:space:]].*on[[:space:]]+(table[[:space:]]+)?(only[[:space:]]+)?public\.${table}[[:space:]]+to" "${migration_files[@]}"; then
    echo "::error::Table public.${table} has no explicit GRANT in the migration history"
    fail=1
  fi
done <<< "$tables"

if ((fail == 0)); then
  echo "All public tables have RLS and explicit GRANT statements."
fi
exit "$fail"
