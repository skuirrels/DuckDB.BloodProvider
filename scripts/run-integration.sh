#!/usr/bin/env bash
# Stage only the requested external tests, keeping ordinary blood test offline.
set -euo pipefail
cd "$(dirname "$0")/.."
suite=$1
if [[ $suite == quack ]]; then
    BLOOD_QUACK_PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
    export BLOOD_QUACK_PORT
fi
shift
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/pkg/duckdb"
cp -R pkg/duckdb/{provider,driver,sys} "$work/pkg/duckdb/"
cp workspace.blood "$work/"
if [[ $suite == legacy ]]; then
    export BLOOD_LEGACY_CATALOG="$work/legacy.ducklake"
    python3 - "$BLOOD_LEGACY_CATALOG" <<'PYTHON'
import base64, gzip, hashlib, pathlib, sys
data = base64.b64decode(pathlib.Path('integration/fixtures/v03.db.gz.b64').read_bytes())
if hashlib.sha256(data).hexdigest() != 'e51404e176a06ab0209e0c4697df9b9f170e81f02c5dcf624c192a3f34ed2309':
    raise SystemExit("DuckLake v0.3 fixture checksum mismatch")
pathlib.Path(sys.argv[1]).write_bytes(gzip.decompress(data))
PYTHON
fi
if [[ $suite == distributed ]]; then
    cp integration/distributed.blood "$work/pkg/duckdb/provider/src/"
    (cd "$work" && blood build duckdb.provider.main -o "$work/worker" "$@")
    python3 integration/distributed.py "$work/worker"
    exit 0
fi
cp "integration/${suite}_tests.blood" "$work/pkg/duckdb/provider/src/"
cd "$work"
if [[ -n ${BLOOD_DUCKDB_LIB_DIR:-} ]]; then export DYLD_LIBRARY_PATH="$BLOOD_DUCKDB_LIB_DIR"; fi
BLOOD_NO_VERDICT_CACHE=1 blood test --tag "$suite" --timeout 180 --show-output "$@"
