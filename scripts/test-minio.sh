#!/usr/bin/env bash
# Use the same PGSTY MinIO fork and client as DuckDB.EFCoreProvider.
set -euo pipefail
cd "$(dirname "$0")/.."

unset BLOOD_TEST_CLOUD_URI BLOOD_TEST_MINIO_SCHEME
if [[ ${1:-} == gcs ]]; then
    export BLOOD_TEST_MINIO_SCHEME=gcs
    shift
fi
server=pgsty/minio:RELEASE.2026-08-04T00-00-00Z
client=pgsty/mc:RELEASE.2026-09-16T00-00-00Z
export BLOOD_TEST_MINIO_USER=bloodtest
BLOOD_TEST_MINIO_PASSWORD=$(openssl rand -hex 24)
export BLOOD_TEST_MINIO_PASSWORD
export BLOOD_TEST_BUCKET=blood-integration

# Use a private, disposable data directory and let Docker pick the loopback port.
container=$(MINIO_ROOT_USER="$BLOOD_TEST_MINIO_USER" MINIO_ROOT_PASSWORD="$BLOOD_TEST_MINIO_PASSWORD" \
    docker run -d --rm -p 127.0.0.1::9000 \
    -e MINIO_ROOT_USER -e MINIO_ROOT_PASSWORD "$server" server /data)
trap 'docker rm -f "$container" >/dev/null' EXIT
endpoint=$(docker port "$container" 9000/tcp)
export BLOOD_TEST_MINIO_ENDPOINT="$endpoint"
run_mc() {
    MC_HOST_fixture="http://$BLOOD_TEST_MINIO_USER:$BLOOD_TEST_MINIO_PASSWORD@127.0.0.1:9000" \
        docker run --rm --network "container:$container" -e MC_HOST_fixture "$client" "$@"
}

curl -fs --max-time 3 --retry 20 --retry-delay 1 --retry-all-errors \
    "http://$endpoint/minio/health/ready" || {
    echo "MinIO failed to become ready at $endpoint" >&2
    exit 1
}
run_mc mb "fixture/$BLOOD_TEST_BUCKET"
if [[ ${1:-} == distributed ]]; then
    shift
    scripts/test-distributed.sh "$@"
    run_mc find "fixture/$BLOOD_TEST_BUCKET/distributed/" --name "*.parquet" | grep -E "\.parquet$"
    exit 0
fi
if [[ -n ${BLOOD_DUCKDB_LIB_DIR:-} ]]; then export DYLD_LIBRARY_PATH="$BLOOD_DUCKDB_LIB_DIR"; fi
BLOOD_NO_VERDICT_CACHE=1 blood test --tag object-storage --timeout 120 --show-output "$@"

# Also verify via the S3 API, independently of DuckDB and its caches.
for prefix in tiered/events/gen_1 tiered/events/gen_2 lake history retention partition_ops nested_graph catalogue_guard markers publication_drift/events/gen_2 shared_reopen/orders shared_reopen/returns; do
    run_mc find "fixture/$BLOOD_TEST_BUCKET/$prefix/" --name '*.parquet' | grep -E '\.parquet$'
done
run_mc find "fixture/$BLOOD_TEST_BUCKET/markers/" --name '_blood_candidate' | grep -E '/gen_1/_blood_candidate$'
