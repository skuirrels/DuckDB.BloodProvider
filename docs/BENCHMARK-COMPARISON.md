# Cross-Provider Benchmark: `DuckDB.BloodProvider` v2.0.0 vs `DuckDB.EFCoreProvider`

Measured on **Apple M4 Pro** (24 GB RAM, macOS 27.2.1), comparing **`DuckDB.BloodProvider` v2.0.0** (Blood `0.0.28`, release build) against **`DuckDB.EFCoreProvider`** (.NET 11, EF Core 11.0.1, `Skuirrels.DuckDB.NET.Data.Full` `1.5.8`) across **both DuckDB 1.5.6 and DuckDB 2.0.1**.

Both harnesses insert, update, upsert, and query identical 100,000-row tables and verify identical DuckDB row-count and `sum(hash(...))` checksums before timing.

## Summary

- **DuckDB 1.5.6 and 2.0.1 from one binary:** Dynamic `dlsym` resolution for 2.0-only symbols (`duckdb_create_timestamp_tz_ns`) allows `DuckDB.BloodProvider` `2.0.0` to run cleanly on both DuckDB `1.5.6` and `2.0.1`.
- **Zero-Map `BulkInsertTyped` & `UpsertTyped`:** Eliminating per-row `Map` construction makes `BulkInsert` + struct construction **1.56×–1.68× faster** than EF Core with **3× less allocated memory** (3.82 MiB vs 11.45 MiB) and **2.8× lower peak RSS** (64–70 MiB vs 181–198 MiB).
- **Reads & Cold Starts:** BloodProvider is **2.6×–3.7× faster** on bulk/filtered reads and **13.9×–19.3× faster** on whole-process cold start, with **60–80% lower peak RSS** across every workload.
- **Batched Updates:** `DuckDB.EFCoreProvider` remains ~2× faster on `Update 1,000 rows, batched` (`save_update_batched`).

## Results on DuckDB 1.5.6

Medians across 30 samples (3 rounds × 10 samples; cold start: 20 launches); lower is better. Each cell shows `DuckDB.EFCoreProvider` / `DuckDB.BloodProvider`.

| Workload | Time (ms) | Allocated (MiB) | Peak RSS (MiB) |
|---|---:|---:|---:|
| Idle, database open | n/a | n/a | 113.9 / **23.8** |
| `BulkInsert`, 100,000 rows | 21.2 / **21.1** | 0.010 / **0.001** | 167.0 / **64.3** |
| `BulkInsert` + building 100,000 rows | 35.5 / **22.8** | 11.445 / **3.815** | 181.0 / **64.2** |
| Insert 1,000 rows, unbatched | 46.8 / **46.6** | 7.444 / **4.181** | 147.0 / **35.5** |
| Insert 1,000 rows, batched | 9.5 / **5.7** | 5.047 / **3.455** | 153.6 / **36.6** |
| Update 1,000 rows, unbatched | 54.6 / **53.7** | 6.529 / **5.299** | 153.7 / **39.2** |
| Update 1,000 rows, batched | **11.4** / 23.3 | **4.204** / 5.336 | 164.6 / **52.0** |
| Read 100,000 rows | 27.4 / **7.5** | **27.949** / 32.128 | 176.9 / **46.0** |
| Filtered read, 25,000 rows | 6.9 / **2.6** | **6.995** / 8.036 | 164.8 / **39.7** |
| Single-row lookup (200/sample) | 0.093 / **0.070** | 0.009 / **0.004** | 143.8 / **39.9** |
| `Upsert`, 10,000 into 100,000 rows | **4.6** / 4.7 | 0.086 / **0.006** | 184.6 / **64.0** |
| `GROUP BY` over 2,000,000 rows | 7.9 / **7.7** | 0.039 / **0.029** | 165.8 / **61.7** |
| Cold start to first row, whole process | 330.9 / **17.2** | n/a | 117.5 / **24.1** |

## Results on DuckDB 2.0.1

Medians across 30 samples (cold start: 20 launches); lower is better. Each cell shows `DuckDB.EFCoreProvider` / `DuckDB.BloodProvider`.

| Workload | Time (ms) | Allocated (MiB) | Peak RSS (MiB) |
|---|---:|---:|---:|
| Idle, database open | n/a | n/a | 119.3 / **31.2** |
| `BulkInsert`, 100,000 rows | 22.5 / **22.0** | 0.010 / **0.001** | 177.3 / **70.0** |
| `BulkInsert` + building 100,000 rows | 38.6 / **23.0** | 11.445 / **3.815** | 197.6 / **70.2** |
| Insert 1,000 rows, unbatched | 108.5 / **106.9** | 7.444 / **4.181** | 151.0 / **45.1** |
| Insert 1,000 rows, batched | 17.5 / **11.8** | 5.047 / **3.455** | 156.3 / **44.1** |
| Update 1,000 rows, unbatched | **160.8** / 176.4 | 6.529 / **5.299** | 155.9 / **48.9** |
| Update 1,000 rows, batched | **22.8** / 57.1 | **4.204** / 5.336 | 162.9 / **57.5** |
| Read 100,000 rows | 30.1 / **8.1** | **27.949** / 32.128 | 186.5 / **55.9** |
| Filtered read, 25,000 rows | 7.0 / **2.7** | **6.995** / 8.036 | 175.6 / **49.5** |
| Single-row lookup (200/sample) | 0.247 / **0.224** | 0.009 / **0.004** | 152.9 / **49.3** |
| `Upsert`, 10,000 into 100,000 rows | 6.1 / **5.7** | 0.086 / **0.006** | 178.1 / **70.0** |
| `GROUP BY` over 2,000,000 rows | 9.3 / **9.3** | 0.039 / **0.029** | 165.9 / **65.4** |
| Cold start to first row, whole process | 339.0 / **24.4** | n/a | 122.8 / **29.7** |

## Methodology

- Each workload ran in its own fresh process across 3 rounds in alternating lane order (`ef`, `blood`, `ef-shipped`, `blood-156`) with a 2-second warm-up (at least 3 iterations) followed by 10 timed samples per round (30 samples total per workload; 20 launches for cold start).
- Both providers used 1 DuckDB thread (`threads = 1`) and a file-backed DuckDB database reset with `CHECKPOINT` outside timed sections.
- Allocations record managed .NET (`GC.GetTotalAllocatedBytes(precise: true)`) or Blood heap (`std.perf.heap_bytes()`) bytes per operation; Peak RSS was captured from `/usr/bin/time -l` (`maximum resident set size`).
