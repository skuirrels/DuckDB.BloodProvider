#!/usr/bin/env bash
# Use the same PGSTY MinIO fork and client as DuckDB.EFCoreProvider.
set -euo pipefail
cd "$(dirname "$0")/.."

server=pgsty/minio:RELEASE.2026-08-04T00-00-00Z
client=pgsty/mc:RELEASE.2026-09-16T00-00-00Z
export MINIO_ROOT_USER=bloodtest
MINIO_ROOT_PASSWORD=$(openssl rand -hex 24)
export MINIO_ROOT_PASSWORD
export BLOOD_TEST_BUCKET=blood-integration

# Use a private, disposable data directory and let Docker pick the loopback port.
container=$(docker run -d --rm -p 127.0.0.1::9000 \
    -e MINIO_ROOT_USER -e MINIO_ROOT_PASSWORD "$server" server /data)
trap 'docker rm -f "$container" >/dev/null' EXIT
endpoint=$(docker port "$container" 9000/tcp)
export BLOOD_TEST_MINIO_ENDPOINT="$endpoint"
export MC_HOST_fixture="http://$MINIO_ROOT_USER:$MINIO_ROOT_PASSWORD@127.0.0.1:9000"
run_mc() {
    docker run --rm --network "container:$container" -e MC_HOST_fixture "$client" "$@"
}

curl -fs --max-time 3 --retry 20 --retry-delay 1 --retry-all-errors \
    "http://$endpoint/minio/health/ready" || {
    echo "MinIO failed to become ready at $endpoint" >&2
    exit 1
}
run_mc mb "fixture/$BLOOD_TEST_BUCKET"
BLOOD_NO_VERDICT_CACHE=1 blood test --tag object-storage --timeout 120 --show-output "$@"

# Also verify via the S3 API, independently of DuckDB and its caches.
for prefix in tiered lake; do
    run_mc find "fixture/$BLOOD_TEST_BUCKET/$prefix/" --name '*.parquet' | grep -E '\.parquet$'
done
