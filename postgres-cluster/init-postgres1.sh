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

for var in POSTGRES_USER POSTGRES_DB REPLICATOR_USER REPLICATOR_PASSWORD POSTGRES_PUBLICATION_NAME; do
  require_var "$var"
done

# Create a replication role and publication. psql's :"var" / :'var'
# interpolation quotes identifiers and literals safely.
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -v repl_user="$REPLICATOR_USER" \
  -v repl_password="$REPLICATOR_PASSWORD" \
  -v publication_name="$POSTGRES_PUBLICATION_NAME" <<'EOSQL'
  CREATE ROLE :"repl_user" WITH REPLICATION LOGIN PASSWORD :'repl_password';
  CREATE PUBLICATION :"publication_name" FOR ALL TABLES;
EOSQL
