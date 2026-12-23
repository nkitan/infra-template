#!/usr/bin/env bash
set -euo pipefail

# Source the .env next to this script, wherever it is run from
# (in the container these scripts and .env sit in /docker-entrypoint-initdb.d/).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: $ENV_FILE not found" >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$ENV_FILE"

require_var() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    echo "ERROR: $name must be set in $ENV_FILE" >&2
    exit 1
  fi
}

for var in POSTGRES_USER POSTGRES_PASSWORD POSTGRES_DB REPLICATOR_USER REPLICATOR_PASSWORD POSTGRES_PUBLICATION_NAME POSTGRES_SUBSCRIPTION_NAME; do
  require_var "$var"
done

POSTGRES_HOST="${POSTGRES_HOST:-postgres1}"
POSTGRES_PORT="${POSTGRES_PORT:-5432}"

# libpq connection-string value: single-quote and escape backslashes/quotes.
libpq_value() {
  local value="${1//\\/\\\\}"
  value="${value//\'/\\\'}"
  printf "'%s'" "$value"
}

# Wait until the primary has finished initialising and published its tables.
ready=0
for _ in $(seq 1 30); do
  if result=$(PGPASSWORD="$POSTGRES_PASSWORD" psql -h "$POSTGRES_HOST" -p "$POSTGRES_PORT" \
    -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -tA \
    -v publication_name="$POSTGRES_PUBLICATION_NAME" 2>/dev/null <<'EOSQL'
SELECT 1 FROM pg_publication WHERE pubname = :'publication_name';
EOSQL
  ); then
    if [[ "${result//[$'\r\n ']/}" == "1" ]]; then
      ready=1
      break
    fi
  fi
  sleep 2
done

if [[ "$ready" -ne 1 ]]; then
  echo "ERROR: publication $POSTGRES_PUBLICATION_NAME was not available on $POSTGRES_HOST:$POSTGRES_PORT" >&2
  exit 1
fi

CONNINFO="host=$(libpq_value "$POSTGRES_HOST") port=$(libpq_value "$POSTGRES_PORT") user=$(libpq_value "$REPLICATOR_USER") password=$(libpq_value "$REPLICATOR_PASSWORD") dbname=$(libpq_value "$POSTGRES_DB")"

# Create a subscription to postgres1
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -v subscription_name="$POSTGRES_SUBSCRIPTION_NAME" \
  -v publication_name="$POSTGRES_PUBLICATION_NAME" \
  -v conninfo="$CONNINFO" <<'EOSQL'
  CREATE SUBSCRIPTION :"subscription_name"
  CONNECTION :'conninfo'
  PUBLICATION :"publication_name";
EOSQL
