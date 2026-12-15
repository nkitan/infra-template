#!/bin/bash
set -e
# Source the .env next to this script, wherever it is run from
# (in the container these scripts and .env sit in /docker-entrypoint-initdb.d/).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/.env"

# Create a subscription to postgres1
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
  CREATE SUBSCRIPTION $POSTGRES_SUBSCRIPTION_NAME
  CONNECTION 'host=postgres1 port=5432 user=$REPLICATOR_USER password=$REPLICATOR_PASSWORD dbname=$POSTGRES_DB'
  PUBLICATION $POSTGRES_PUBLICATION_NAME;
EOSQL