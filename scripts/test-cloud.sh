#!/usr/bin/env bash
# Real object storage is explicitly opt-in. Never infer a destination from ambient credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
case "$1" in
    s3)
        : "${DUCKDB_AWS_S3_TEST_BUCKET:?}" "${DUCKDB_AWS_S3_TEST_REGION:?}"
        : "${DUCKDB_AWS_S3_TEST_KEY:?}" "${DUCKDB_AWS_S3_TEST_SECRET:?}"
        base="s3://$DUCKDB_AWS_S3_TEST_BUCKET" ;;
    gcs)
        : "${DUCKDB_GCS_TEST_BUCKET:?}" "${DUCKDB_GCS_TEST_KEY:?}" "${DUCKDB_GCS_TEST_SECRET:?}"
        base="gcs://$DUCKDB_GCS_TEST_BUCKET" ;;
    azure)
        : "${DUCKDB_AZURE_TEST_CONTAINER:?}" "${DUCKDB_AZURE_TEST_CONNECTION_STRING:?}"
        base="az://$DUCKDB_AZURE_TEST_CONTAINER" ;;
    *) echo "Expected s3, gcs or azure" >&2; exit 2 ;;
esac
shift
run_id=$(openssl rand -hex 16)
export BLOOD_TEST_CLOUD_URI="$base/blood-integration/$run_id"
echo "Running storage tests under blood-integration/$run_id"
if [[ -n ${BLOOD_DUCKDB_LIB_DIR:-} ]]; then export DYLD_LIBRARY_PATH="$BLOOD_DUCKDB_LIB_DIR"; fi
BLOOD_NO_VERDICT_CACHE=1 blood test --tag object-storage --timeout 600 --show-output "$@"
