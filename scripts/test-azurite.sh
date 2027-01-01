#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
key=$(openssl rand -base64 48)
account=bloodtest
id=$(AZURITE_ACCOUNTS="$account:$key" docker run -d --rm -e AZURITE_ACCOUNTS \
    -p 127.0.0.1::10000 mcr.microsoft.com/azure-storage/azurite:3.35.0 \
    azurite-blob --blobHost 0.0.0.0 --skipApiVersionCheck --silent)
trap 'docker rm -f "$id" >/dev/null' EXIT
endpoint=$(docker port "$id" 10000/tcp)
export DUCKDB_AZURE_TEST_CONNECTION_STRING="DefaultEndpointsProtocol=http;AccountName=$account;AccountKey=$key;BlobEndpoint=http://$endpoint/$account;"
export DUCKDB_AZURE_TEST_CONTAINER=blood-integration
export AZURE_STORAGE_CONNECTION_STRING="$DUCKDB_AZURE_TEST_CONNECTION_STRING"
curl -s --max-time 3 --retry 20 --retry-delay 1 --retry-all-errors "http://$endpoint/" >/dev/null
az storage container create --name "$DUCKDB_AZURE_TEST_CONTAINER" --only-show-errors --output none
scripts/test-cloud.sh azure "$@"
count=$(az storage blob list --container-name "$DUCKDB_AZURE_TEST_CONTAINER" --query "length([?ends_with(name, '.parquet')])" --output tsv)
echo "Azurite found $count Parquet files"
test "$count" -gt 0
