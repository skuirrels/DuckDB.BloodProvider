#!/usr/bin/env bash
set -euo pipefail
export BLOOD_TEST_PG_PASSWORD
BLOOD_TEST_PG_PASSWORD=$(openssl rand -hex 24)
pg=$(POSTGRES_PASSWORD="$BLOOD_TEST_PG_PASSWORD" docker run --rm -d -e POSTGRES_PASSWORD \
    -p 127.0.0.1::5432 postgres:17.10-alpine3.23)
trap 'docker rm -f "$pg" >/dev/null' EXIT
for i in {1..60}; do
    if docker exec "$pg" pg_isready -q -h 127.0.0.1 -U postgres; then break; fi
    sleep 1
done
docker exec "$pg" pg_isready -h 127.0.0.1 -U postgres
endpoint=$(docker port "$pg" 5432/tcp)
export BLOOD_TEST_PG_PORT="${endpoint##*:}"
scripts/run-integration.sh distributed "$@"
