---
title: "Packages & Study Repos"
parent: "Founder Suite"
nav_order: 2
---

# Packages & Study Repos

The Founder suite uses a clean organization split: reusable R packages (`foundr*`) and the coordination metarepo (`FounderTools`) live under **`byandell-sysgen`**, while study-specific harmonization and deployment repositories (`Founder*`) live under **`AttieLab-Systems-Genetics`**.

## Core R Packages (`byandell` & `byandell-sysgen`)

### `dataStore`
- **Repository**: [byandell/dataStore](https://github.com/byandell/dataStore)
- **Role**: Domain-agnostic local/S3 data abstraction layer with multi-process LRU disk caching and O(1) FST row-index sidecar slicing.
- **Key modules**:
  - `R/config.R` — `datastore_config()` / `datastore_config_refresh()` resolving `<PREFIX>_*` (default `DATASTORE_*`, or custom prefixes such as `FOUNDER_*` or `QTLAPP_*`) and `AWS_*` env vars.
  - `R/s3_io.R` — Per-PID `paws.storage::s3()` client with atomic downloads and exponential backoff.
  - `R/s3_cache.R` — Multi-process safe LRU disk cache using `filelock` and `.datastore_cache_index.rds`.
  - `R/data_source.R` — `local_path()`, `data_exists()`, `as_rel_key()`, `resolve_data_path()` dispatching between `local` and `s3`.
  - `R/fst_rows.R` — `create_fst_rows_index()` and `read_fst_rows()` for O(1) coalesced row-range slicing.
  - `R/prewarm.R` — `prewarm_on_boot()` for pinning metadata and prefetching sidecar indexes.
- **Boundary**: Pure CRAN dependencies; zero Founder-specific schemas or Shiny UI.

### `foundr`
- **Repository**: [byandell-sysgen/foundr](https://github.com/byandell-sysgen/foundr)
- **Role**: Core statistical analysis, strain/sex/condition contrasts, correlation helpers (`bestcor()`), time-series trait summaries (`timetraitsall()`, `traitTimes()`), plotting functions (`traitSolos()`, etc.), and the Founder-specific FST store layer backed by `dataStore`.
- **Store modules**:
  - `R/foundr_config.R` — `foundr_config()`, `foundr_config_refresh()`, `foundr_local_path()`, and `foundr_prewarm_on_boot()` delegating to `dataStore` with `env_prefix = "FOUNDER"`.
  - `R/data_provider.R` — `foundrStore()` (`foundr_store` S3 class) and dual-mode `get_dataset_names()`, `get_order_terms()`, `get_timetraits()`, `get_trait_stats()`, `get_trait_signal()`, `get_trait_data()`, and `get_trait_module()`.
  - `R/build_fst_store.R` & `inst/scripts/prepare_foundr_fst.R` — Founder FST store writer and CLI wrapper.

### `foundrShiny`
- **Repository**: [byandell-sysgen/foundrShiny](https://github.com/byandell-sysgen/foundrShiny)
- **Role**: Modular Shiny application components (`panelServer`, `mainParServer`, `traitTableServer`, `corTableServer`, `contrastServer`, `timeServer`, `statsServer`, `aboutServer`, etc.) built with `bslib`.
- **Boundary**: Consumes `foundr::get_*()` accessors while preserving backward compatibility with in-memory RDS objects; keeps only a minimal local example app in `inst/shinyApp/` and stays free of direct S3/FST dependencies.

### `foundrHarmony`
- **Repository**: [byandell-sysgen/foundrHarmony](https://github.com/byandell-sysgen/foundrHarmony)
- **Role**: Harmonization pipelines that standardize raw multi-omics datasets into `traitData`, `traitSignal`, `traitStats`, and optional `traitModule` structures.
- **Boundary**: Optionally calls `foundr::foundr_build_fst_store()` so harmonization workflows can emit FST stores directly.

## Study Repositories (`AttieLab-Systems-Genetics`)

Study repositories remain decoupled from package internals. Each study repo owns its harmonization scripts, S3 prefix, `customSettings`, `renv.lock`, `manifest.json`, and concrete `deploy/<AppName>/app.R`.

### `FounderCalciumStudy` *(Phase 4 Pilot)*
- **Repository**: [AttieLab-Systems-Genetics/FounderCalciumStudy](https://github.com/AttieLab-Systems-Genetics/FounderCalciumStudy)
- **S3 Prefix**: `FounderCalciumStudy/`
- **Datasets**: Compact study (`calcium`, `protein`, `basal`, no `Module.rds`) used to validate the end-to-end FST build, S3 sync, `dataStore` + `foundr` + `foundrShiny` integration, and Posit Connect / Docker deployment.
- **Live App**: *Placeholder — link will be added after Phase 4 deployment.*

### `FounderDietStudy` *(Phase 5 Scale-Up)*
- **Repository**: [AttieLab-Systems-Genetics/FounderDietStudy](https://github.com/AttieLab-Systems-Genetics/FounderDietStudy)
- **S3 Prefixes**: `FounderDietStudy/` and `FounderLiverDietStudy/` (or subsetted via `FOUNDER_DATA_SUBSET`).
- **Datasets**: Large multi-omics datasets (`Physio`, `LivRna`, `LivMet`, `PlaMet0`, `PlaMet120`, etc.), WGCNA `Module.rds` per dataset, and time-series traits.
- **Live Apps**: *Placeholders — links will be added after Phase 5 deployments.*

## Related Pages

- [Architecture & Data Flow](architecture.md)
- [Data Preparation & Sync](../storage/data_prep.md)
- [Deployment Templates](../deploy/README.md)
