#!/bin/bash
set -e
# Source the .env next to this script, wherever it is run from
# (in the container these scripts and .env sit in /docker-entrypoint-initdb.d/).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/.env"

# Create a replication role
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
  CREATE ROLE $REPLICATOR_USER WITH REPLICATION PASSWORD '$REPLICATOR_PASSWORD' LOGIN;
  CREATE PUBLICATION $POSTGRES_PUBLICATION_NAME FOR ALL TABLES;
EOSQL