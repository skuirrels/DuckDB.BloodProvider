# DuckDB.BloodProvider

Full-stack **DuckDB** bindings, columnar driver, and analytical ORM provider for the **Blood Programming Language**, replicating the functionality of `Skuirrels.DuckDB.NET` and `skuirrels/DuckDB.EFCoreProvider`.

Built with Blood's `linear` resource handles, `extern service` FFI boundaries, zero-boxing columnar `VectorDataReader`, and effect-driven architecture.

## Architecture & Packages

| Layer | Package | Purpose | Status |
|---|---|---|---|
| **Layer 1** | [`pkg/duckdb/sys`](pkg/duckdb/sys) | Raw `extern service DuckDbApi` C bindings & `@repr(C)` ABI structs for `duckdb.h` + Apache Arrow C Data Interface | Implemented & ABI-verified |
| **Layer 2** | [`pkg/duckdb/driver`](pkg/duckdb/driver) | Safe idiomatic Blood driver (`Skuirrels.DuckDB.NET` parity): `InstanceCache`, `linear` `Connection`/`Transaction`/`PreparedStatement`/`Appender`, columnar `VectorDataReader`, Apache Arrow C Data Interface (`ArrowStream` + `ArrowAppender`), Scalar/Table/Aggregate UDFs, and `ExtensionKit` (`cdylib`) | Phases 0–3 complete & ASan-verified |
| **Sample Ext** | [`samples/blood-extension`](samples/blood-extension) | Loadable native DuckDB C-ABI extension (`cdylib`) authored in Blood via `ExtensionKit` | Built & verified |
| **Layer 3** | `pkg/duckdb/provider` *(upcoming)* | Analytical ORM & enterprise profiles (`DuckDB.EFCoreProvider` parity): typed Query AST + SQL compiler, `ASOF`/`QUALIFY`/`ROLLUP`/`CUBE`/`GROUPING SETS`, `CommandPlan`, `ChangeTracker`, write batching, `BulkInsert`/`Upsert`, DuckLake, Encryption at Rest, Tiered Storage, Migrations, Scaffolding, Spatial, Quack | Planned (Phases 4–7) |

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
