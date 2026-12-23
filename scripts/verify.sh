#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ERRORS=0
fail() { printf 'ERROR: %s\n' "$1" >&2; ERRORS=$((ERRORS + 1)); }

check_env_file() {
  local compose="$1" env_file="$2"
  local var
  while IFS= read -r var; do
    [ -n "$var" ] || continue
    if ! grep -qE "^${var}=" "$env_file"; then
      fail "${env_file#"$ROOT_DIR"/} missing required key: $var"
    fi
  done < <(grep -oE '\$\{[A-Z0-9_]+' "$compose" | sed 's/^\${//' | sort -u)
}

for compose in "$ROOT_DIR"/postgres-cluster/postgres-compose.yml \
               "$ROOT_DIR"/keycloak-cluster/keycloak-compose.yml \
               "$ROOT_DIR"/monitoring-cluster/monitoring-compose.yml; do
  [ -f "$compose" ] || fail "missing ${compose#"$ROOT_DIR"/}"
done

for script in "$ROOT_DIR"/postgres-cluster/init-postgres1.sh \
              "$ROOT_DIR"/postgres-cluster/init-postgres2.sh; do
  bash -n "$script" || fail "syntax error in ${script#"$ROOT_DIR"/}"
done

check_env_file "$ROOT_DIR/postgres-cluster/postgres-compose.yml" "$ROOT_DIR/postgres-cluster/.env"
check_env_file "$ROOT_DIR/keycloak-cluster/keycloak-compose.yml" "$ROOT_DIR/keycloak-cluster/.env"

for var in POSTGRES_USER POSTGRES_PASSWORD POSTGRES_DB REPLICATOR_USER REPLICATOR_PASSWORD \
           POSTGRES_PUBLICATION_NAME POSTGRES_SUBSCRIPTION_NAME; do
  grep -qE "^${var}=" "$ROOT_DIR/postgres-cluster/.env" \
    || fail "postgres-cluster/.env missing required key: $var"
done

if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
  for compose in "$ROOT_DIR"/postgres-cluster/postgres-compose.yml \
                 "$ROOT_DIR"/keycloak-cluster/keycloak-compose.yml \
                 "$ROOT_DIR"/monitoring-cluster/monitoring-compose.yml; do
    docker compose -f "$compose" config >/dev/null 2>&1 \
      || fail "docker compose config failed for ${compose#"$ROOT_DIR"/}"
  done
fi

[ "$ERRORS" -eq 0 ] || exit 1
printf 'OK: verified compose configs, env templates, and init scripts.\n'
