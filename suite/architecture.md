---
title: "Architecture & Data Flow"
parent: "Founder Suite"
nav_order: 1
---

# Architecture & Data Flow

The Founder ecosystem separates core statistics, lazy storage I/O, Shiny UI, harmonization, study deployments, and suite-level coordination into focused repositories so each R package stays `devtools::check()`-clean and free of mission creep.

## Multi-Repository Dependency Graph

```mermaid
flowchart TB
  subgraph META["FounderTools (Metarepo / Coordination Hub)"]
    DOCS["Suite Architecture, S3 Conventions & AGENTS.md"]
    TMPL["Generic Deployment Templates (Posit Connect & Docker)"]
  end

  subgraph PKGS["R Packages (byandell & byandell-sysgen)"]
    DATA["dataStore (Generic local/S3 I/O, LRU cache, FST row slicing)"]
    FOUNDR["foundr (Analysis, plotting, foundrStore & FST store builder)"]
    HARM["foundrHarmony (Data harmonization)"]
    SHINY["foundrShiny (Shiny modules & bslib UI)"]
  end

  subgraph STUDIES["Study Deployment Repos (AttieLab-Systems-Genetics/Founder*)"]
    CALC["FounderCalciumStudy (Pilot)"]
    DIET["FounderDietStudy & FounderLiverDietStudy"]
  end

  FOUNDR --> DATA
  HARM -.->|"optional: build FST stores"| FOUNDR
  SHINY --> FOUNDR
  CALC --> SHINY
  CALC --> FOUNDR
  DIET --> SHINY
  DIET --> FOUNDR
  META -.->|"coordinates docs, templates & conventions"| PKGS
  META -.->|"templates & S3 vars"| STUDIES
```

## Responsibility Matrix

| Responsibility | `FounderTools` (Metarepo) | `dataStore` (R Package) | `foundr` (R Package) | `foundrShiny` (R Package) | `foundrHarmony` (R Package) | Study Repos (`FounderCalciumStudy`, `FounderDietStudy`, ...) |
| --- | --- | --- | --- | --- | --- | --- |
| **Suite Coordination & Docs** | Cross-repo architecture, dependency map, shared S3/IAM docs, `AGENTS.md`, roadmap. | Package-level docs for generic storage/cache/FST API. | Package-level docs for analysis & Founder store API. | Package-level docs for Shiny modules. | Package-level docs for harmonization. | Study-specific README and analysis notes. |
| **Data Abstraction Layer** | Documents env var and prefix conventions. | Provides `datastore_config()`, `local_path()`, `s3_io`, `s3_cache`, `read_fst_rows()`, `prewarm_on_boot()`. | Provides `foundr_config()`, `foundr_local_path()`, `foundr_prewarm_on_boot()`, `foundrStore()`, and `get_trait_*()`. | Consumes `foundr::get_trait_*()` inside Shiny modules; stays storage-agnostic. | — | Calls `foundr::foundr_prewarm_on_boot()` and `foundr::foundrStore()` in `app.R`. |
| **Data Preparation** | Documents staging-to-S3 sync workflow. | Provides `create_fst_rows_index()`. | Provides `foundr_build_fst_store()` and generic CLI (`inst/scripts/prepare_foundr_fst.R`). | — | Runs harmonization; may call `foundr::foundr_build_fst_store()`. | Runs study harmonization, builds FST store, syncs to its S3 prefix. |
| **Deployment Recipes** | Maintains generic `deploy/posit_connect/` and `deploy/docker/` templates and `.env.example`. | — | — | Keeps only minimal local example app (`inst/shinyApp/`). | — | Maintains concrete `deploy/<AppName>/app.R`, `renv.lock`, `manifest.json`, and Connect Vars / `.env`. |
| **S3 Prefix & Scoping** | Documents shared bucket layout. | Reads `<PREFIX>_S3_PREFIX` and optional `<PREFIX>_DATA_SUBSET` from env vars (no hardcoded studies). | Binds `env_prefix = "FOUNDER"` (`FOUNDER_*` env vars). | — | — | Sets its own prefix (e.g., `FounderCalciumStudy/`, `FounderDietStudy/`, `FounderLiverDietStudy/`) and `customSettings`. |

## Lazy FST / S3 Data Flow

Rather than eagerly loading monolithic `.rds` tables (`traitData`, `traitSignal`, `traitStats`, `traitModule`) into RAM at startup, `foundrShiny` modules query `foundr::get_trait_*()` accessors that transparently support both legacy in-memory objects and lazy `foundr_store` objects backed by `dataStore`:

```mermaid
flowchart TD
    Module["foundrShiny Module (traitTableServer, corTableServer, etc.)"] --> Provider["foundr::R/data_provider.R (get_trait_data / get_trait_signal / get_trait_stats / get_trait_module)"]
    Provider -->|"Legacy in-memory df/list"| DirectMem["Filter existing R object"]
    Provider -->|"Lazy foundr_store"| FstSlice["dataStore::R/fst_rows.R (read_fst_rows via *_rows.fst)"]
    FstSlice --> LocalPath["dataStore::R/data_source.R (local_path / data_exists)"]
    LocalPath -->|"FOUNDER_DATA_BACKEND = local"| LocalFS["Read from FOUNDER_DATA_ROOT"]
    LocalPath -->|"FOUNDER_DATA_BACKEND = s3"| Cache["dataStore::R/s3_cache.R (filelock + .datastore_cache_index.rds + LRU)"]
    Cache -->|"Miss or stale ETag"| S3IO["dataStore::R/s3_io.R (per-PID paws.storage::s3 client)"]
    S3IO --> Bucket["Shared S3 Bucket (FOUNDER_S3_PREFIX)"]
```

Key design properties:

- **Fast boot**: `foundr::foundr_prewarm_on_boot()` delegates to `dataStore::prewarm_on_boot()` to fetch and pin only tiny metadata files (`manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, optional `help.md`) plus `*_rows.fst` sidecars.
- **O(1) trait slicing**: Per-dataset `Data.fst` and `Signal.fst` files are sorted by `trait` and paired with `*_rows.fst` sidecars (`trait`, `.row_min`, `.row_max`) so `dataStore::read_fst_rows()` reads only the coalesced row ranges for selected traits.
- **Backward compatibility**: All `foundr::get_*()` helpers accept either a `foundr_store` or legacy in-memory `data.frame`/`list` objects so standalone `*App()` harnesses continue to work unchanged.

## Package Dependencies (`DESCRIPTION`)

| Package | `Imports` Additions | `Suggests` Additions | Rationale |
| --- | --- | --- | --- |
| **`dataStore`** | `fst`, `data.table`, `paws.storage`, `filelock` | `dplyr`, `future`, `future.apply`, `promises`, `testthat`, `withr` | Pure CRAN dependencies; 100% domain-agnostic and reusable across Founder apps, `AttieLab-QTL-Viewer`, and other R projects. |
| **`foundr`** | `dataStore` (`Remotes: byandell/dataStore`), `fst`, `data.table` | `testthat`, `withr` | Keeps Founder writer (`foundr_build_fst_store()`) and reader (`foundrStore()`, `get_trait_*()`) version-locked; ensures `rsconnect::writeManifest()` captures `dataStore` and S3 dependencies automatically. |
| **`foundrShiny`** | `foundr` (`Remotes: byandell-sysgen/foundr`) | `testthat`, `withr` | Stays free of direct S3, FST, or cache-locking dependencies; only consumes `foundr::*` accessors. |
| **`foundrHarmony`** | *(unchanged)* | `foundr` (`Remotes: byandell-sysgen/foundr`) | Optional direct FST store export via `foundr::foundr_build_fst_store()`. |

## Next Steps

- Review package roles in [Packages & Study Repos](packages.md).
- See [S3 Bucket Layout & Config](../storage/s3_layout.md) for the on-disk and S3 schema.
- See [Migration Roadmap](../roadmap/README.md) for the phased rollout schedule.
