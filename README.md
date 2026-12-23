# Infrastructure Template

Infrastructure-as-Code (Docker Compose) templates for self-hosted services:

- `postgres-cluster/` — PostgreSQL primary/secondary cluster with Pgpool-II
  and pgAdmin (logical replication with publication/subscription init scripts)
- `keycloak-cluster/` — Keycloak server backed by its own PostgreSQL
  instance
- `monitoring-cluster/` — Prometheus + Grafana monitoring stack

## Features

- One-command stacks per service (`docker compose up -d`)
- PostgreSQL logical-replication setup between the two nodes, fronted by
  Pgpool with a pgAdmin UI on port 8888 (its login comes from `.env`:
  `PGADMIN_DEFAULT_EMAIL` / `PGADMIN_DEFAULT_PASSWORD`)
- Health checks and startup ordering so replicas wait for the primary and
  dependent services wait for healthy databases
- Keycloak with its own database (admin credentials via `.env`)
- Prometheus/Grafana with provisioned config files and persistent Grafana
  storage; no `.env` needed for the monitoring stack (reference defaults are
  built in, override with `GF_SECURITY_ADMIN_USER` / `GF_SECURITY_ADMIN_PASSWORD`
  if desired)
- Pinned container image tags for reproducible deployments

## Requirements

- [Docker](https://www.docker.com/) / [Podman](https://podman.io/)
- Docker Compose (`docker compose`) or Podman-Compose
  ([podman-compose](https://docs.podman.io/en/v5.1.1/markdown/podman-compose.1.html))

## Quick start

```sh
git clone git@github.com:nkitan/infra-template.git
cd infra-template
```

## Usage

1. Head into the directory of the cluster you want:

   ```sh
   cd <service>-cluster
   # e.g. postgres-cluster, keycloak-cluster, monitoring-cluster
   ```

2. For `postgres-cluster` and `keycloak-cluster`, copy the committed
   `env.example` template to `.env` and set the required credentials, IPs
   etc. `.env` is git-ignored; change every password before deploying
   anywhere real. Compose will fail loudly if a required variable is missing.

   ```sh
   cp env.example .env
   vim .env
   ```

   `monitoring-cluster` needs no `.env`; edit
   `prometheus/prometheus.yml` or override the Grafana admin credentials in
   the environment if needed.

3. Run the stack:

   ```sh
   docker compose -f <service>-compose.yml up -d
   # e.g. docker compose -f postgres-compose.yml up -d
   ```

   (With the legacy binary this is `docker-compose -f <service>-compose.yml up -d`.)

Your infrastructure should now be up (PostgreSQL on 5432/5433, Pgpool on
5434, pgAdmin on <http://localhost:8888>).

> The PostgreSQL init scripts run only when the data volume is empty. If you
> change `init-postgres1.sh` / `init-postgres2.sh` or the replication names,
> remove the cluster volumes (`docker compose -f postgres-compose.yml down -v`)
> and start fresh.

### Additional Commands

- `docker ps` - See running services
- `docker inspect` - inspect running services -> [docker-inspect](https://docs.docker.com/reference/cli/docker/inspect/)
- `docker exec` - run custom commands on running services -> [docker-exec](https://docs.docker.com/reference/cli/docker/container/exec/)

A complete list of docker and docker-compose commands can be found [here](https://docs.docker.com/reference/cli/docker/) and [here](https://docs.docker.com/reference/cli/docker/compose/)

## Project structure

```
postgres-cluster/
├── postgres-compose.yml       # postgres1 + postgres2 + pgpool + pgadmin
├── init-postgres1.sh / init-postgres2.sh   # Replication setup on first boot
└── env.example                # Credentials template (copy to .env)
keycloak-cluster/
├── keycloak-compose.yml
└── env.example                # Credentials template (copy to .env)
monitoring-cluster/
├── monitoring-compose.yml
├── prometheus/prometheus.yml
└── grafana/grafana.yml
scripts/
└── verify.sh                  # Config/env/shell validation
```

## Development

Validate compose files, env templates, and shell syntax before deploying
(no containers are started):

```sh
bash scripts/verify.sh
```

The script checks `bash -n` for both init scripts, verifies every variable
referenced by a compose file exists in its `env.example` template, and runs
`docker compose config` for each stack when Docker Compose is available.
The individual checks are also:

```sh
docker compose -f postgres-cluster/postgres-compose.yml config
docker compose -f keycloak-cluster/keycloak-compose.yml config
docker compose -f monitoring-cluster/monitoring-compose.yml config
for f in postgres-cluster/init-postgres1.sh postgres-cluster/init-postgres2.sh; do bash -n "$f" || exit 1; done
```

(The `bash -n` loop matters: passing several files to one `bash -n`
invocation only checks the first.)

## License

![AGPL3](https://img.shields.io/badge/license-AGPL-blue.svg)

[LICENSE](LICENSE) © [nkitan](https://github.com/nkitan).
