# DuckDB.BloodProvider

Full-stack **DuckDB** bindings, columnar driver, and analytical ORM provider for the **Blood Programming Language**, replicating the functionality of `Skuirrels.DuckDB.NET` and `skuirrels/DuckDB.EFCoreProvider`.

Built with Blood's `linear` resource handles, `extern service` FFI boundaries, zero-boxing columnar `VectorDataReader`, and effect-driven architecture.

## Architecture & Packages

| Layer | Package | Purpose | Status |
|---|---|---|---|
| **Layer 1** | [`pkg/duckdb/sys`](pkg/duckdb/sys) | Raw `extern service DuckDbApi` C bindings & `@repr(C)` ABI structs for `duckdb.h` + Apache Arrow C Data Interface | Implemented & ABI-verified |
| **Layer 2** | [`pkg/duckdb/driver`](pkg/duckdb/driver) | Safe idiomatic Blood driver (`Skuirrels.DuckDB.NET` parity): `InstanceCache`, `linear` `Connection`/`Transaction`/`PreparedStatement`/`Appender`, columnar `VectorDataReader`, Apache Arrow C Data Interface (`ArrowStream` + `ArrowAppender`), Scalar/Table/Aggregate UDFs, and `ExtensionKit` (`cdylib`) | Phases 0–3 complete & ASan-verified |
| **Sample Ext** | [`samples/blood-extension`](samples/blood-extension) | Loadable native DuckDB C-ABI extension (`cdylib`) authored in Blood via `ExtensionKit` | Built & verified |
| **Layer 3** | [`pkg/duckdb/provider`](pkg/duckdb/provider) | Analytical ORM & query engine (`DuckDB.EFCoreProvider` parity): `EngineCapabilities` (1.5/2.0), `DbDiagnostics`/`KeyVault`/`TierFailureHook` services, `StoreTypeInspector`, `EntityMeta` + file sources (`FromParquet`/`FromCsv`/`FromJsonFile`), typed fluent `QueryBuilder` + SQL compiler (`ASOF JOIN`, `QUALIFY`, `ROLLUP`/`CUBE`/`GROUPING SETS`, `STRUCT`/`LIST`/`MAP`/`JSON`, case-insensitive search/compare rules), non-executing `CommandPlan`, streaming `DynamicQueryResult`, `EnsureCreated`, `ChangeTracker` + `SaveChanges` (Dual-Role FK planner, optimistic concurrency, opt-in atomic write batching, `ExecuteUpdate`/`ExecuteDelete`), `HiLoAllocator`, write-conflict retry, `BulkInsert` (`Appender` + key reservation), staged `Upsert`/`MERGE`, `ExportToParquet`, Migrations engine (history, `KeyedInsert`/`ConditionalUpdate` locks, 1.5/2.0 DDL, opt-in `RebuildTable`, plain SQL scripts), database-first scaffolding, **Encrypted DuckDB** (AES-256-GCM, `KeyVault`, volatile-zeroized secrets, SHA-256 fingerprint guard, redaction), **DuckLake** (local/secret attach, time-travel, commit metadata, typed maintenance), **Tiered Storage** (Hot DuckDB + Cold Hive-partitioned Parquet, BLAKE3 contract marker, archive/bootstrap/reconcile/restore/retention/recovery), and **Experimental Quack** (server guard, `quack_query_by_name`, literal `CommandPlan` replay, diagnostics) | All Phases (0–7) complete & ASan-verified |
| **Spatial** | [`pkg/duckdb/spatial`](pkg/duckdb/spatial) | OGC Simple Features `Geometry` ADT + WKT/EWKT & ISO/EWKB codecs, `spatial` extension auto-load, `GEOMETRY` column helpers, and 35+ DuckDB `ST_*` query & aggregate translators | Phase 6 complete & ASan-verified |
| **CLI Tool** | [`tools/blood_duckdb_cli`](tools/blood_duckdb_cli) | Standalone CLI (`inspect`, `scaffold`, `migrations status`, `migrations script`) for database-first `.blood` model generation & migration inspection | Phase 6 complete & verified |

## Quick Start

Requires `blood` (`0.0.28+`) and `libduckdb` (e.g. `brew install duckdb` on macOS).

```sh
blood check
blood test --show-output
blood test --asan
blood lint
```

## License

MIT
