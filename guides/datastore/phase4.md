---
title: "Phase 4: Upgrade AttieLab-QTL-Viewer"
grand_parent: "Guides"
parent: "dataStore Refactor"
nav_order: 5
---

# Phase 4: Upgrade `AttieLab-QTL-Viewer` (`qtlApp`) to Use `byandell/dataStore`

As verified in [Prompt, Verification & Plan](plan.md#b-provenance-from-attielab-qtl-viewer-deployment), `byandell/dataStore` originated from the S3/cache/FST storage modules in [`AttieLab-Systems-Genetics/AttieLab-QTL-Viewer`](https://github.com/AttieLab-Systems-Genetics/AttieLab-QTL-Viewer) (`qtlApp`), upgraded with a `data.frame`-based cache index, stricter env-var validation, and 74 unit tests (`0 errors | 0 warnings | 0 notes`).

Phase 4 closes the loop by refactoring `AttieLab-QTL-Viewer` (and its companion deployment repo `AttieLab-QTL-Viewer-deployment`) to depend on [`byandell/dataStore`](https://github.com/byandell/dataStore), removing duplicated S3/cache/FST infrastructure while preserving **100% backward compatibility** with existing `QTLAPP_*` environment variables, `file_index.csv` paths, v4 fast-path prewarming, and correlation-matrix warmup.

- [0. Benefits of Upgrade](#0benefits-of-upgrade)
- [1. Coordination & Prerequisites](#1-coordination--prerequisites)
- [2. Empirical Compatibility Shims (Zero Breaking Changes)](#2-empirical-compatibility-shims-zero-breaking-changes)
- [3. File-by-File Refactoring Plan (`AttieLab-QTL-Viewer`)](#3-file-by-file-refactoring-plan-attielab-qtl-viewer)
- [4. Deployment Repo Updates (`AttieLab-QTL-Viewer-deployment`)](#4-deployment-repo-updates-attielab-qtl-viewer-deployment)
- [5. Verification Plan](#5-verification-plan)
- [6. Execution Log](#6-execution-log)

---

## 0Benefits of Upgrade

- **Reduced code to maintain in `qtlApp`**: Removes `R/s3_io.R` and `R/s3_cache.R` entirely and shrinks `R/config.R`, `R/data_source.R`, `R/fst_rows.R`, and `R/prewarm.R` to thin `qtlApp`-specific wrappers—offloading low-level S3 I/O, multi-process `filelock` caching, LRU eviction, ETag checking, and FST row-index generation to `byandell/dataStore`.
- **Upgraded cache, validation & safety**: Replaces `qtlApp`'s list-based `.qtl_cache_index.rds` with `dataStore`'s `data.frame`-based `.datastore_cache_index.{rds,lock}` (atomic `.part.<pid>` downloads, retry backoff, and pinning), adds stricter env-var validation and `..` path-traversal rejection, and removes top-level `library(fst)` / `library(data.table)` side effects in `R/fst_rows.R`.
- **Cleaner `qtlApp` dependencies**: Drops direct `paws.storage` and `filelock` imports from `qtlApp/DESCRIPTION`, keeping `qtlApp` focused on QTL visualization and analysis.
- **Shared, unit-tested storage layer across Attie Lab apps**: Backed by `byandell/dataStore`'s 74 offline `testthat` tests (`0 errors | 0 warnings | 0 notes`); future bug fixes and performance improvements benefit both `AttieLab-QTL-Viewer` and the Founder suite (`foundr` / `foundrShiny`) from one maintained package.
- **Zero disruption to existing deployments**: Keeps all `QTLAPP_*` Posit Connect / Docker **Vars**, `MINIVIEWER_DATA_ROOT` fallback, legacy `file_index.csv` paths, v4 fast-path prewarm skip, and correlation-matrix warmup intact.

---

## 1. Coordination & Prerequisites

1. **Feature Branch / PR Workflow**:
   - `AttieLab-QTL-Viewer` is a shared multi-author production repository (Kalynn Willis, Charles Opara, Brian Yandell, et al.). Develop on a dedicated branch (e.g., `refactor/use-datastore`) and coordinate review with the Attie Lab team before merging.
2. **Upstream `byandell/dataStore` Ready**:
   - Confirm [`byandell/dataStore`](https://github.com/byandell/dataStore) is pushed to GitHub and installable via:

     ```bash
     Rscript -e 'pak::pak("byandell/dataStore")'
     ```

3. **Call-Site Audit in `AttieLab-QTL-Viewer/R/`**:
   - Before deleting `R/s3_io.R` and `R/s3_cache.R`, grep `AttieLab-QTL-Viewer/R/` and `tests/` for any direct calls to `paws.storage::`, `filelock::`, `s3_head(`, `s3_get_to_path(`, `s3_list(`, `cache_get(`, `cache_put(`, `cache_pin(`, `cache_touch(`, or internal `.qtlapp_*` helpers.

---

## 2. Empirical Compatibility Shims (Zero Breaking Changes)

Comparing `AttieLab-QTL-Viewer/R/` against `byandell/dataStore/R/` identified **four concrete behavioral differences** that thin wrappers in `qtlApp` must preserve so downstream Shiny modules and Posit Connect / Docker **Vars** require zero changes:

| Area | `qtlApp` Current Behavior | `dataStore` Default | Thin Wrapper Strategy in `qtlApp` |
| --- | --- | --- | --- |
| **`local_path(..., must_exist = FALSE)`** | Returns `NA_character_` when missing; vectorizes over `length(rel_key) > 1L`. | Returns `NULL` for a missing scalar key. | Wrap `dataStore::local_path(..., cfg = qtl_config())` in `qtlApp::local_path()`, vectorizing over `rel_key` and mapping `NULL` → `NA_character_`. |
| **`qtl_config()` defaults & field names** | Falls back to `MINIVIEWER_DATA_ROOT` (default `"/data/dev/miniViewer_3.0"`), `cache_max_gb = 15`, `cache_dir = file.path(tempdir(), "qtlapp_cache")`, and exposes `cfg$prewarm_enabled`. | Uses `QTLAPP_DATA_ROOT` (default `"."`), `cache_max_gb = 10`, `cache_dir = file.path(tempdir(), "datastore_cache")`, and `cfg$prewarm`. | In `qtlApp::qtl_config()`, apply `qtlApp` defaults when env vars are unset before calling `dataStore::datastore_config(env_prefix = "QTLAPP")`, and attach alias `cfg$prewarm_enabled <- cfg$prewarm`. |
| **Legacy absolute paths in `file_index.csv`** | `as_rel_key()` and `.normalize_rel_key()` strip `^/data/(dev\|prod)/miniViewer_3\.0/`. | Strips `cfg$data_root` and leading `/`, not `/data/(dev\|prod)/miniViewer_3.0/`. | Keep `qtlApp::as_rel_key()` stripping `/data/(dev\|prod)/miniViewer_3\.0/` before delegating to `dataStore::as_rel_key()` / `dataStore::local_path()`. |
| **v4 fast-path & correlation warmup in `prewarm_on_boot()`** | Fetches 6 critical files (including `scans/_dataset_manifest.fst`), **skips** `s3_list()` of `_rows?\.fst$` when the v4 manifest exists (avoiding ~850k-key S3 listing timeouts unless `QTLAPP_PREWARM_ROW_INDEX=true`), then runs correlation-matrix warmup (`load_pheno_matrices()`, `ensure_adjusted_matrix()`) on **both** `local` and `s3`. | Generic `prewarm_on_boot(pinned_keys, sidecar_prefix, sidecar_pattern, parallel, cfg)` (no-op on `local`). | Keep `qtlApp::prewarm_on_boot()` as a thin orchestrator calling `dataStore::prewarm_on_boot(pinned_keys = critical, sidecar_prefix = NULL, cfg = cfg)` first, conditionally running legacy sidecar prewarm only when needed, and finishing with the correlation warmup. |

---

## 3. File-by-File Refactoring Plan (`AttieLab-QTL-Viewer`)

### A. `DESCRIPTION` & `NAMESPACE`

- Add `dataStore` to `Imports` and `Remotes: byandell/dataStore`.
- Remove direct `paws.storage` and `filelock` from `Imports` once the call-site audit confirms zero direct uses outside the deleted modules.
- Re-export or keep `qtlApp`'s thin wrapper signatures (`qtl_config`, `qtl_config_refresh`, `local_path`, `data_exists`, `as_rel_key`, `create_fst_rows_index`, `prewarm_on_boot`) so external scripts and Shiny modules stay unchanged.

### B. Delete Duplicated Low-Level Modules

- **Delete `R/s3_io.R`**: Replaced 100% by `dataStore::s3_head()`, `dataStore::s3_get_to_path()`, and `dataStore::s3_list()`.
- **Delete `R/s3_cache.R`**: Replaced 100% by `dataStore`'s upgraded `data.frame`-based `.datastore_cache_index.{rds,lock}` LRU cache.
- *(If any internal `qtlApp` caller invokes `s3_list()` or `s3_head()` directly, update it to `dataStore::s3_list(..., cfg = qtl_config())` / `dataStore::s3_head(..., cfg = qtl_config())`.)*

### C. Shrink Remaining Storage Modules to Thin Wrappers

- **`R/config.R`**: Delegate to `dataStore::datastore_config(env_prefix = "QTLAPP")` and `dataStore::datastore_config_refresh(env_prefix = "QTLAPP")` while preserving `MINIVIEWER_DATA_ROOT`, `15 GB` default cache cap, `qtlapp_cache`, and `cfg$prewarm_enabled`.
- **`R/data_source.R`**: Keep `.normalize_qtl_rel_key()` (stripping `/data/(dev|prod)/miniViewer_3.0/`) and delegate `local_path()`, `data_exists()`, and `as_rel_key()` to `dataStore::*` (mapping `NULL` → `NA_character_` when `must_exist = FALSE`).
- **`R/fst_rows.R`**: Replace body of `create_fst_rows_index(fst_file_path)` with a delegation to `dataStore::create_fst_rows_index(fst_file_path, key_col = "Phenotype")` and remove top-level `library(fst)` / `library(data.table)` side effects.
- **`R/prewarm.R`**: Keep `qtlApp`-specific critical file list, v4 fast-path manifest check (`scans/_dataset_manifest.fst` / `QTLAPP_PREWARM_ROW_INDEX`), and correlation-matrix warmup, delegating S3 fetch/pinning/parallel sidecar prefetch to `dataStore::prewarm_on_boot()`.

---

## 4. Deployment Repo Updates (`AttieLab-QTL-Viewer-deployment`)

- **`Dockerfile` / `renv.lock` / `manifest.json`**: Add `byandell/dataStore` (via `pak::pak("byandell/dataStore")` or `remotes::install_github("byandell/dataStore")`) and regenerate `manifest.json` / `renv.lock` after `qtlApp` is pushed.
- **`DEVELOPER.md`**: Update storage/caching architecture notes to point to [`byandell/dataStore`](https://github.com/byandell/dataStore).
- **Cache Index Upgrade Note**: Cache index files change from `.qtl_cache_index.{rds,lock}` to `.datastore_cache_index.{rds,lock}`. Ephemeral Posit Connect `/tmp` caches pick this up automatically; on persistent Docker `/cache` volumes, clear stale `.qtl_cache_index.*` once during rollout.

---

## 5. Verification Plan

1. **Offline Unit Tests (`tests/testthat/test-datastore-compat.R`)**:
   - `qtl_config()` resolves `QTLAPP_*` and `MINIVIEWER_DATA_ROOT`, preserves `cache_max_gb = 15`, and sets `prewarm_enabled`.
   - `as_rel_key()` strips `/data/dev/miniViewer_3.0/` and `/data/prod/miniViewer_3.0/`.
   - `local_path(..., must_exist = FALSE)` returns `NA_character_` for missing files and supports character vectors of length > 1.
   - `create_fst_rows_index()` produces a valid `*_rows.fst` indexed by `Phenotype`.
   - `prewarm_on_boot()` respects `QTLAPP_PREWARM=false`, local-backend skip of S3 fetches, and v4 fast-path manifest skip.
2. **Package Checks**:

   ```bash
   Rscript -e 'devtools::document(); devtools::test(); devtools::check()'
   ```

   Target: **0 errors, 0 new warnings**.
3. **Local & S3 App Smoke Tests**:
   - `QTLAPP_DATA_BACKEND=local`: verify app boot, trait scan, peak/allele plots, and correlation warmup.
   - `QTLAPP_DATA_BACKEND=s3`: verify `[dataStore:QTLAPP]` startup logs (no secrets), v4 fast-path skip (no 850k-key listing), cold vs. warm cache hits, and `QTLAPP_ETAG_CHECK_MODE=always` refresh.

---

## 6. Execution Log

*(Pending — ready to execute on a feature branch in `AttieLab-QTL-Viewer` once coordinated with the Attie Lab team.)*
