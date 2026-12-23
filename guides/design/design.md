---
title: "Design Plan"
grand_parent: "Guides"
parent: "Design & Migration"
nav_order: 1
---

# Streamline Founder Suite Data Flow

> [!NOTE]
> **Historical Blueprint (`FounderData` → `dataStore` + `foundr`)**: This document records the original architecture plan in which `byandell-sysgen/FounderData` served as the intermediate package isolating lazy S3/FST storage from `foundrShiny`. After Phases 2–3 proved the design, `FounderData` was split into two clean layers—generic S3/FST/LRU storage in [`byandell/dataStore`](https://github.com/byandell/dataStore) and Founder-specific store builders/accessors in `byandell-sysgen/foundr`—and `FounderData` was deprecated. For the current architecture and APIs, see [dataStore Refactor](../datastore/README.md), [Architecture & Data Flow](../../suite/architecture.md), and [S3 & FST Data Layer](../../storage/README.md).

**Initial Prompt:**

This package is set up to read data (`traitData`, `traitSignal`, `traitStats` and optional `traitModule`) from RDS files. As these files become larger, the app slows down substantially. I want to adopt something similar to <https://github.com/AttieLab-Systems-Genetics/AttieLab-QTL-Viewer-deployment/blob/main/DEVELOPER.md>,
which uses an S3-backed data abstraction layer. I'd like to use the same tools and approach as that repo. I will actually use the same S3 bucket as that repo.
Craft an implementation plan and save it in this file.

**Architectural Follow-Up:**

Isolate the lazy data handling and FST store builder into a dedicated R package (`FounderData`) to prevent mission creep in `foundrShiny`, and coordinate the Founder suite—including shared architecture docs and generic deployment templates—via a separate lightweight metarepo (`FounderTools`, aligned with <https://byandell.github.io/DocumentTools/github/design/>). Pilot the end-to-end migration on `FounderCalciumStudy` before scaling up to `FounderDietStudy`.

---

## 1. Problem Diagnosis & Founder Suite Architecture

### Current Bottlenecks
1. **Eager Monolithic RDS Loading**: Study apps (e.g., `FounderCalciumStudy`, `FounderDietStudy/deploy/*/app.R`, and `foundrSetup()` / `inst/shinyApp/TraitData.R`) read entire `<instance>Data.rds`, `<instance>Signal.rds`, `<instance>Stats.rds`, and `traitModule.rds` files into memory at startup. As omics datasets (e.g., `LivRna`, `LivMet`, `PlaMet0`, `PlaMet120`) grow, startup latency, Posit Connect bundle size, and per-process RAM balloon.
2. **Full-Table Scans for Narrow Queries**:
   - `mainParServer` only needs `unique(dataset)` and `unique(term)` for UI dropdowns, yet currently requires the full `traitStats` table in memory.
   - `panelServer` scans the entire `traitSignal` table via `timetraitsall(traitSignal)` at session start just to decide whether to show the `Times` tab.
   - `traitTableServer` and `timeTableServer` only query 1 to a few selected traits at a time from `traitData` (the largest object), yet hold all individual mouse observations for all traits in RAM.
   - `traitOrderServer`, `statsServer`, `contrastTableServer`, and `contrastGroupServer` operate on one or a few selected `main_par$dataset` values at a time.
3. **Tight Coupling to Bundled / Mounted Local Files**: Deployment bundles currently copy large `.rds` files directly into `deploy/<StudyApp>/` or rely on mounted UW Research Drive paths (`~/founder_diet_study/HarmonizedData`).

### Multi-Repository Suite Architecture (Avoiding Mission Creep)
Unlike `AttieLab-QTL-Viewer` (which targets a single DO dataset), the Founder ecosystem is a reusable multi-package suite powering multiple independent study repositories. Following the repository archetypes in [Design a GitHub Repo](https://byandell.github.io/DocumentTools/github/design/), separating storage, UI, harmonization, study deployments, and suite-level coordination keeps each repository focused and `devtools::check()`-clean:

- **Why a separate `FounderData` R package (rather than adding S3/FST to `foundrShiny`)**:
  - Keeps `foundrShiny` strictly focused on Shiny modules, `bslib` UI, and reactivity—free of cloud SDKs (`paws.storage`), disk cache locking (`filelock`), and CLI conversion scripts.
  - Version-locks the **writer** (`foundr_build_fst_store()`) and **reader** (`foundrStore()`, `get_trait_*()`) schemas in one package.
  - Allows `foundrHarmony`, study harmonization scripts, and non-Shiny Quarto/R analyses to build and query FST/S3 stores without pulling in `shiny`, `plotly`, `DT`, or `bslib`.
  - Uses a backend-agnostic name (`FounderData` rather than `foundrS3`) because it supports local FST, S3 + LRU cache, and legacy in-memory RDS objects alike (and avoids confusion with R's S3 class system).
- **Why a separate `FounderTools` metarepo (rather than overloading `FounderData` or `foundrShiny`)**:
  - Matches the **Lightweight Local Metarepo / Synthetic Monorepo** archetype in `DocumentTools/github/design/` (which already lists `FounderTools` as a planned coordination hub).
  - Keeps every R package repo compliant with `R CMD check` without `.Rbuildignore` clutter for deployment templates, IAM policies, and cross-repo guides.
  - Provides a single home for suite architecture docs, shared `AGENTS.md` conventions, and generic Posit Connect / Docker deployment templates that bridge `FounderData`, `foundrShiny`, and the study repos.

```mermaid
flowchart TB
  subgraph META["FounderTools (Metarepo / Coordination Hub)"]
    DOCS["Suite Architecture, S3 Conventions & AGENTS.md"]
    TMPL["Generic Deployment Templates (Posit Connect & Docker)"]
  end

  subgraph PKGS["R Packages (Language Package Repos)"]
    FOUNDR["foundr (Core analysis & plotting)"]
    DATA["FounderData (S3/local I/O, LRU cache, FST slicing, store builder)"]
    HARM["foundrHarmony (Data harmonization)"]
    SHINY["foundrShiny (Shiny modules & bslib UI)"]
  end

  subgraph STUDIES["Study Deployment Repos"]
    CALC["FounderCalciumStudy (Pilot)"]
    DIET["FounderDietStudy & FounderLiverDietStudy"]
  end

  DATA --> FOUNDR
  HARM -.->|"optional: build FST stores"| DATA
  SHINY --> FOUNDR
  SHINY --> DATA
  CALC --> SHINY
  CALC --> DATA
  DIET --> SHINY
  DIET --> DATA
  META -.->|"coordinates docs, templates & conventions"| PKGS
  META -.->|"templates & S3 vars"| STUDIES
```

### Responsibility Matrix

| Responsibility | `FounderTools` (Metarepo) | `FounderData` (R Package) | `foundrShiny` (R Package) | `foundrHarmony` (R Package) | Study Repos (`FounderCalciumStudy`, `FounderDietStudy`, ...) |
| --- | --- | --- | --- | --- | --- |
| **Suite Coordination & Docs** | Cross-repo architecture, dependency map, shared S3/IAM docs, `AGENTS.md`, roadmap. | Package-level `roxygen2` / `pkgdown` docs for storage API. | Package-level docs for Shiny modules. | Package-level docs for harmonization. | Study-specific README & analysis notes. |
| **Data Abstraction Layer** | Documents env var & prefix conventions. | Provides `foundr_config()`, `local_path()`, `s3_io`, `s3_cache`, `fst_rows`, `prewarm_on_boot()`, `foundrStore()`, and `get_trait_*()`. | Consumes `FounderData::get_trait_*()` inside Shiny modules; stays storage-agnostic. | — | Calls `FounderData::prewarm_on_boot()` and `FounderData::foundrStore()` in `app.R`. |
| **Data Preparation** | Documents staging-to-S3 sync workflow. | Provides `foundr_build_fst_store()` + generic CLI (`inst/scripts/prepare_foundr_fst.R`). | — | Runs harmonization; may call `FounderData::foundr_build_fst_store()`. | Runs study harmonization, builds FST store, syncs to its S3 prefix. |
| **Deployment Recipes** | Maintains generic `deploy/posit_connect/` and `deploy/docker/` templates + `.env.example`. | — | Keeps only minimal local example app (`inst/shinyApp/`). | — | Maintains concrete `deploy/<AppName>/app.R`, `renv.lock`, `manifest.json`, and Connect Vars / `.env`. |
| **S3 Prefix & Scoping** | Documents shared bucket layout. | Reads `FOUNDER_S3_PREFIX` and optional `FOUNDER_DATA_SUBSET` from env vars (no hardcoded studies). | — | — | Sets its own prefix (e.g., `FounderCalciumStudy/`, `FounderDietStudy/`, `FounderLiverDietStudy/`) and `customSettings`. |

### Target Toolset (Aligned with `AttieLab-QTL-Viewer` & `AttieLab-QTL-Viewer-deployment`)
- **Storage & I/O**: `paws.storage` (S3 client), `filelock` (multi-process cache locking), `fst` + `data.table` (fast columnar reads and contiguous row-range slicing), `future` / `future.apply` / `promises` (optional parallel boot pre-warming).
- **Backend Abstraction**: Single `FounderData::local_path("relative/key")` API dispatching transparently between `backend = "local"` (local disk) and `backend = "s3"` (shared S3 bucket + local LRU disk cache with ETag freshness checks).
- **Per-Dataset FST Partitioning + Row-Index Sidecars (`*_rows.fst`)**: Split monolithic RDS files into per-dataset `.fst` files sorted by `trait`, paired with `*_rows.fst` row-index sidecars (`trait`, `.row_min`, `.row_max`) for O(1) random-access slicing of individual traits, plus tiny pinned metadata files for instant UI boot.
- **Backward Compatibility**: Preserve full compatibility with legacy in-memory `traitData`, `traitSignal`, `traitStats`, and `traitModule` objects so existing study apps and standalone `*App()` test harnesses continue to work unchanged.

---

## 2. Shared S3 Bucket Layout & Configuration

### Sharing the Existing S3 Bucket
Study apps built on `FounderData` + `foundrShiny` reuse the same S3 bucket, endpoint, region, path-style setting, and IAM pattern as `AttieLab-QTL-Viewer-deployment`, isolated by study/app name via `FOUNDER_S3_PREFIX`.

Illustrative prefixes in the shared bucket (configured per study repo, never hardcoded in `FounderData` or `foundrShiny`):
- `FounderCalciumStudy/` (Pilot: Founder Calcium Study app)
- `FounderDietStudy/` (Full Founder Diet Study app)
- `FounderLiverDietStudy/` (Liver-focused Founder Diet Study app)

### Environment Variables (`FOUNDER_*`)
Mirror `AttieLab-QTL-Viewer`'s `QTLAPP_*` convention with generic `FOUNDER_*` names (keeping `AWS_*` identical so credentials are shared seamlessly):

| Variable | Default | Description |
| --- | --- | --- |
| `FOUNDER_DATA_BACKEND` | `local` | Storage backend: `local` or `s3`. |
| `FOUNDER_DATA_ROOT` | `"."` | Root directory when `backend=local` (overridden by study app or env). |
| `FOUNDER_S3_BUCKET` | *(none)* | Shared S3 bucket name (required when `backend=s3`). |
| `FOUNDER_S3_PREFIX` | `""` | Study/instance prefix in the shared bucket (e.g., `FounderCalciumStudy/`). |
| `FOUNDER_S3_ENDPOINT` | *(AWS default)* | HTTPS URL for on-prem MinIO/Ceph/UW S3 endpoint. |
| `FOUNDER_S3_REGION` | `us-east-1` | S3 region (falls back to `AWS_DEFAULT_REGION`). |
| `FOUNDER_S3_FORCE_PATH_STYLE` | `true` | Path-style URLs for MinIO/Ceph compatibility. |
| `AWS_ACCESS_KEY_ID` | *(none)* | S3 access key (encrypted in Posit Connect Vars / `.env`). |
| `AWS_SECRET_ACCESS_KEY` | *(none)* | S3 secret key (encrypted in Posit Connect Vars / `.env`). |
| `FOUNDER_CACHE_DIR` | `file.path(tempdir(), "foundr_cache")` | On-disk cache directory (`/cache` in Docker; `/tmp/foundr_cache` on Connect). |
| `FOUNDER_CACHE_MAX_GB` | `10` | Disk cache cap before LRU eviction of unpinned files. |
| `FOUNDER_ETAG_CHECK_MODE` | `on_stale` | Cache freshness mode: `never`, `on_stale`, or `always`. |
| `FOUNDER_ETAG_CHECK_TTL_SECONDS` | `600` | ETag re-verification TTL for `on_stale` mode. |
| `FOUNDER_PREWARM` | `true` | Pre-fetch small pinned metadata and index files on boot. |
| `FOUNDER_FUTURE_WORKERS` | `4` | Parallel background workers for S3 prefetching. |
| `FOUNDER_DATA_SUBSET` | `""` | Optional comma-separated list of dataset keys to expose (set by study repo if needed; empty = all datasets in `manifest.csv`). |

### Standard Study Prefix Layout (Generic Schema)
Each study prefix under `FOUNDER_S3_PREFIX` (or `FOUNDER_DATA_ROOT` in `local` mode) follows the same generic directory schema:

```text
<FOUNDER_S3_PREFIX>/
├── manifest.csv                 # Pinned: dataset registry, row counts, file availability flags
├── datasets.rds                 # Pinned: named vector/list mapping dataset keys to display titles
├── terms_index.rds              # Pinned: unique statistical terms (for mainParServer order_choices)
├── timetraits_index.rds         # Pinned: precomputed foundr::timetraitsall() table (may be empty)
├── help.md                      # Pinned (optional): rendered help documentation for About tab
└── datasets/
    ├── <DatasetA>/
    │   ├── Data.fst             # Sorted by `trait`
    │   ├── Data_rows.fst        # Sidecar: trait, .row_min, .row_max
    │   ├── Signal.fst           # Sorted by `trait`
    │   ├── Signal_rows.fst      # Sidecar: trait, .row_min, .row_max
    │   ├── Stats.fst            # Sorted by `term`, `p.value`
    │   └── Module.rds           # Optional: WGCNA nested list for this dataset only
    ├── <DatasetB>/
    │   └── ...
    └── ...
```

*(For example, in `FounderCalciumStudy/`, `<Dataset*>` are `calcium`, `protein`, `basal`; in `FounderDietStudy/`, `<Dataset*>` are `Physio`, `LivRna`, `LivMet`, `PlaMet0`, etc.)*

**Why this layout solves the slowdown:**
- Boot reads only ~5 tiny pinned files (< 1–2 MB total) instead of hundreds of MBs of RDS.
- Selecting a dataset loads only that dataset's `Stats.fst` (fast binary columnar read).
- Viewing a trait in `traitTableServer` reads only the exact row slice `[.row_min, .row_max]` from `datasets/<ds>/Data.fst` and `datasets/<ds>/Signal.fst` via `fst::read_fst(..., from = ..., to = ...)`.
- `traitModule` stays `.rds` (nested R list of WGCNA structures), partitioned per dataset and fetched lazily only when the user opens **Contrasts → Module/Group** for that dataset. Studies without modules (e.g., `FounderCalciumStudy`) simply omit `Module.rds` (`has_module = FALSE` in `manifest.csv`).

---

## 3. Data Abstraction Layer (New R Package: `FounderData`)

Mirror the 5-file data layer from `AttieLab-QTL-Viewer` inside the new `FounderData` R package, using explicit `pkg::func()` namespacing throughout:

```mermaid
flowchart TD
    Module["foundrShiny Module (traitTableServer, corTableServer, etc.)"] --> Provider["FounderData::R/data_provider.R (get_trait_data / get_trait_signal / get_trait_stats / get_trait_module)"]
    Provider -->|"Legacy in-memory df/list"| DirectMem["Filter existing R object"]
    Provider -->|"Lazy foundr_store"| FstSlice["FounderData::R/fst_rows.R (read_fst_traits via *_rows.fst)"]
    FstSlice --> LocalPath["FounderData::R/data_source.R (local_path / data_exists)"]
    LocalPath -->|"FOUNDER_DATA_BACKEND = local"| LocalFS["Read from FOUNDER_DATA_ROOT"]
    LocalPath -->|"FOUNDER_DATA_BACKEND = s3"| Cache["FounderData::R/s3_cache.R (filelock + .foundr_cache_index.rds + LRU)"]
    Cache -->|"Miss or stale ETag"| S3IO["FounderData::R/s3_io.R (per-PID paws.storage::s3 client)"]
    S3IO --> Bucket["Shared S3 Bucket (FOUNDER_S3_PREFIX)"]
```

### Package Source Files in `FounderData/`
1. **`R/config.R`**
   - Package-private `.foundr_cfg_env` environment.
   - `foundr_config()` and `foundr_config_refresh()` resolving all `FOUNDER_*` / `AWS_*` env vars once at startup with validation and startup logging (never printing secrets).
2. **`R/s3_io.R`**
   - Per-PID `paws.storage::s3()` client memoized in `.foundr_s3_client_env` (critical so `future::multisession` workers never inherit dead curl external pointers).
   - `s3_head(rel_key)`, `s3_get_to_path(rel_key, dest)` (atomic write to `<dest>.part.<pid>` + `file.rename()`, 3x exponential backoff, 404/NoSuchKey fast-fail), and `s3_list(rel_prefix, pattern)`.
3. **`R/s3_cache.R`**
   - Disk cache mirroring relative keys under `FOUNDER_CACHE_DIR`.
   - Index stored in `.foundr_cache_index.rds` guarded by `filelock::lock()` on `.foundr_cache_index.lock` (30s timeout, safe across parallel Shiny workers).
   - `cache_get()`, `cache_put()`, `cache_touch()`, `cache_pin()`, and `.evict_lru_locked()` enforcing `FOUNDER_CACHE_MAX_GB` while preserving pinned metadata/sidecar files.
4. **`R/data_source.R`**
   - Public API: `local_path(rel_key, must_exist = TRUE)`, `data_exists(rel_key)`, `as_rel_key(path)`, `resolve_data_path(path_or_key)`.
   - Handles `local` vs `s3` dispatch, ETag re-verification (`never` / `on_stale` / `always`), and skips `cache_touch()` writes in `never` mode to avoid lock contention during rapid FST slices.
5. **`R/fst_rows.R`**
   - `create_fst_rows_index(fst_path, key_col = "trait")`: verifies sort order by `trait`, computes contiguous `(.row_min, .row_max)` per `trait`, writes `<stem>_rows.fst`.
   - `read_fst_traits(fst_rel_key, traits, columns = NULL)`: resolves both sidecar and main FST via `local_path()`, looks up `(.row_min, .row_max)` for each requested trait, and reads only those row ranges via `fst::read_fst(..., from = ..., to = ...)`.
   - In-memory memoization of small `*_rows.fst` sidecars per process.
6. **`R/prewarm.R`**
   - `prewarm_on_boot(parallel = TRUE)`: on `s3` backend, fetches and pins `manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, and `help.md` (if present), then optionally prefetches `datasets/*/*_rows.fst` in parallel using `future.apply::future_lapply()`. No-op on `local` backend.
7. **`R/data_provider.R`**
   - Defines an S3 class `foundr_store` created by `foundrStore(data_subset = NULL)` encapsulating manifest metadata (respecting `data_subset` or `FOUNDER_DATA_SUBSET`) and lazy accessors.
   - Unified exported accessor helpers that accept **either** a `foundr_store` **or** a legacy in-memory `data.frame`/`list`:
     - `get_dataset_names(x)`
     - `get_order_terms(x)`
     - `get_timetraits(x, datasets = NULL)`
     - `get_trait_stats(x, datasets = NULL, datatraits = NULL)`
     - `get_trait_signal(x, datasets = NULL, datatraits = NULL)`
     - `get_trait_data(x, datatraits)`
     - `get_trait_module(x, dataset)`
   - Bounded in-memory per-process cache for recently read per-dataset `Stats.fst` / `Signal.fst` tables so switching tabs doesn't re-read disk repeatedly.
8. **`R/build_fst_store.R`**
   - Exported generic builder `foundr_build_fst_store(traitData, traitSignal, traitStats, out_dir, traitModule = NULL, datasets = NULL, help_path = NULL, compress = 50)` so `foundrHarmony` or any study repo (`FounderCalciumStudy`, `FounderDietStudy`, etc.) can convert harmonized objects into the standard FST store layout in one function call.
9. **`inst/scripts/prepare_foundr_fst.R`**
   - Thin, generic CLI wrapper showing how a study repo converts RDS files in `<input_dir>` to `<output_dir>` with `--dry-run` and `--datasets` flags.

---

## 4. Generic Preprocessing & Study-Repo Workflow

Because `foundr_build_fst_store()` lives in `FounderData` alongside the reader, both the write and read schemas evolve together in lockstep, and data-prep pipelines do not need `foundrShiny` installed.

In each **data-specific study repository** (e.g., `FounderCalciumStudy`, `FounderDietStudy`):
1. Run harmonization as usual (e.g., `DataHarmony.Rmd` / `foundrHarmony`).
2. Call `FounderData::foundr_build_fst_store(...)` targeting a local staging directory (e.g., `staging/FounderCalciumStudy/`).
3. Sync to the study's prefix in the shared S3 bucket:
   ```bash
   aws s3 sync staging/FounderCalciumStudy/ s3://<shared-bucket>/FounderCalciumStudy/ --delete
   ```
   *(or `rclone sync` / `mc mirror` for UW on-prem S3 / MinIO).*

---

## 5. `foundrShiny` Module-by-Module Migration Plan

Every module in `foundrShiny` keeps its existing signature (`traitData`, `traitSignal`, `traitStats`, `traitModule`, `customSettings`) and delegates data retrieval to `FounderData::get_*()`. Both `foundrServer()` and direct `panelServer()` callers work seamlessly with either legacy in-memory objects or a `FounderData::foundrStore()` object.

| File (in `foundrShiny`) | Current Behavior | Updated Behavior |
| --- | --- | --- |
| `R/foundrSetup.R` & `inst/shinyApp/TraitData.R` | Eagerly reads full RDS files into `globalenv()`. | Add `use_store = TRUE` mode (calling `FounderData::foundr_config()`, `FounderData::prewarm_on_boot()`, `FounderData::foundrStore()`) while preserving legacy RDS loading when `use_store = FALSE`. Keep `foundrSetup()` generic. |
| `R/foundrApp.R` | Passes static objects into `foundrServer()`. | Accept a `foundr_store` (via a `store` argument or passed in place of `traitData`/`traitSignal`/`traitStats`/`traitModule`) and forward to `panelServer()`. |
| `R/panelApp.R` | Calls `timetraitsall(traitSignal)` eagerly at session start. | Call `FounderData::get_timetraits(traitSignal)` (reads tiny pinned `timetraits_index.rds` in <1 ms). |
| `R/mainParApp.R` | Reads `unique(traitStats$dataset)` and `order_choices(traitStats)`. | Use `FounderData::get_dataset_names(traitStats)` and `FounderData::get_order_terms(traitStats)` from pinned metadata. |
| `R/traitOrderApp.R` | Filters full `traitStats` by `main_par$dataset` or `keepDatatraits()`. | Call `FounderData::get_trait_stats(traitStats, datasets = main_par$dataset, datatraits = keepDatatraits())`. |
| `R/statsApp.R` | Filters full `traitStats` by `main_par$dataset`. | Call `FounderData::get_trait_stats(traitStats, datasets = main_par$dataset)`. |
| `R/traitTableApp.R` | Calls `foundr::subset_trait_names(traitData, key_trait())` and `foundr::traitSolos(traitData, traitSignal, trait_names(), ...)`. | Fetch only selected `trait_names()` slices via `FounderData::get_trait_data(traitData, trait_names())` and `FounderData::get_trait_signal(traitSignal, datatraits = trait_names())` before passing to `foundr::traitSolos()`. |
| `R/corTableApp.R` & `R/foundr_helpers.R` | `datasets <- unique(traitSignal$dataset)`; `cor_table()` runs `select_data_pairs(traitSignal, ...)` on full `traitSignal`. | Use `FounderData::get_dataset_names(traitSignal)` for UI choices; in `cor_table()`, fetch only the key trait slice + `Signal.fst` for selected `reldataset` via `FounderData::get_trait_signal()`, then call `foundr::bestcor()`. Wrap `cors_table` reactive with `shiny::bindCache()`. |
| `R/contrastApp.R`, `R/contrastTableApp.R`, `R/contrastGroupApp.R` | Passes full `traitSignal`, `traitStats`, `traitModule`; computes `timetraitsall()` on `traitSignal`. | Use `FounderData::get_timetraits(traitSignal, datasets)` for time-trait check; fetch per-dataset `Signal.fst` & `Stats.fst` in `contrastTableServer` (wrapped with `shiny::bindCache()`); lazy-load `FounderData::get_trait_module(traitModule, dataset)` in `contrastGroupServer`. |
| `R/timeApp.R`, `R/timeTableApp.R`, `R/timeTraitsApp.R`, `R/timePlotApp.R` | Scans full `traitSignal` with `timetraitsall()`; passes full `traitData`/`traitSignal`/`traitStats` to `foundr::traitTimes()`. | Use `FounderData::get_timetraits(traitSignal)` for time-trait discovery; fetch only the selected time traits' slices via `FounderData::get_trait_data()`, `FounderData::get_trait_signal()`, and `FounderData::get_trait_stats()` before calling `foundr::traitTimes()`. |
| `R/aboutApp.R` | Reads `customSettings$help` from local path. | Resolve `customSettings$help` via `FounderData::local_path("help.md", must_exist = FALSE)` when backed by a `foundr_store` (or keep literal path if local file exists). |

### Additional Shiny Responsiveness Improvements (from `AttieLab-QTL-Viewer`)
- **`shiny::bindCache()`**: Cache `cors_table`, `contrast_table`, and `trait_table` reactives.
- **`shiny::debounce()`**: Debounce slider inputs in `plotParApp.R` (`volsd`, `volvert`) and `panelParApp.R` (`height`) by ~300 ms.

---

## 6. Package Dependencies (`DESCRIPTION`) Across the Suite

Isolating `FounderData` makes the dependency graph clean and eliminates the Posit Connect / `renv` discoverability trade-off for `foundrShiny`:

| Package | `Imports` Additions | `Suggests` Additions | Rationale |
| --- | --- | --- | --- |
| **`FounderData`** | `fst`, `data.table`, `paws.storage`, `filelock`, `foundr` | `future`, `future.apply`, `promises`, `testthat` | `fst` + `data.table` power both `local` and `s3` backends; `paws.storage` + `filelock` in `Imports` ensure `rsconnect::writeManifest()` and `renv::snapshot()` in every study repo automatically capture S3 dependencies with zero boilerplate. `foundr` stays in `Imports` because `foundr_build_fst_store()` and legacy `get_timetraits()` rely on `foundr::timetraitsall()` and every downstream suite consumer already installs `foundr`. `future`/`future.apply`/`promises` remain optional (guarded by `requireNamespace()`). |
| **`foundrShiny`** | `FounderData` (`Remotes: byandell-sysgen/FounderData`) | *(no new storage deps)* | `foundrShiny` stays completely free of direct S3, FST, or cache-locking dependencies; it only calls `FounderData::*` accessors. |
| **`foundrHarmony`** | *(unchanged)* | `FounderData` (`Remotes: byandell-sysgen/FounderData`) | Optional dependency for emitting FST stores directly after harmonization without pulling in `shiny`, `plotly`, or `DT`. |

---

## 7. `FounderTools` Metarepo & Generic Deployment Templates

### Proposed `FounderTools` Layout (Lightweight Synthetic Monorepo)
Following [Design a GitHub Repo](https://byandell.github.io/DocumentTools/github/design/metarepo/#lightweight-local-metarepo-prompts--agents):

```text
FounderTools/
├── README.md                    # Suite overview, repo map, and quickstart links
├── AGENTS.md                    # Cross-repo conventions, dependency order, and check rules
├── docs/
│   ├── architecture.md          # Suite dependency graph & data flow (foundr, FounderData, foundrShiny, foundrHarmony)
│   ├── s3_storage.md            # Shared bucket layout, FOUNDER_* env vars, IAM policy template, rclone/aws sync
│   └── migration_roadmap.md     # Suite-wide migration checklist (superseding per-repo chat notes)
└── deploy/
    ├── posit_connect/
    │   ├── README.md            # Generic Posit Connect publishing guide (renv, writeManifest, Vars table)
    │   └── app_template.R       # Study-agnostic app.R wiring FounderData + foundrShiny
    └── docker/
        ├── Dockerfile           # Generic Shiny Server + FounderData/foundrShiny image
        ├── entrypoint.sh        # Propagates FOUNDER_* and AWS_* to /srv/shiny-server/.Renviron & /cache perms
        ├── launch_Rshiny.sh
        └── .env.example         # Template env file with placeholder <StudyPrefix>/
```

### Generic `app_template.R` (in `FounderTools/deploy/posit_connect/app_template.R`)
Study repos copy and parameterize this minimal template without bundling any `.rds` files:

```r
library(shiny)
library(FounderData)
library(foundrShiny)

options(shiny.sanitize.errors = FALSE)

# Prewarm small pinned metadata from S3 (no-op on local backend)
FounderData::prewarm_on_boot()
store <- FounderData::foundrStore()

customSettings <- list(
  help      = FounderData::local_path("help.md", must_exist = FALSE),
  condition = "diet",        # study-specific (e.g., "diet", "condition")
  group     = "module",      # study-specific (optional)
  entrykey  = "Founder",     # study-specific (optional)
  dataset   = readRDS(FounderData::local_path("datasets.rds"))
)

title <- "My Founder Study"

ui <- shiny::fluidPage(
  shiny::titlePanel(title),
  shiny::sidebarLayout(
    shiny::sidebarPanel(
      foundrShiny::panelInput("panel"),
      foundrShiny::entryInput("entry")
    ),
    shiny::mainPanel(foundrShiny::panelOutput("panel"))
  )
)

server <- function(input, output, session) {
  entry <- foundrShiny::entryServer("entry", customSettings)
  foundrShiny::panelServer(
    "panel",
    traitData = store, traitSignal = store, traitStats = store,
    customSettings = customSettings, traitModule = store, entry = entry
  )
  session$allowReconnect(TRUE)
}

shiny::shinyApp(ui, server)
```

### Concrete Study-Specific Recipes (in `FounderCalciumStudy`, `FounderDietStudy`, ...)
Each study repo maintains its own `deploy/<AppName>/` directory with:
- Its parameterized `app.R` (title, `customSettings`, optional `FOUNDER_DATA_SUBSET`).
- Its own `renv.lock` and `manifest.json` (tiny git footprint—no `.rds` data files in the deployment folder).
- Its own Posit Connect **Vars** settings pointing `FOUNDER_S3_PREFIX` to its prefix (e.g., `FounderCalciumStudy/`, `FounderDietStudy/`, `FounderLiverDietStudy/`).

---

## 8. Phased Implementation Roadmap & Verification

### Phase 1: Scaffold `byandell-sysgen/FounderTools` Metarepo
- Initialize `byandell-sysgen/FounderTools` with `README.md`, `AGENTS.md`, `docs/` (`architecture.md`, `s3_storage.md`), and generic templates in `deploy/posit_connect/` and `deploy/docker/`.
- Link `FounderTools` from `DocumentTools/github/design.md` (promoting it from *planned* to *active*).
- **Verify**: Markdown link audit (`check-links` skill) and review of template completeness.

### Phase 2: Build `byandell-sysgen/FounderData` R Package
- Create `byandell-sysgen/FounderData` package scaffold (`DESCRIPTION`, `NAMESPACE`, `AGENTS.md`, `R/`, `tests/testthat/`, `inst/scripts/`).
- Implement `R/config.R`, `R/s3_io.R`, `R/s3_cache.R`, `R/data_source.R`, `R/fst_rows.R`, `R/prewarm.R`, `R/data_provider.R`, and `R/build_fst_store.R` with full `roxygen2` docs and explicit `pkg::func()` namespacing.
- Add `inst/scripts/prepare_foundr_fst.R` CLI wrapper.
- Add `tests/testthat/test-data-layer.R` covering config parsing, local backend resolution, disk cache + `filelock` + LRU eviction, `create_fst_rows_index()` / `read_fst_traits()` parity against `dplyr::filter()`, and dual `foundr_store` vs. legacy in-memory accessor parity.
- **Verify**: `devtools::document()`, `devtools::test()`, `devtools::check()` (0 errors, 0 warnings).

### Phase 3: Migrate `foundrShiny` to Consume `FounderData`
- Add `FounderData` to `foundrShiny`'s `DESCRIPTION` (`Imports` and `Remotes`).
- Migrate `foundrSetup.R`, `foundrApp.R`, `panelApp.R`, `mainParApp.R`, `traitOrderApp.R`, `statsApp.R`, `traitTableApp.R`, `corTableApp.R`, `contrastApp.R`, `contrastTableApp.R`, `contrastGroupApp.R`, `timeTableApp.R`, `timeTraitsApp.R`, `aboutApp.R`, and `foundr_helpers.R` to use `FounderData::*` accessors.
- Add `shiny::bindCache()` and `shiny::debounce()` to hot paths.
- Update `foundrShiny` vignettes (`vignettes/devel_guide/data_flow.Rmd`, `data_prep.Rmd`, `deploy.Rmd`) to reference `FounderData` and `FounderTools`.
- **Verify**:
  - `shiny::testServer()` tests verifying identical outputs for legacy in-memory RDS objects vs. `FounderData::foundrStore()` (`backend=local`).
  - Standalone `*App()` smoke tests (`traitApp()`, `corTableApp()`, `contrastApp()`, `statsApp()`, `timeApp()`).
  - `devtools::document()`, `devtools::test()`, `devtools::check()`.

### Phase 4: Pilot Study Migration (`FounderCalciumStudy`)
- In `FounderCalciumStudy`, run `FounderData::foundr_build_fst_store()` on harmonized RDS outputs and sync to `s3://<shared-bucket>/FounderCalciumStudy/`.
- Update `FounderCalciumStudy/deploy/*/app.R` from `FounderTools/deploy/posit_connect/app_template.R` and test locally with both `FOUNDER_DATA_BACKEND=local` and `FOUNDER_DATA_BACKEND=s3`.
- **Verify**:
  - S3 connectivity (`s3_list()`, `s3_head()`, `local_path("manifest.csv")`) and ETag refresh (`FOUNDER_ETAG_CHECK_MODE=always`).
  - Startup time, peak RAM, and first-click vs. cached latency benchmarks against legacy RDS.
  - Posit Connect / Docker deployment smoke test and log verification (`foundr_config`, `prewarm_on_boot`, `s3_get`).

### Phase 5: Scale-Up Study Migration (`FounderDietStudy` & `FounderLiverDietStudy`)
- Apply the validated workflow to `FounderDietStudy`, exercising large omics datasets (`LivRna`, `LivMet`, `PlaMet0`, `PlaMet120`), lazy per-dataset `Module.rds` loading, time traits, and `FOUNDER_DATA_SUBSET` for `FounderLiverDietStudy`.
- Update `foundrHarmony` (optionally adding `FounderData` to `Suggests`) if direct FST store export from harmonization pipelines is desired.
- **Verify**:
  - Full tab-by-tab parity (including **Contrasts → Module/Group** and **Times**) and memory/latency benchmarks on Posit Connect.

---

## 9. Locked Architectural Decisions (Ready for Phase 1)

- **New Repositories & Organization**: `byandell-sysgen/FounderTools` (lightweight metarepo) and `byandell-sysgen/FounderData` (R package).
- **`FounderData` Dependencies**: `fst`, `data.table`, `paws.storage`, `filelock`, and `foundr` in `Imports`; `future`, `future.apply`, `promises`, and `testthat` in `Suggests`.
- **Generic Deployment Templates**: Maintained in `byandell-sysgen/FounderTools/deploy/` (`posit_connect/` and `docker/`), parameterized per study repo.
- **Migration Order**: Pilot on `FounderCalciumStudy` (Phase 4), then scale up to `FounderDietStudy` and `FounderLiverDietStudy` (Phase 5).
