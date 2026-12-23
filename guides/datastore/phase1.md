---
title: "Phase 1: Scaffold & Verify dataStore"
grand_parent: "Guides"
parent: "dataStore Refactor"
nav_order: 2
---

# Phase 1: Scaffold & Verify `byandell/dataStore`

Phase 1 extracts the generic storage, multi-process LRU disk cache, FST row-index sidecar, and boot prewarming engine (Layer 1) from `byandell-sysgen/FounderData` into a standalone, domain-agnostic R package at `/Users/brianyandell/Documents/GitHub/dataStore` (target remote: `https://github.com/byandell/dataStore`).

---

## 1. Package Structure & Dependencies

- **Location**: `/Users/brianyandell/Documents/GitHub/dataStore`
- **Dependencies (`DESCRIPTION`)**:
  - `Imports`: `data.table`, `filelock`, `fst`, `paws.storage` (all CRAN; **zero** `foundr`, Shiny, or GitHub `Remotes:` dependencies).
  - `Suggests`: `dplyr`, `future`, `future.apply`, `promises`, `testthat (>= 3.0.0)`, `withr`.
- **Governance & Exclusions**:
  - Created `AGENTS.md` (25 lines, CRAFT framework via `agents-craft` skill) and excluded it in `.Rbuildignore`.

---

## 2. Generalized Public API (`NAMESPACE`)

| Module | Exported Functions | Key Generalizations vs. `FounderData` |
|---|---|---|
| `R/config.R` | `datastore_config()`, `datastore_config_refresh()`, `print.datastore_config()` | Parameterized `env_prefix` (default `getOption("dataStore.env_prefix", "DATASTORE")`), allowing downstream apps to use `DATASTORE_*`, `FOUNDER_*`, or `QTLAPP_*` seamlessly; cached per prefix in `.datastore_cfg_env`. |
| `R/s3_io.R` | `s3_head()`, `s3_get_to_path()`, `s3_list()` | Accepts explicit `cfg = datastore_config()`; per-PID `paws.storage::s3()` client memoization safe for `future::multisession` workers; atomic `.part.<pid>` rename with retry backoff. |
| `R/s3_cache.R` | `cache_path_for_key()`, `cache_get()`, `cache_put()`, `cache_touch()`, `cache_pin()` | Generic index/lock filenames `.datastore_cache_index.{rds,lock}`; `filelock`-guarded multi-process LRU eviction with pinning. |
| `R/data_source.R` | `as_rel_key()`, `local_path()`, `data_exists()`, `resolve_data_path()` | Accepts explicit `cfg = datastore_config()`; rejects `..` path traversal; skips `cache_touch()` in `etag_check_mode = "never"` to eliminate lock contention. |
| `R/fst_rows.R` | `create_fst_rows_index()`, `read_fst_rows()` | Renamed from `read_fst_traits()`; `create_fst_rows_index()` takes explicit `key_col`; `read_fst_rows()` auto-detects `key_col` from `*_rows.fst` when `key_col = NULL` and coalesces adjacent contiguous row ranges. |
| `R/prewarm.R` | `prewarm_on_boot()` | Parameterized `pinned_keys`, `sidecar_prefix`, `sidecar_pattern = "_rows\\.fst$"`, and optional `subset_filter` callback (no hardcoded Founder filenames). |

---

## 3. Empirical Verification

Executed offline via `Rscript`:

```r
devtools::document("/Users/brianyandell/Documents/GitHub/dataStore")
devtools::test("/Users/brianyandell/Documents/GitHub/dataStore")
devtools::check("/Users/brianyandell/Documents/GitHub/dataStore", quiet = FALSE)
```

### Results

- **`devtools::document()`**: Generated `NAMESPACE` and `man/*.Rd` with 0 warnings.
- **`devtools::test()`** (`tests/testthat/test-datastore.R`): **`[ FAIL 0 | WARN 0 | SKIP 0 | PASS 74 ]`** — covering default and custom `env_prefix` (`FOUNDER_*`), invalid enum validation, secret-safe logging, local backend + path traversal rejection, `filelock` cache persistence + pinning + LRU eviction, `create_fst_rows_index()` + `read_fst_rows()` parity vs. `dplyr::filter()`, `prewarm_on_boot()` no-op behavior, and S3 key/ETag helpers.
- **`devtools::check()` (`--no-manual --as-cran`)**: **`0 errors ✔ | 0 warnings ✔ | 0 notes ✔`** (R 4.6.0, aarch64-apple-darwin23).

---

## 4. Next Steps

- **Manual GitHub init (when ready)**: Initialize git in `/Users/brianyandell/Documents/GitHub/dataStore`, create `https://github.com/byandell/dataStore`, commit, and push (or hold until Phase 3 is verified locally via `devtools::install("/Users/brianyandell/Documents/GitHub/dataStore")`).
- **Phase 3**: Relocate Founder-specific Layer 2 (`foundrStore()`, `foundr_build_fst_store()`, `get_trait_*()`, `get_timetraits()`, `inst/scripts/prepare_foundr_fst.R`) into `byandell-sysgen/foundr` importing `dataStore`, and update `foundrShiny` and `FounderCalciumStudy`.
- **Phase 4**: Update `FounderTools` (`suite/`, `storage/`, `deploy/`, `roadmap/`, `AGENTS.md`, `FounderTools.code-workspace`) and `AttieLabData` references, and run `scripts/check_links.py`.
