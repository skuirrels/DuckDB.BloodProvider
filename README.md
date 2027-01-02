# DuckDB.BloodProvider

**A full-stack DuckDB driver, analytical ORM provider, spatial toolkit, and CLI for the [Blood Programming Language](https://github.com/anomalyco/blood) — with first-class support for [DuckDB](https://duckdb.org) and [DuckLake](https://ducklake.select), built on Blood's `linear` resource handles, `extern service` FFI boundaries, and algebraic effects.**

[![Blood 0.0.30+](https://img.shields.io/badge/Blood-0.0.30%2B-B02A37)](https://github.com/anomalyco/blood)
[![DuckDB 1.5.6 | 2.0](https://img.shields.io/badge/DuckDB-1.5.6%20%7C%202.0%20Cyanoptera-FFF000?logo=duckdb&logoColor=black)](https://duckdb.org)
[![CI](https://github.com/skuirrels/DuckDB.BloodProvider/actions/workflows/ci.yml/badge.svg)](https://github.com/skuirrels/DuckDB.BloodProvider/actions/workflows/ci.yml)
[![Lint: 0 Findings](https://img.shields.io/badge/Lint-0%20findings-2EA043)](#verification--testing)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

`DuckDB.BloodProvider` brings features from [`skuirrels/DuckDB.EFCoreProvider`](https://github.com/skuirrels/DuckDB.EFCoreProvider) and `Skuirrels.DuckDB.NET` to Blood — combining zero-overhead columnar C-API bindings, Apache Arrow C Data Interface interop, Blood-authored Scalar/Table/Aggregate UDFs & native `cdylib` DuckDB extensions, a strongly typed analytical query compiler, tracked writes, migrations, database-first scaffolding, spatial geometry, encryption at rest, DuckLake lakehouse catalogs, and hot/cold Parquet tiered storage.

---

## Core Capabilities

| Capability | Support |
|---|---|
| **Compile-time resource safety** | `linear` handles for `Database`, `Connection`, `Transaction`, `PreparedStatement`, `QueryResult`, `Appender`, `ArrowStream`, `ArrowAppender`, `DbContext`, `MigrationLockGuard`, `SecretBuffer`, and `QuackServerHandle` — impossible to leak or double-close |
| **Analytical query engine** | Fluent typed `QueryBuilder` & `SqlExpr` compiler: `ASOF JOIN` / `LEFT ASOF JOIN`, `QUALIFY` (`ROW_NUMBER`/`RANK`/`DENSE_RANK`), `GROUP BY ROLLUP`/`CUBE`/`GROUPING SETS`, `STRUCT`/`LIST`/`MAP`/`JSON`, and opt-in case-insensitive `ILIKE` & `COLLATE nocase` rules |
| **Application persistence** | `EnsureCreated`, explicit `ChangeTracker`, transactional `SaveChanges` (`INSERT ... RETURNING`, optimistic concurrency tokens, Dual-Role FK update planner, opt-in atomic write batching), `ExecuteUpdate`/`ExecuteDelete`, `HiLoAllocator`, and write-conflict retry |
| **High-throughput ingestion** | Columnar `Appender`-backed `BulkInsert` (`bulk_insert_typed` / `bulk_insert_rows` / `bulk_insert_typed_with_keys` with zero per-row `Map` allocations and 8,192-row sequence reservation), staged `Upsert` (`upsert_typed` & `upsert` with `ON CONFLICT` / `MERGE INTO` `LogicalKeyMerge`, 100k-cell budget, last-wins dedup, generated-key read-back), and typed `ExportToParquet` (ZSTD/Snappy/Gzip, `PARTITION_BY`) |
| **Open-format analytics** | Direct `FromParquet`, `FromCsv`, and `FromJsonFile` entity sources, `STRUCT` + `HasStructForeignKey` (`join_struct_fk` auto-inferring `INNER` vs `LEFT JOIN`), lossless streaming `DynamicQueryResult`, non-executing `CommandPlan` extraction & exact named-parameter replay, and `StoreTypeInspector` |
| **Lakehouse persistence (DuckLake)** | First-class `open_ducklake` (local metadata, named/default secrets, `also_attach`, `DUCKLAKE_VERSION`), `HiLoAllocator` keys, `AT (VERSION => ...)` / `AT (TIMESTAMP => ...)` time travel, commit metadata, and typed `DuckLakeMaintenance` (`dry_run => true` defaults) |
| **Tiered storage (Hot + Cold)** | Hot DuckDB tables + cold Hive-partitioned Parquet (`*_tiered` views, automatic Hive partition pruning via `build_pruned_tiered_query` / `with_tier_partition_pruning`, shared child views across multiple roots via `refresh_shared_child_tiered_view`, hot-child semijoin crash guard, BLAKE3 contract marker), `archive_tier`, `bootstrap_archive_tier`, `reconcile_archive_tier`, `restore_archive_tier`, retention planning/publish, recovery checkpoints, and `TierFailureHook` crash testing |
| **Encryption at rest** | AES-256-GCM database, WAL, and `temp_file_encryption` via algebraic `KeyVault` service, `std.mem.volatile_zero` secret wiping, error redaction, and process-local SHA-256 key-fingerprint & access-mode guard |
| **Migrations, scaffolding & CLI** | `__blood_migrations_history`, `KeyedInsert` / `ConditionalUpdate` lock guards with stale-lock recovery SQL, DuckDB 1.5 vs 2.0 capability-gated DDL, opt-in `RebuildTable`, plain SQL scripts, database-first `.blood` codegen, and standalone `blood_duckdb_cli` |
| **Spatial (`duckdb.spatial`)** | Pure Blood OGC Simple Features `Geometry` ADT (all 7 types + `EMPTY` + Z/M/ZM + SRID), hardened WKT/EWKT & ISO/EWKB codecs, `spatial` extension auto-load, and 35+ DuckDB `ST_*` query & aggregate translators |
| **Low-level driver & extensibility** | All 42 DuckDB types (`HugeInt`, `Decimal`, `Uuid`, `Bignum`, all temporal precisions, recursive `LIST`/`ARRAY`/`STRUCT`/`MAP`/`UNION`), zero-copy Arrow C Data Interface, Scalar/Table/Aggregate UDFs, and `ExtensionKit` (`cdylib`) |
| **Experimental Quack profile** | Loopback-guarded `QuackServerHandle`, `quack_query_by_name` transport, DuckDB 1.5.x sequence bootstrap, SQL string/comment/dollar-quote-aware fail-closed literal `CommandPlan` replay, and diagnostics snapshots |

> **Workload scope:** DuckDB is an embedded analytical engine designed for analytics, reporting, local/edge data apps, lakehouse queries, and Parquet pipelines — not a drop-in replacement for a high-concurrency OLTP server database.

---

## Workspace Architecture

| Layer | Package | Description |
|---|---|---|
| **Layer 1** | [`pkg/duckdb/sys`](pkg/duckdb/sys) | Raw `extern service DuckDbApi` & `IndirectApi` C bindings and `@repr(C)` ABI structs for `duckdb.h` + Apache Arrow C Data Interface |
| **Layer 2** | [`pkg/duckdb/driver`](pkg/duckdb/driver) | Safe idiomatic Blood driver (`Skuirrels.DuckDB.NET` parity): refcounted `Database`/`Connection`, `InstanceCache`, `Transaction`, `PreparedStatement`, columnar `VectorDataReader`, `Appender`, `ArrowStream`/`ArrowAppender`, UDFs, and `ExtensionKit` |
| **Layer 3** | [`pkg/duckdb/provider`](pkg/duckdb/provider) | Analytical ORM & query engine (`DuckDB.EFCoreProvider` parity): `DbContext`, `EngineCapabilities`, algebraic effects (`DbDiagnostics`, `KeyVault`, `TierFailureHook`), query compiler, writes, bulk/upsert/export, migrations, scaffolding, Encrypted, DuckLake, Tiered Storage, and Quack |
| **Spatial** | [`pkg/duckdb/spatial`](pkg/duckdb/spatial) | OGC `Geometry` ADT, WKT/EWKT & ISO/EWKB codecs, `use_spatial`, and `ST_*` query/aggregate translators |
| **CLI** | [`tools/blood_duckdb_cli`](tools/blood_duckdb_cli) | Standalone CLI for read-only schema inspection (`inspect`), database-first `.blood` model generation (`scaffold`), and migration inspection (`migrations status` / `migrations script`) |
| **Samples & Bench** | [`samples/`](samples) | Runnable end-to-end apps (`quickstart`, `ducklake`, `tiered-storage`), throughput `benchmarks`, and native loadable DuckDB C-ABI extension (`blood-extension` `cdylib`) |

---

## Getting Started

### Prerequisites

- **Blood** `0.0.30+` (`anomalyco/blood`)
- **`libduckdb`** (`1.5.6+` or `2.0.x`, e.g. `brew install duckdb` on macOS). DuckDB 2.0-only C API symbols such as `duckdb_create_timestamp_tz_ns` are resolved dynamically via `dlsym` so compiled binaries run cleanly on both DuckDB 1.5.6 and DuckDB 2.0.x.

### Runnable Samples

Run any bundled sample application directly with `blood run`:

```sh
blood run sample_quickstart.main        # SaveChanges, zero-map BulkInsertTyped, UpsertTyped, ROLLUP
blood run sample_ducklake.main          # Local DuckLake catalog, Hi-Lo keys, time travel, maintenance
blood run sample_tiered_storage.main    # Hot DuckDB + cold Hive-partitioned Parquet + partition pruning
blood run --release sample_benchmarks.main  # 100,000-row typed ingestion, read, upsert & batching benchmark
```

### Quick Start: Model, Persist, and Query

```blood
provide { std.sys.Host, std.Unsafe, duckdb.driver.DuckDbRuntime, duckdb.provider.DbDiagnostics.Noop } {
    // 1. Define entity metadata
    let records = duckdb.provider.EntityMeta.table("records")
        .with_column(duckdb.provider.ColumnDef.new("id", "BIGINT").as_primary_key().with_auto_increment())
        .with_column(duckdb.provider.ColumnDef.new("external_key", "VARCHAR"))
        .with_column(duckdb.provider.ColumnDef.new("amount", "DOUBLE"))
        .with_index(duckdb.provider.IndexDef { name: "ux_records_key", columns: ["external_key"], is_unique: true })

    let models = duckdb.provider.ModelRegistry.new()
    models.register(move records)

    // 2. Open DbContext (linear handle — guaranteed closed via defer)
    let opts = duckdb.provider.ProviderOptions.duckdb("Data Source=sample.duckdb")
        .with_memory_limit("2GB")
        .with_threads(4)
        .with_bulk_insert_batching()

    let ctx = duckdb.provider.DbContext.open_with_models(move opts, move models)?
    defer ctx.close()
    let _ = ctx.ensure_created()?

    // 3. Track & persist changes via SaveChanges (populates AutoIncrement IDs via INSERT ... RETURNING)
    let ct = duckdb.provider.ChangeTracker.new()
    let row = Map.new<str, duckdb.driver.DuckDbValue>()
    row.insert("external_key", .Varchar("rec-1001"))
    row.insert("amount", .Double(249.50))
    let idx = ct.add("records", move row)
    let saved = ctx.save_changes(mut ct)?

    // 4. Run a typed query and stream rows
    let q = duckdb.provider.QueryBuilder.from_table("records")
        .select([
            duckdb.provider.select_expr(duckdb.provider.col("id")),
            duckdb.provider.select_expr(duckdb.provider.col("external_key")),
            duckdb.provider.select_expr(duckdb.provider.col("amount")),
        ])
        .filter(duckdb.provider.col("amount").ge(duckdb.provider.named_param("min_amt", .Double(100.0))))
        .order_by(duckdb.provider.col("id"), false)

    let rows = ctx.execute_query(q)?.collect_and_close()?
}
```

---

## Feature Showcase

### Analytical SQL: `ASOF JOIN`, `QUALIFY`, `ROLLUP`/`CUBE`/`GROUPING SETS`

```blood
// Nearest-match ASOF JOIN + deterministic QUALIFY ROW_NUMBER ranking
let priced = QueryBuilder.from_table("trades")
    .with_alias("t")
    .as_of_join(
        QuerySource.Table { schema: .None, name: "quotes" },
        "q",
        qcol("t", "symbol").eq(qcol("q", "symbol"))
            .and(qcol("t", "ts").ge(qcol("q", "ts"))),
    )
    .select([
        select_expr(qcol("t", "symbol")),
        select_expr(qcol("t", "ts")),
        select_expr(qcol("q", "price")),
    ])
    .order_by(qcol("t", "ts"), true)
    .qualify_ranking(.RowNumber, [qcol("t", "symbol")], .Eq, 1)?

// Hierarchical subtotals with GROUP BY ROLLUP / CUBE / GROUPING SETS
let summary = QueryBuilder.from_table("sales")
    .select([
        select_expr(col("region")),
        select_expr(col("category")),
        select_as(fn_sum(col("amount")), "total"),
    ])
    .group_by_rollup([col("region"), col("category")])
```

### High-Throughput Ingestion: Zero-Map `BulkInsertTyped`, `UpsertTyped`/`MERGE`, and `ExportToParquet`

```blood
// 1. Stream 100k+ plain Blood structs directly via DuckDB's columnar Appender (zero per-row Map allocations!)
let inserted = ctx.bulk_insert_typed_with_keys(
    readings_meta,
    mut reading_structs,
    hilo,
    { r => r.id.to_i64() },
    { mut r, k => r.id = k.to_i32() },
    { r, mut app =>
        app.append_i32(r.id)?
        app.append_str(r.sensor)?
        app.append_f64(r.value)?
    },
)?

// 2. Zero-Map staged Upsert by PK or alternate unique key (last-wins dedup, 100k-cell budget)
let upserted = ctx.upsert_typed(
    catalog_meta,
    catalog_structs.view_of(),
    UpsertOptions.by_columns(["sku"]),
) { r, mut app =>
    app.append_str(r.sku)?
    app.append_f64(r.price)?
}?

// Or MERGE INTO on a non-unique logical key (with pre-mutation duplicate-target guard)
let merged = ctx.upsert(
    logs_meta,
    mut metric_rows,
    UpsertOptions.by_columns(["metric_key"]).with_match_mode(.LogicalKeyMerge),
)?

// 3. Export any parameterized QueryBuilder directly to Hive-partitioned ZSTD Parquet
ctx.export_to_parquet(
    QueryBuilder.from_table("sales")
        .select([select_expr(col("id")), select_expr(col("region")), select_expr(col("amount"))])
        .filter(col("amount").ge(named_param("min_amt", .Double(100.0)))),
    "exports/sales_by_region",
    ParquetExportOptions.default()
        .with_compression(.Zstd)
        .with_partition_by(["region"])
        .with_overwrite_or_ignore(),
)?
```

### Open-Format Queries, Non-Executing `CommandPlan`, and Streaming Dynamic SQL

```blood
// Query Parquet, CSV, or JSON files directly as entities
let pq_ent = EntityMeta.from_parquet("RecordSnapshot", "data/*.parquet")
let rows = ctx.execute_query(
    QueryBuilder.from_entity(pq_ent)
        .filter(col("id").ge(param(.Int32(100))))
        .select([select_expr(col("code"))]),
)?.collect_and_close()?

// Capture SQL + exact typed parameters WITHOUT executing the query
let plan = ctx.get_command_plan(q)?
let count_plan = ctx.get_count_command_plan(q)?
let sum_plan = ctx.get_sum_command_plan(q, col("amount"))?

// Replay a captured CommandPlan or stream arbitrary unknown-shape SQL row-by-row
let dyn = ctx.sql_query_dynamic_plan(plan)?
defer dyn.close()
for c in dyn.columns() {
    // Inspect c.name, c.duckdb_type_name, c.type_id, c.logical_type
}
while dyn.next_row()? is .Some(row_vals) {
    // Lossless DuckDbValue vector aligned by ordinal
}
```

### DuckLake Lakehouse Profile, Time Travel & Maintenance

```blood
let lake_opts = DuckLakeOptions.local("analytics", "catalog/analytics.ducklake", .Some("data/analytics"))
    .with_automatic_migration()
    .with_ducklake_version("1.0") // Capability-gated on DuckDB 2.0+

let ctx = open_ducklake(ProviderOptions.in_memory(), lake_opts, move models)?
defer ctx.close()

// Client-side Hi-Lo key allocation (DuckLake has no sequences/RETURNING)
let hilo = HiLoAllocator.new()
defer hilo.close()
let _ = ctx.save_changes_with_hilo(mut tracker, hilo)?

// Record commit metadata & query historical snapshots
set_ducklake_commit_message(ctx, "analytics", "etl-bot", "nightly load", .Some("{\"run\":42}"))?

let historical = ctx.execute_query(
    QueryBuilder.from_table("lake_events")
        .as_of_snapshot(2)
        .select([select_as(fn_count_all(), "cnt")]),
)?.collect_and_close()?

// Typed maintenance facade (destructive operations default to dry_run => true)
let maint = ctx.ducklake("analytics")?
let snaps = maint.snapshots(ctx)?
let _ = maint.cleanup_old_files(ctx, DuckLakeMaintenanceOptions.safe_default())?
maint.flush_inlined_data(ctx)?
maint.merge_adjacent_files(ctx)?
```

For one table, pass a `DuckLakeTable { schema, table }` to `flush_table`, `merge_table` or `rewrite_table`. Flush results include the row count. Merge and rewrite return the files processed and created for each table. `DuckLakeMergeOptions` accepts optional `min_file_size` and `max_file_size` in bytes and a positive `max_compacted_files`. The rewrite deletion threshold ranges from 0 to 1. Set commit messages inside the transaction that publishes the snapshot.

For cleanup, call `cleanup_old_files_before(ctx, cutoff, opts)` or `delete_orphaned_files_before(ctx, cutoff, opts)` on the maintenance object. Supply a timestamp with a time zone and use `DuckLakeMaintenanceOptions.safe_default()` to review the paths before opting into `execute()`. The older methods without a cutoff now respect DuckLake's configured retention policy. They no longer request cleanup of all files.

### Encryption at Rest (AES-256-GCM + `KeyVault` Effect)

```blood
// Implement KeyVault as an algebraic effect layer — keys never enter SQL logs or diagnostics
layer AppKeyVault(secret: str): KeyVault {
    fn resolve_key(_alias: str) -> str fails { ProviderError } {
        secret.clone()
    }
}

let registry = KeyFingerprintRegistry.new()
defer registry.close()

let enc_opts = EncryptedDatabaseOptions.new("/var/lib/app/vault.duckdb", "vault")
    .with_storage_compatibility_version("v1.5.0") // Enforces >= v1.5.0

// Key is wrapped in a linear SecretBuffer wiped with std.mem.volatile_zero on scope exit,
// guarded by a process-local SHA-256 fingerprint + access-mode registry, and redacted from errors.
let ctx = provide { DbDiagnostics.Noop, AppKeyVault(vault_key) } {
    open_encrypted_duckdb(ProviderOptions.in_memory(), enc_opts, move models, registry)?
}
defer ctx.close()
```

### Tiered Storage (Hot DuckDB + Cold Hive-Partitioned Parquet)

Archive export and hot deletion use the same transaction snapshot. Publication, view refresh and deletion commit together. On failure, unpublished Parquet files can remain for generation cleanup. A retry skips occupied generations. Resolve any existing hot/cold key conflicts before archiving more rows.

```blood
let cfg = TierRootConfig.new(orders_meta, "id", "order_date", "/data/cold_archive")
    .with_granularity(.Month)
    .with_partition(TierPartitionColumn.by_month("order_date", "ym"))
    .including(TierChildConfig {
        entity: order_lines_meta
        parent_fk_column: "order_id"
        parent_key_column: "id"
        shared_root_scope_column: .None
        view_name: .None
    })

ensure_tiered_stores_created(ctx, cfg)?

// Archive cold orders + order_lines to Hive-partitioned ZSTD Parquet, refresh BLAKE3-signed
// `orders_tiered` / `order_lines_tiered` union views, and atomically delete archived hot rows:
let archived = archive_tier(ctx, cfg, "2026-03-01")?

// Query hot + cold with automatic Hive partition pruning pushdown
let pruned = build_pruned_tiered_query(
    cfg.clone(),
    col("order_date").ge(lit_str("2026-02-01")),
).select([select_as(fn_count_all(), "cnt")])
let recent_orders = ctx.execute_query(pruned)?.collect_and_close()?

// Lifecycle operations: restore hot+child rows, reconcile with tombstones, plan/publish retention,
// shared child views across multiple roots, recovery checkpoints, and `TierFailureHook` crash testing!
let restored = restore_archive_tier(ctx, cfg, [.Int32(42)])?
let ret_plan = plan_archive_retention(ctx, cfg, "2025-01-01")?
let new_gen = publish_archive_retention(ctx, cfg, ret_plan)?
```

### Spatial (`duckdb.spatial` — OGC `Geometry`, WKT/WKB, `ST_*`)

The serializers `to_wkt()`, `to_ewkt()` and `to_wkb()` and the query helpers `geom_from_wkt()` and `geom_from_wkb()` now return a `SpatialError` for inconsistent Z/M dimensions. Propagate the error with `?` or handle it explicitly. Geometry collections can contain members with different dimensions.

```blood
let opts = duckdb.spatial.use_spatial(duckdb.provider.ProviderOptions.in_memory())
let ctx = duckdb.provider.DbContext.open(move opts)?
defer ctx.close()

let zone = duckdb.spatial.Geometry.Polygon(duckdb.spatial.PolygonRings.new([
    duckdb.spatial.Coord.xy(0.0, 0.0),
    duckdb.spatial.Coord.xy(10.0, 0.0),
    duckdb.spatial.Coord.xy(10.0, 10.0),
    duckdb.spatial.Coord.xy(0.0, 10.0),
    duckdb.spatial.Coord.xy(0.0, 0.0),
]))

// Query with DuckDB ST_* functions and round-trip WKT / ISO WKB directly into Blood Geometry ADTs
let q = duckdb.provider.QueryBuilder.from_table("places")
    .select([
        duckdb.provider.select_as(duckdb.spatial.st_area(duckdb.provider.col("geom")), "area"),
        duckdb.spatial.select_geom_wkb(duckdb.provider.col("geom"), "wkb"),
    ])
    .filter(duckdb.spatial.st_contains(
        duckdb.provider.col("geom"),
        duckdb.spatial.geom_from_wkt(duckdb.spatial.Geometry.Point(duckdb.spatial.Coord.xy(3.0, 3.0)))?,
    ))
```

### Migrations & Database-First Scaffolding CLI (`blood_duckdb_cli`)

```blood
let m1 = Migration.new("001_create_users", [.CreateTable(users_meta)], [.DropTable { schema: .None, name: "users" }])
let m2 = Migration.new(
    "002_add_email",
    [
        .AddColumn { schema: .None, table: "users", column: ColumnDef.new("email", "VARCHAR").with_default_sql("''") },
        .AddUniqueConstraint { schema: .None, table: "users", name: "uq_users_email", columns: ["email"] },
        .RestartSequence { name: "seq_users_id", restart_with: 100 },
    ],
    [],
)

// Transactional lock-guarded upgrade & rollback
let up = ctx.migrate([m1, m2])?
let down = ctx.migrate_to([m1, m2], .Some("001_create_users"))?
```

Build and run the standalone CLI against any existing `.duckdb` database:

```sh
blood build blood_duckdb_cli.main -o target/blood_duckdb_cli

# Read-only schema & store-type inspection
./target/blood_duckdb_cli inspect analytics.duckdb

# Generate compiling Blood structs & EntityMeta builders from a live database
./target/blood_duckdb_cli scaffold analytics.duckdb --namespace app.models --output src/models.blood

# Inspect applied migrations or generate plain SQL scripts
./target/blood_duckdb_cli migrations status analytics.duckdb
./target/blood_duckdb_cli migrations script --profile native --version 2.0 \
    --migration 001_create_users migrations/001_create_users.sql \
    --migration 002_add_email migrations/002_add_email.sql --output upgrade.sql

# Generate only the migrations history table
./target/blood_duckdb_cli migrations script --history-only
```

Supply a unique ID and a trusted UTF-8 SQL file for each upgrade in application order. Each file contains the upgrade statements without transaction control or history writes. The CLI wraps each migration in a transaction, records its ID and writes the script to stdout unless you specify `--output`. Script generation does not execute the SQL.

`TransferTableSchema` requires the live catalog through `DbContext.migrate()` or `migrate_to()`. The provider recreates the table and indexes, copies the rows and checks the row count in the migration transaction. Use explicit DDL for offline transfers or unsupported metadata such as comments, tags, foreign keys and custom index methods.

### Low-Level Driver: Apache Arrow, UDFs & Native DuckDB Extensions (`ExtensionKit`)

- **Zero-Copy Arrow C Data Interface:** Stream record batches out via `stmt.execute_arrow_stream()` (`ArrowStream` -> `ArrowSchemaBox` / `ArrowArrayBox`) and ingest directly via `conn.create_arrow_appender("tbl", move schema)` (`ArrowAppender.append_batch`).
- **Blood UDFs:** Register Scalar (`register_scalar_i64`, `register_scalar_f64`, `register_scalar_str`, `register_scalar_vector`), Table (`register_table_dataset` with projection pushdown, cardinality hints, and `max_rows`), and Aggregate (`register_aggregate_i64`) functions into DuckDB SQL.
- **Native DuckDB Extensions (`cdylib`):** Build loadable native C-ABI DuckDB extensions directly in Blood (see [`samples/blood-extension`](samples/blood-extension/src/ext.blood)):

```sh
blood build blood_ext --emit cdylib -o target/libblood_ext.dylib
```

---

## Configuration Options (`ProviderOptions`)

| Option | Purpose | Default |
|---|---|---|
| `.with_bulk_insert_batching()` | Batch consecutive `SaveChanges` inserts into multi-row `INSERT ... VALUES ... RETURNING` | `false` |
| `.with_bulk_update_batching()` | Batch eligible `SaveChanges` updates into typed `UPDATE ... FROM (VALUES ...)` | `false` |
| `.with_bulk_delete_batching()` | Batch eligible `SaveChanges` deletes into `DELETE ... WHERE pk IN (...)` | `false` |
| `.with_max_batch_size(n)` | Maximum rows merged per batched `SaveChanges` statement | `100` |
| `.with_case_insensitive_string_searches()` | Translate `StartsWith` / `Contains` / `EndsWith` using `ILIKE` with literal `%`/`_` escaping | `false` |
| `.with_case_insensitive_string_comparisons()` | Apply `COLLATE nocase` to string `=`/`<>`/`IN` while preserving explicit collations, FK joins, and self-column comparisons | `false` |
| `.with_memory_limit("4GB")` | Cap DuckDB buffer-manager memory on connection open | Engine default |
| `.with_threads(4)` | Set DuckDB query worker thread count on connection open | Engine default |
| `.with_checkpoint_threshold("1GB")` | Tune automatic WAL checkpoint threshold | Engine default |
| `.with_file_search_path("/data")` | Configure relative file resolution search path | Engine default |
| `.with_storage_compatibility_version("v1.5.0")` | Pin DuckDB storage format compatibility version | Engine default |
| `.with_extension("httpfs", .LoadOnly)` | Load (`LoadOnly`), install+load (`InstallAndLoad`), or declare (`CallerManaged`) extensions | none |
| `.with_retry_on_failure(5, 2000)` | Replay genuine DuckDB/DuckLake write-write conflicts with jittered exponential backoff | `false` |
| `.with_migration_lock_timeout_ms(300000)` | Maximum wait for `__blood_migrations_lock` before failing with stale-lock recovery SQL | `300000` (5 min) |
| `.with_migration_table_rebuilds()` | Opt in to atomic `RebuildTable` migrations for constraint changes DuckDB cannot alter in place | `false` |

---

## Diagnostics, Transactions & Retries

### Structured Telemetry via `DbDiagnostics`

Capture start/completion/failure telemetry (`BulkInsert`, `Upsert`, `ExportToParquet`, `TieredStorage`, `ExtensionLoad`, `DuckLakeAttach`, `EncryptedAttach`, `QuackServer`) with a composable Blood service layer:

```blood
let sink = duckdb.provider.DiagnosticsSink.new()
defer sink.close()

provide { duckdb.provider.DbDiagnostics.Capture(sink) } {
    let _ = ctx.bulk_insert_typed(ent, rows.view_of()) { r, mut app => ... }?
}
let events = sink.snapshot()
```

### Aborted-Transaction Guard & Write-Conflict Retry

DuckDB aborts the entire active transaction on statement error and silently rolls back a subsequent `COMMIT`. `duckdb.driver.Transaction` tracks aborted state in a `linear` handle so `tx.commit()` fails explicitly with `TransactionAborted` instead of silently discarding work. For concurrent writers on Native DuckDB or DuckLake, enable `.with_retry_on_failure(max_retries, max_delay_ms)` or wrap transactions in `execute_with_retry` to automatically replay genuine write-write conflicts with jittered exponential backoff.

---

## Performance

Measured on Apple M4 Pro comparing `DuckDB.BloodProvider` `v2.0.0` against `DuckDB.EFCoreProvider` (.NET 11) across DuckDB `1.5.6` and `2.0.1` — see [`docs/BENCHMARK-COMPARISON.md`](docs/BENCHMARK-COMPARISON.md) for all 13 workloads (`EF Core / BloodProvider`; lower is better):

| Workload (DuckDB 1.5.6) | Time (ms) | Allocated (MiB) | Peak RSS (MiB) |
|---|---:|---:|---:|
| Idle, database open | n/a | n/a | 113.9 / **23.8** |
| `BulkInsertTyped` (100,000 rows) | 21.2 / **21.1** | 0.010 / **0.001** | 167.0 / **64.3** |
| `BulkInsertTyped` + build 100,000 structs | 35.5 / **22.8** | 11.445 / **3.815** | 181.0 / **64.2** |
| Insert 1,000 rows (batched) | 9.5 / **5.7** | 5.047 / **3.455** | 153.6 / **36.6** |
| Update 1,000 rows (batched) | **11.4** / 23.3 | **4.204** / 5.336 | 164.6 / **52.0** |
| Read 100,000 rows | 27.4 / **7.5** | **27.949** / 32.128 | 176.9 / **46.0** |
| `UpsertTyped` (10,000 into 100,000) | **4.6** / 4.7 | 0.086 / **0.006** | 184.6 / **64.0** |
| `GROUP BY` over 2,000,000 rows | 7.9 / **7.7** | 0.039 / **0.029** | 165.8 / **61.7** |
| Cold start to first row (whole process) | 330.9 / **17.2** | n/a | 117.5 / **24.1** |

Prefer `bulk_insert_typed` / `upsert_typed` over the `Map`-based overloads for high-volume ingestion (>1,000 rows) to avoid per-row map allocation overhead. Run the self-contained workspace benchmark anytime with `blood run --release sample_benchmarks.main`.

---

## Transaction and recovery behaviour

- Send transaction boundaries as individual commands. Direct and prepared commits probe the session for an aborted transaction, including over Quack. On failure, roll back before reusing the session.
- Writable local DuckLake opens share an in-process host keyed by the canonical metadata path. Keep attachment options consistent. When a writable secondary is already attached, use the owning host to access it. An independent writable open is rejected until that host closes. The host closes when the last connection or duplicate closes. Readers use independent hosts. The registry is a small POSIX C source compiled by Blood on Linux and macOS.
- Use `open_ducklake_with_initializer` with trusted setup statements to create temporary secrets before attachment. Writable secondary catalogs inherit the DuckLake version. Historical and read-only catalogs cannot select a writer version.
- Match archived roots by their primary key or a declared unique index. Use `with_match_mode(.ExternallyEnforced)` only when another system enforces uniqueness. The provider still checks selected rows and archived data for duplicate and NULL keys. Children default to their primary key. Use `with_child_match(child_name, columns)` for a stable child identity independent of a generated ID. Use `with_key_part` and `with_link_part` for additional components in declared order. Use the stored key types for correction, restore and deletion. Lossy key conversions are rejected. Pass composite keys as ordered `DuckDbValue.Struct` values to restore, scope and deletion operations.
- When hot and cold keys overlap, `archive_tier` compares the root and all declared children in both directions. It clears a verified identical replay from the hot tables in the publication transaction. Missing or changed descendants cause a conflict. `get_archive_detached_descendants_page(ctx, cfg, child_index, limit, offset)` returns unseen child keys with an archived parent and no live parent, ordered by child identity.
- Use `restore_archive_partition(ctx, cfg, scope)` or `plan_archive_partition_retention(ctx, cfg, cutoff, scope)` with one or more `TierPartitionValue { alias, value }` entries. Supply declared partition aliases and exact values. All entries must match. Retention also applies the exclusive cutoff. Pass the resulting plan to `publish_archive_retention`. Year values are integers, month and day strings use `YYYY-MM` and `YYYY-MM-DD`, and identity values use the source column's type. Query pruning skips noncanonical date bounds.
- Ordinary archive runs process dates from the last cutoff up to the new exclusive cutoff. Even empty runs advance the watermark. Repeated or earlier cutoffs leave late arrivals hot. Use `bootstrap_archive_tier` for the initial aligned range and `reconcile_archive_tier` to publish late arrivals. Scope corrections with `with_scope_keys`. Approving a replacement with `allowing_overwrite()` requires an unchanged lifecycle date. Reconciliation moves the matching hot rows and their children into the same publication.
- Declare direct children with `including(child)`. For deeper graphs use `including_under(parent_name, child)` after declaring the parent. Each link uses the immediate parent's columns. Match each level by stable keys when corrections can replace generated IDs. Archive publication checks declared unique indexes on roots and descendants across the whole generation.
- Every root sharing a child must declare the same child name, physical table and scope column. Give the bindings the same child view name for automatic assembly. Use `refresh_shared_child_tiered_view` to create a separate combined view over individually named bindings. The combined view follows each root's publications, including restore and retention. Use `get_archive_conflicts_page(ctx, cfg, limit, offset)` for key-ordered diagnostics. Restores reject conflicts within the selected rows and leave other pending corrections intact.
- **Upgrading archives from v2.3.0** — The old contract omitted physical mappings and ownership. Stop archive writers, verify the original binding and back up the database and archive. Call `upgrade_archive_contract(ctx, cfg)` once per existing root with children, an explicit schema or a custom table name. Use the verified original configuration. The operation checks the old publication and validates the graph before updating the contract, ledger and views together. Keep the returned recovery checkpoint, refresh combined views after upgrading every participant, and regenerate pending maintenance plans. Conventional root-only archives with no explicit schema require no contract upgrade.
- Keep a trusted copy of `capture_archive_recovery_checkpoint` after each publication. To restore lost control metadata, call `plan_archive_recovery` and then `apply_archive_recovery`. Application rechecks the current publication, contract, location, cutoff and complete file catalogue inside a transaction. Verification reads Parquet contents to check SHA-256 and metadata for row counts. Budget for the extra object-store reads.
- When upgrading from v2.2.0, capture new checkpoints. Their location and file identities are now `location_hash` and `ArchiveFileEvidence.path_hash`. Original paths remain in the local control catalogue. Archive failure events report the error category. Treat the original error returned to the caller as sensitive. If a legacy generation fails key validation, preserve the original files and review them before attempting a repair.
- Use `inspect_archive_generations` to identify active, superseded, changed and unpublished generations. Cleanup excludes unregistered and changed files on local disk and remote stores. An unpublished generation may still have an active writer. `compact_archive` accepts an `ArchiveWriter` with compression and row-group settings. Use `plan_archive_column` and `apply_archive_column` to review a nullable root-column addition before rewriting the generation.

### Archive changes since v2.4.0

- Reopen each writer with `ensure_tiered_stores_created` to bind its views to the published file list. Refresh any additional shared aliases after all participants have reopened. A missing active catalogue requires recovery from a trusted checkpoint. Adding files to a generation does not publish them. Unlisted or changed files still block maintenance.
- Map every physical column on roots and descendants. Publication checks column names and types against the live tables before deleting hot rows. Run archive operations outside caller transactions. `as_read_only_view()` requires an existing owner registration and disallows maintenance. Give each root and unrelated child a distinct view name.
- Newly written Parquet files preserve typed partition values. Identity partitions read from the payload, which distinguishes the string `"NULL"` from SQL NULL. The provider cannot reconstruct values already lost in older archives. Review the original source before rewriting ambiguous legacy partitions.
- Declare each source property once. Calendar transforms need a date or timestamp, and a calendar layout must include the lifecycle column. Identity-only layouts that omit the lifecycle column get a physical lifecycle bucket based on the configured granularity. Nonempty descendant files inherit the root layout. If a partition name collides with a child property, the directory key gains a `__root_` prefix. Existing flat child files remain readable. The next publication, including explicit compaction, writes the new layout.
- `inspect_archive_storage(ctx, cfg, false)` checks listing and attempts a bounded read when files exist. Pass `true` to probe local write and deletion using a disposable Parquet file. Remote write and deletion stay `Untested` because DuckDB has no portable remote delete operation. Interrupted remote publications carry a generation marker. Missing or invalid evidence produces `Unknown`. Neither unknown nor unpublished generations qualify for cleanup.

### Upgrading from v2.5.0

- Reopen each original writer before registering aliases or read-only contexts. Each hot table has a single root or compatible child binding. A reader must name the registered views. If a view has been replaced outside the provider, reopen the writer to rebuild it. Registered root and exclusive child aliases follow each publication. Adding a participant to a shared view preserves existing participants and column order.
- For an archive with computed columns, review the original model and live generation expressions, then call `upgrade_archive_contract(ctx, cfg)` with that model and save the returned checkpoint. Restore compares recomputed values with the archive before replacing cold rows. Other v2.5.0 contracts keep their fingerprints.
- Day and month cutoffs round down to the start of the period. Inspect `drop_before_cutoff` and `rows_to_drop` on the retention plan. The bootstrap lower bound must start on a period boundary and precede the aligned upper bound. Repeating the same initial publication is a no-op. Older publications without a recorded bootstrap window cannot be bootstrapped again. Use reconciliation for late arrivals.
- The writer verifies the staged file list again before committing. Keep published objects immutable. Storage systems can still change objects independently of the DuckDB transaction. Calendar pruning skips time-zone-aware timestamp buckets because a reader may use a different time zone.
- Direct bulk inserts now run in a transaction even with retries disabled. With a caller-owned transaction, the caller remains responsible for rollback after an error.

### Provider APIs

- On an alternate-key upsert, omit non-target `AutoIncrement` and `DefaultSql` columns from the typed writer. DuckDB generates these on insert and keeps the stored values on a match. Map upserts read back these columns and matched Hi-Lo keys. Use `upsert_typed_returning` to request the equivalent typed results. A failed provider-owned operation leaves the caller's generated keys unchanged.
- With `.LogicalKeyMerge`, each explicit NULL conflict key, including a partially NULL composite, inserts a separate row. The map keeps the supplied store-generated key unchanged for those rows. Typed read-back returns NULLs at the corresponding positions. Choose `.StrictLogicalKeyMerge` to reject NULLs. A missing conflict field in a map is always an error.
- Upsert batches respect the 100,000-cell budget even with an explicit row limit. Bulk sequence reservations follow the database column default. New sequences are created in the table schema.
- Map bulk inserts evaluate SQL defaults for absent or NULL primary keys and retain supplied keys. For native UUID or converted keys use `bulk_insert_typed_with_default_key` with a missing-key predicate, assignment callback and row writer. The integer `bulk_insert_typed_with_keys` API uses zero as its missing-key sentinel.
- Tracked inserts run parent-first and deletes child-first for declared physical foreign keys. Cyclic row dependencies fail before writes. Supply the actual foreign-key values. DuckDB can still reject deleting a referenced parent in the same transaction as its children. The provider preserves transaction boundaries and propagates that error.

- `QuackClient.open_with_models` exposes a borrowed remote `context()` for queries, tracked writes and set-based operations. Use `QuackClient.bulk_insert` and `QuackClient.upsert` for remote batches. Typed transfers require a matching attached schema and no sequence defaults or active transaction. The fallback writes bounded batches on the server session. `diagnostics()` queries that session.
- `QuackClient.bulk_insert_with_keys` returns keys in input order. Omit the key column or use NULL in individual rows for the server default. Explicit keys are preserved. Sequence defaults are reserved on the server in batches. Explicit keys and other defaults use per-row `RETURNING`. Opt in with `QuackClientOptions.with_retry_on_failure` to retry bulk write conflicts after confirmed rollback. Ambiguous commits are never replayed.
- Tracked saves join an active native or Quack transaction. Commit or roll back that transaction explicitly. After rolling back a successful save, discard or reload the affected tracked entries before reusing them.
- With retries enabled, typed writes stage input once and replay only SQL on a write conflict. Caller-owned transactions retain commit and rollback responsibility. `upsert_typed_returning` returns the requested columns in input order, including repeated conflict keys.
- `execute_split_query` takes an ordered, optionally paged root marked with `as_split_query()`, its projected key name and one or more `SplitCollection` queries. It materializes the page and binds its keys in a separate command per collection. Child `limit` and `offset` apply per parent and require explicit ordering. Include a unique tie-breaker for predictable paging. Use `execute_split_query_global` for the previous query-wide child limit and offset. Use `execute_update_from` with qualified `qcol` expressions for joined updates.
- `plan_struct_column` builds a physical column from ordered leaf paths for DDL and migrations. Scaffolding emits nested Blood types with `to_value()` and `from_value()` methods. Unsupported leaves use `DuckDbValue` to preserve their data.
- Use `SetAssignment.struct_field("payload", ["location", "x"], param(.Int32(value)))?` with `execute_update` to preserve sibling fields. A dotted column name still refers to one identifier. Updating a field on a NULL parent materialises the parent with NULL siblings.
- Use `ColumnDef.with_computed_sql` with a trusted SQL expression for generated DDL. `as_computed()` alone marks an existing column for readback. Tracked updates refresh generated values in the same transaction. Migrations that add computed columns require a rebuild.
- Native storage pins accept `vMAJOR.MINOR.PATCH` or `latest` and must agree with the connection string. Choose catalog versions independently with `with_ducklake_version`.

## Compatibility & Limitations

- **DuckDB 1.5.6 vs 2.0.x:** `EngineCapabilities` detects the loaded `libduckdb` version at runtime (`duckdb_library_version()`). DuckDB 2.0-only C API symbols (`duckdb_create_timestamp_tz_ns`) are resolved dynamically via `dlsym`, so binaries link and run cleanly on both DuckDB 1.5.6 and DuckDB 2.0.x.
- **WAL recovery on DuckDB 2.0.0 and 2.0.1** — [duckdb/duckdb#30811](https://github.com/duckdb/duckdb/issues/30811) can lose committed updates to nullable text and binary columns on replay. The driver disables DICT_FSST compression after opening a database on these two releases, including cached opens. This affects new checkpoints and can increase storage use. It cannot repair existing compressed segments or restore previously lost data.
- **Concurrent writers** — Connections to the same database can update different rows concurrently. Competing writes to the same row can abort a transaction. Roll it back and retry the whole operation.
- **Historical DuckLake catalogs** — Use `with_automatic_migration()` for an intentional upgrade. When relocating a local catalog, supply the new data directory and opt in with `with_data_path_override()`.
- **Archive recovery** — If Parquet generations survive but the control record is missing, initialization and cleanup planning fail. Restore the control metadata with a verified checkpoint before continuing. Use `add_nullable_archive_column` with a simple type name to evolve the hot table and publish a new cold generation together.
- **Upgrading to 2.2.0** — Recapture recovery checkpoints and regenerate pending cleanup and retention plans. These now carry file and publication evidence. Use the default reconciliation options to pick up the new writer settings.
- **Upgrading to 2.1.0** — Regenerate pending retention plans because fingerprints now include the archive URI. Cleanup revalidation compares the exact inventory and requires `std.sys.Fs`. If you construct `DuckLakeOptions` directly, set the new `override_data_path` field to `false` for the previous behavior.
- **DuckLake profile:** Does not physically enforce PK/FK/UNIQUE/CHECK/INDEX constraints and does not support sequences, `RETURNING`, `ensure_deleted`, or tiered storage; use `HiLoAllocator` for client-side integer keys.
- **Migrations scripts:** `--idempotent` SQL scripts are explicitly rejected because DuckDB does not provide procedural `IF` blocks; use `ctx.migrate(...)` for idempotent upgrades.
- **Experimental Quack profile** — `start_quack_server` starts a real loopback-only server with the installed Quack extension. Its plaintext listener rejects external hosts even when `allow_other_hostname` is set. Use `QuackClient.open(server.client_options("remote"))?` for a stateful session. Close clients before calling `server.stop()?`. Startup and shutdown now require the DuckDB runtime and can fail.

---

## Verification & Testing

CI runs the workspace tests against DuckDB 1.5.6 and 2.0.1 on macOS and Linux. The default suite includes WAL replay, competing transactions, encrypted migrations, tiered queries and local file-backed storage tests.

```sh
blood check --all-errors
blood test --show-output
blood test --asan
blood lint
blood build blood_duckdb_cli.main -o target/blood_duckdb_cli
blood build blood_ext --emit cdylib -o target/libblood_ext.dylib
```

### Integration tests

Use the DuckDB CLI matching the linked library. Set `DUCKDB_CLI` if the executable is outside PATH.
CI runs each command below normally and again with `--asan`. The service containers run only on the Linux jobs.

```sh
duckdb -c "INSTALL spatial; INSTALL ducklake; INSTALL quack; INSTALL icu;"
scripts/run-integration.sh quack   # live loopback server, transactions and generated keys
scripts/run-integration.sh legacy  # upgrade a fresh copy of a DuckLake v0.3 catalog
scripts/test-consumer.sh           # migrate, scaffold, compile and run a separate application

# Docker, Python 3 and the Azure CLI (az) are required for the complete matrix.
duckdb -c "INSTALL httpfs; INSTALL postgres; INSTALL azure;"
scripts/test-minio.sh distributed # PostgreSQL metadata, six HiLo writers, tracked inserts and four migrators
scripts/test-minio.sh             # S3 paths
scripts/test-minio.sh gcs         # GCS paths against the same S3-compatible service
scripts/test-azurite.sh           # Azure Blob paths
```

The Docker scripts use disposable credentials and random loopback ports. MinIO uses
[the PGSTY images pinned by DuckDB.EFCoreProvider](https://github.com/skuirrels/DuckDB.EFCoreProvider/blob/main/test/tiered-storage-s3.compose.yml).
Storage tests inject failures during archiving, restore, schema evolution and retention publication.
They reopen the database, verify old generations, retry operations and check shared child rows.
The MinIO client and Azure CLI independently check the uploaded Parquet objects.

Linux Azure runs under AddressSanitizer use [one LeakSanitizer suppression](integration/azure.lsan)
for `curl_share_init` in DuckDB's Azure extension. Both tested versions report a leaked
curl share handle. A standalone DuckDB 2.0.1 C program that writes and reads one Parquet
file reproduces it after disconnect and close, even with `azure_context_caching=false`.
Run `scripts/test-azurite.sh --asan` on Linux without `LSAN_OPTIONS` to recheck it.
All other jobs and storage protocols run without this exception.

### Optional live cloud tests

On the CI workflow's **Run workflow** screen, select `main` and a cloud target.
The default is `none`. Pull requests run with disposable services only. For local runs, export the
same variables and secrets, then run `scripts/test-cloud.sh s3`, `gcs` or `azure` with the chosen target.

| Target | Repository variables | Actions secrets |
| --- | --- | --- |
| AWS S3 | `DUCKDB_AWS_S3_TEST_BUCKET`, `DUCKDB_AWS_S3_TEST_REGION` | `DUCKDB_AWS_S3_TEST_KEY`, `DUCKDB_AWS_S3_TEST_SECRET`, optional `DUCKDB_AWS_S3_TEST_SESSION_TOKEN` |
| Google Cloud Storage | `DUCKDB_GCS_TEST_BUCKET` | HMAC credentials `DUCKDB_GCS_TEST_KEY`, `DUCKDB_GCS_TEST_SECRET` |
| Azure Blob | `DUCKDB_AZURE_TEST_CONTAINER` | `DUCKDB_AZURE_TEST_CONNECTION_STRING` |

Use a dedicated bucket or container with read, write and list access. Each invocation writes to
`blood-integration/<random-id>/` and leaves the objects available for inspection. Configure an
expiration rule for this prefix to bound storage costs.

---

## License

[MIT](LICENSE)
