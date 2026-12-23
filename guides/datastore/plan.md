---
title: "Prompt, Verification & Plan"
grand_parent: "Guides"
parent: "dataStore Refactor"
nav_order: 1
---

# `dataStore` Refactor: Prompt, Verification & Plan

## Initial Prompt

> dataStore: refactor FounderData repo: It seems that the `FounderData` repo and R package is generic/agnostic and does not internally refer to Founder/foundr. Also, I presume the routines were adapted from `../AttieLab-QTL-Viewer{,-deployment}`. Please verify this. 1. If is it generic, verify that there is not another package in CRAN or Bioconductor that accomplishes this task already. If it is useful to keep this package/repo, come up with a plan to rename it, say as `dataStore`, and move it to `https://github.com/byandell` using skills from `DocumentTools`.

## Follow-Up Decision

> Option 1. Save the prompt and conversation in `FounderTools/guides/datastore/`. First reorganize `FounderTools/guides/` to have subfolders for `design/` and `datastore/`. Then proceed with Phase 1; as needed with phases, make separate pages for phases in `FounderTools/guides/datastore/`.

---

## 1. Empirical Verification of `FounderData`

### A. Genericity & Internal `Founder` / `foundr` Coupling

Inspecting `byandell-sysgen/FounderData` showed that it is a hybrid of **two distinct layers**:

| Layer | Files in `FounderData` | Generic? | Coupling to `Founder` / `foundr` |
|---|---|---|---|
| **Layer 1: Core storage, cache, & FST engine** | `R/config.R`, `R/s3_io.R`, `R/s3_cache.R`, `R/data_source.R`, `R/fst_rows.R`, `R/prewarm.R` | **Yes (logic is 100% generic)** | Only naming/defaults: `FOUNDER_*` env vars, `foundr_config()`, `.foundr_cache_index.{rds,lock}`, default `key_col = "trait"` / `read_fst_traits()`, and `prewarm_on_boot()`'s hardcoded Founder metadata keys (`manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, `help.md`). |
| **Layer 2: Founder schema & store accessors** | `DESCRIPTION`, `R/build_fst_store.R`, `R/data_provider.R`, `inst/scripts/prepare_foundr_fst.R` | **No (Founder-specific)** | `DESCRIPTION` declares `Imports: foundr` and `Remotes: byandell-sysgen/foundr`. Both `foundr_build_fst_store()` and `get_timetraits()` call `foundr::timetraitsall()`, and the store builder/accessors hardcode the Founder schema (`traitData`, `traitSignal`, `traitStats`, `traitModule`, `datasets/<ds>/{Data,Signal,Stats}.fst`, `Module.rds`). |

### B. Provenance from `AttieLab-QTL-Viewer{,-deployment}`

Confirmed **1-to-1 correspondence** against `../../attie/AttieLab-QTL-Viewer/R/`:

- `config.R`: `qtl_config()` / `QTLAPP_*` → `foundr_config()` / `FOUNDER_*` (enhanced with stricter validation and `print.foundr_config`).
- `s3_io.R`: per-PID `paws.storage::s3()` client for `future::multisession` workers, `s3_head()`, `s3_get_to_path()`, `s3_list()`.
- `s3_cache.R`: `filelock`-guarded cache index, LRU eviction, pinning (upgraded from list `.qtl_cache_index.rds` to `data.frame` `.foundr_cache_index.rds`).
- `data_source.R`: `local_path()`, `data_exists()`, `as_rel_key()`, `resolve_data_path()` (including `'never'` ETag mode skipping `cache_touch()` to avoid lock contention during rapid FST slices).
- `fst_rows.R`: `create_fst_rows_index()` generalized from `Phenotype` to `key_col = "trait"`, plus `rle()` contiguous block check and range-coalesced `read_fst_traits()`.
- `prewarm.R`: `prewarm_on_boot()` with `future.apply::future_lapply()` sidecar prefetching, stripped of QTL-Viewer correlation-matrix warmup.

Extracting Layer 1 into `byandell/dataStore` enables both the Founder suite and `AttieLab-QTL-Viewer` (plus future Shiny/omics apps) to share one tested storage/caching package.

---

## 2. CRAN & Bioconductor Ecosystem Check

Neither CRAN nor Bioconductor has a package named `dataStore` or `datastore`, and no existing package provides this exact combination:

| Package | Repo | What it covers | Key gaps vs. `dataStore` |
|---|---|---|---|
| `pins` (`board_s3`) | CRAN | S3-backed caching via `paws.storage` + custom `endpoint` | Uses its own versioned pin layout (`_pins.yaml`), not arbitrary relative keys; no automatic GB-capped LRU eviction (manual `cache_prune()` only); no entry pinning, ETag TTL modes, or `fst` sidecar slicing. |
| `BiocFileCache` | Bioconductor | Persistent SQLite disk cache with HTTP ETag checks | No native private S3 / MinIO / Ceph (`s3_force_path_style`) support without custom `paws.storage` glue; no size-capped LRU + pinning; no `local`/`s3` relative-key toggle; heavier `RSQLite`/Bioc stack. |
| `arrow` / `s3fs` | CRAN | S3 filesystem & Parquet querying | No multi-process `filelock` LRU disk cache with ETag TTLs/pinning; `arrow` is a heavier C++ build on Posit Connect compared to `fst` + `paws.storage`. |
| `cachem` / `storr` | CRAN | Key-value / LRU caching | No S3 backend, ETag freshness, or `fst` row-index sidecar reader. |

---

## 3. Selected Architecture (Option 1 — Clean Split)

- **`https://github.com/byandell/dataStore`**: Contains **only Layer 1** (zero `foundr` dependency):
  - Configurable `env_prefix` (default `"DATASTORE"`, supporting `"FOUNDER"`, `"QTLAPP"`, etc. via `datastore_config(env_prefix = ...)` or `options(dataStore.env_prefix = ...)`).
  - Generic S3/local resolution (`local_path()`, `data_exists()`, `as_rel_key()`, `resolve_data_path()`), per-PID `paws.storage` I/O (`s3_head()`, `s3_get_to_path()`, `s3_list()`), multi-process `filelock` LRU cache (`cache_path_for_key()`, `cache_get()`, `cache_put()`, `cache_touch()`, `cache_pin()`), generic FST row-index sidecar indexing/slicing (`create_fst_rows_index()`, `read_fst_rows()`), and parameterized boot prewarming (`prewarm_on_boot()`).
- **`byandell-sysgen/foundr`**: Absorbs **Layer 2** (`foundrStore()`, `foundr_build_fst_store()`, `get_trait_*()`, `get_timetraits()`, `inst/scripts/prepare_foundr_fst.R`) and imports `dataStore`.
- **`byandell-sysgen/FounderData`**: Retired once downstream consumers (`foundrShiny`, `FounderCalciumStudy`, `FounderTools`) are migrated.

---

## 4. Phased Execution Plan (`DocumentTools` Skills)

1. **Phase 1 — Scaffold & Decouple `byandell/dataStore`** *(Completed)* (`r-workflow-package` & `agents-craft` skills): Extract Layer 1 into `/Users/brianyandell/Documents/GitHub/dataStore`, generalize env-var prefixes and FST/prewarm APIs, scaffold `dataStore/AGENTS.md`, write offline `testthat` tests, and pass `devtools::document()`, `devtools::test()`, and `devtools::check()` (0 errors, 0 warnings, 0 notes). See [Phase 1 Guide](phase1.md).
2. **Phase 2 — Relocate Layer 2 to `foundr` & Migrate Consumers** *(Completed)* (`r-workflow-package` & `agents-craft` skills): Move Founder-specific store builder/accessors into `byandell-sysgen/foundr` (backed by `byandell/dataStore`), migrate `foundrShiny` and `FounderCalciumStudy`, update `AGENTS.md` in `foundr` and `foundrShiny`, and verify with `devtools::check()`. See [Phase 2 Guide](phase2.md).
3. **Phase 3 — Back-Trace & Update Documentation & Archive `FounderData`** *(Completed)* (`check-links` & `refactor-docs` skills): Update `FounderTools` (`suite/`, `storage/`, `deploy/`, `roadmap/`, `AGENTS.md`, `FounderTools.code-workspace`) and `AttieLabData` references, audit links with `scripts/check_links.py`, and prepare `byandell-sysgen/FounderData` deprecation notice for GitHub archiving. See [Phase 3 Guide](phase3.md).
4. **Phase 4 — Upgrade `AttieLab-QTL-Viewer` (`qtlApp`) to Consume `byandell/dataStore`** *(Planned)*: Replace duplicated `s3_io.R` / `s3_cache.R` in `AttieLab-Systems-Genetics/AttieLab-QTL-Viewer` with `byandell/dataStore` via thin compatibility wrappers (`QTLAPP_*` defaults, `/data/(dev|prod)/miniViewer_3.0/` path stripping, `NA_character_` missing-file semantics, v4 fast-path prewarm + correlation warmup), and update `AttieLab-QTL-Viewer-deployment`. See [Phase 4 Guide](phase4.md).
