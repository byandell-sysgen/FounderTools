---
title: "Packages & Study Repos"
parent: "Founder Suite"
nav_order: 2
---

# Packages & Study Repos

The Founder suite uses a clean organization split: reusable R packages (`foundr*`) and the coordination metarepo (`FounderTools`) live under **`byandell-sysgen`**, while study-specific harmonization and deployment repositories (`Founder*`) live under **`AttieLab-Systems-Genetics`**.

## Core R Packages (`byandell-sysgen`)

### `foundr`
- **Repository**: [byandell-sysgen/foundr](https://github.com/byandell-sysgen/foundr)
- **Role**: Core statistical analysis, strain/sex/condition contrasts, correlation helpers (`bestcor()`), time-series trait summaries (`timetraitsall()`, `traitTimes()`), and plotting functions (`traitSolos()`, etc.).
- **Boundary**: Pure analysis and visualization; no Shiny UI and no S3/cloud I/O.

### `FounderData` *(Planned — Phase 2)*
- **Repository**: `byandell-sysgen/FounderData`
- **Role**: Backend-agnostic data abstraction layer and FST store builder.
- **Key modules**:
  - `R/config.R` — `foundr_config()` / `foundr_config_refresh()` resolving `FOUNDER_*` and `AWS_*` env vars.
  - `R/s3_io.R` — Per-PID `paws.storage::s3()` client with atomic downloads and exponential backoff.
  - `R/s3_cache.R` — Multi-process safe LRU disk cache using `filelock` and `.foundr_cache_index.rds`.
  - `R/data_source.R` — `local_path()`, `data_exists()`, `resolve_data_path()` dispatching between `local` and `s3`.
  - `R/fst_rows.R` — `create_fst_rows_index()` and `read_fst_traits()` for O(1) row-range slicing.
  - `R/prewarm.R` — `prewarm_on_boot()` for pinning metadata and prefetching row indexes.
  - `R/data_provider.R` — `foundrStore()` (`foundr_store` S3 class) and dual-mode `get_trait_*()` accessors.
  - `R/build_fst_store.R` & `inst/scripts/prepare_foundr_fst.R` — Generic FST store writer and CLI wrapper.

### `foundrShiny`
- **Repository**: [byandell-sysgen/foundrShiny](https://github.com/byandell-sysgen/foundrShiny)
- **Role**: Modular Shiny application components (`panelServer`, `mainParServer`, `traitTableServer`, `corTableServer`, `contrastServer`, `timeServer`, `statsServer`, `aboutServer`, etc.) built with `bslib`.
- **Boundary**: Consumes `FounderData::get_*()` accessors while preserving backward compatibility with in-memory RDS objects; keeps only a minimal local example app in `inst/shinyApp/`.

### `foundrHarmony`
- **Repository**: [byandell-sysgen/foundrHarmony](https://github.com/byandell-sysgen/foundrHarmony)
- **Role**: Harmonization pipelines that standardize raw multi-omics datasets into `traitData`, `traitSignal`, `traitStats`, and optional `traitModule` structures.
- **Boundary**: Optionally suggests `FounderData` so harmonization workflows can emit FST stores directly without pulling in Shiny dependencies.

## Study Repositories (`AttieLab-Systems-Genetics`)

Study repositories remain decoupled from package internals. Each study repo owns its harmonization scripts, S3 prefix, `customSettings`, `renv.lock`, `manifest.json`, and concrete `deploy/<AppName>/app.R`.

### `FounderCalciumStudy` *(Phase 4 Pilot)*
- **Repository**: [AttieLab-Systems-Genetics/FounderCalciumStudy](https://github.com/AttieLab-Systems-Genetics/FounderCalciumStudy)
- **S3 Prefix**: `FounderCalciumStudy/`
- **Datasets**: Compact study (`calcium`, `protein`, `basal`, no `Module.rds`) used to validate the end-to-end FST build, S3 sync, `FounderData` + `foundrShiny` integration, and Posit Connect / Docker deployment.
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
