#!/usr/bin/env bash
# Compile a fresh application from CLI-generated source with only the library packages.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [[ -n ${BLOOD_DUCKDB_LIB_DIR:-} ]]; then export DYLD_LIBRARY_PATH="$BLOOD_DUCKDB_LIB_DIR"; fi
blood build blood_duckdb_cli.main -o "$work/cli" "$@"
mkdir -p "$work/consumer/src"
cp -R pkg "$work/"
cat > "$work/workspace.blood" <<'WORKSPACE'
Workspace {
    members: ["pkg/duckdb/*", "consumer"]
}
WORKSPACE
cat > "$work/consumer/package.blood" <<'PACKAGE'
Package {
    name: "consumer"
    version: "0.1.0"
    deps: [
        Dep { name: "duckdb.sys", allow_ffi: true }
        Dep { name: "duckdb.driver", allow_ffi: true }
        Dep { name: "duckdb.provider", allow_ffi: true }
    ]
    ffi: Ffi {}
}
PACKAGE
cd "$work"
echo 'CREATE TABLE readings(id INTEGER PRIMARY KEY, label VARCHAR NOT NULL, payload STRUCT(code VARCHAR, location STRUCT(x INTEGER, y INTEGER)), doubled INTEGER GENERATED ALWAYS AS (id * 2) VIRTUAL);' > create.sql
./cli migrations script --migration 001_readings create.sql --output schema.sql
"${DUCKDB_CLI:-duckdb}" -bail source.duckdb < schema.sql
./cli scaffold source.duckdb --namespace consumer --output consumer/src/model.blood
cat > consumer/src/main.blood <<'BLOOD'
namespace consumer

pub fn main() fails { duckdb.provider.ProviderError } {
    provide { std.sys.Host, std.Unsafe, duckdb.driver.DuckDbRuntime, duckdb.provider.DbDiagnostics.Noop } {
        let models = duckdb.provider.ModelRegistry.new()
        register_scaffolded_models(mut models)
        let ctx = duckdb.provider.DbContext.open_with_models(duckdb.provider.ProviderOptions.in_memory(), move models)?
        defer ctx.close()
        let _ = ctx.ensure_created()?
        let payload = ReadingsPayload { code: .Some("sample"), location: .Some(ReadingsPayloadLocation { x: .Some(7), y: .Some(3) }) }
        let _ = ctx.sql_query_dynamic_raw("INSERT INTO readings VALUES (1, 'first', ?) RETURNING id", [payload.to_value()])?.collect_and_close()?
        let patch = duckdb.provider.SetAssignment.struct_field("payload",["location","y"],duckdb.provider.lit_i64(8))?
        let _ = ctx.execute_update("readings",[move patch],.None)?
        assert ctx.sql_query_dynamic_raw("SELECT count(*) FROM readings WHERE doubled=id * 2 AND payload.location.y=8", [])?.collect_and_close()?[0][0] is .Int64(1)
        let data = ctx.sql_query_dynamic_raw("SELECT payload FROM readings", [])?.collect_and_close()?
        let decoded = ReadingsPayload.from_value(data[0][0])?
        assert decoded.code is .Some("sample") && decoded.location is .Some(point) && point.x is .Some(7)
        let _ = ctx.execute_sql("UPDATE readings SET label='changed' WHERE id=1")?
        let rows = ctx.execute_query(duckdb.provider.QueryBuilder.from_table("readings")
            .select([duckdb.provider.select_expr(duckdb.provider.col("label"))]))?.collect_and_close()?
        assert rows.len() == 1 && rows[0][0] is .Varchar("changed")
    }
}
BLOOD
blood build consumer.main -o "$work/application" "$@"
./application
