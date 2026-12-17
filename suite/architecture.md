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

  subgraph PKGS["R Packages (byandell-sysgen/foundr*)"]
    FOUNDR["foundr (Core analysis & plotting)"]
    DATA["FounderData (S3/local I/O, LRU cache, FST slicing, store builder)"]
    HARM["foundrHarmony (Data harmonization)"]
    SHINY["foundrShiny (Shiny modules & bslib UI)"]
  end

  subgraph STUDIES["Study Deployment Repos (AttieLab-Systems-Genetics/Founder*)"]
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

## Responsibility Matrix

| Responsibility | `FounderTools` (Metarepo) | `FounderData` (R Package) | `foundrShiny` (R Package) | `foundrHarmony` (R Package) | Study Repos (`FounderCalciumStudy`, `FounderDietStudy`, ...) |
| --- | --- | --- | --- | --- | --- |
| **Suite Coordination & Docs** | Cross-repo architecture, dependency map, shared S3/IAM docs, `AGENTS.md`, roadmap. | Package-level `roxygen2` / `pkgdown` docs for storage API. | Package-level docs for Shiny modules. | Package-level docs for harmonization. | Study-specific README and analysis notes. |
| **Data Abstraction Layer** | Documents env var and prefix conventions. | Provides `foundr_config()`, `local_path()`, `s3_io`, `s3_cache`, `fst_rows`, `prewarm_on_boot()`, `foundrStore()`, and `get_trait_*()`. | Consumes `FounderData::get_trait_*()` inside Shiny modules; stays storage-agnostic. | — | Calls `FounderData::prewarm_on_boot()` and `FounderData::foundrStore()` in `app.R`. |
| **Data Preparation** | Documents staging-to-S3 sync workflow. | Provides `foundr_build_fst_store()` and generic CLI (`inst/scripts/prepare_foundr_fst.R`). | — | Runs harmonization; may call `FounderData::foundr_build_fst_store()`. | Runs study harmonization, builds FST store, syncs to its S3 prefix. |
| **Deployment Recipes** | Maintains generic `deploy/posit_connect/` and `deploy/docker/` templates and `.env.example`. | — | Keeps only minimal local example app (`inst/shinyApp/`). | — | Maintains concrete `deploy/<AppName>/app.R`, `renv.lock`, `manifest.json`, and Connect Vars / `.env`. |
| **S3 Prefix & Scoping** | Documents shared bucket layout. | Reads `FOUNDER_S3_PREFIX` and optional `FOUNDER_DATA_SUBSET` from env vars (no hardcoded studies). | — | — | Sets its own prefix (e.g., `FounderCalciumStudy/`, `FounderDietStudy/`, `FounderLiverDietStudy/`) and `customSettings`. |

## Lazy FST / S3 Data Flow

Rather than eagerly loading monolithic `.rds` tables (`traitData`, `traitSignal`, `traitStats`, `traitModule`) into RAM at startup, `foundrShiny` modules query `FounderData::get_trait_*()` accessors that transparently support both legacy in-memory objects and lazy `foundr_store` objects:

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

Key design properties:

- **Fast boot**: `prewarm_on_boot()` fetches and pins only tiny metadata files (`manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, optional `help.md`) plus optional `*_rows.fst` sidecars.
- **O(1) trait slicing**: Per-dataset `Data.fst` and `Signal.fst` files are sorted by `trait` and paired with `*_rows.fst` sidecars (`trait`, `.row_min`, `.row_max`) so `fst::read_fst(..., from = ..., to = ...)` reads only the selected traits.
- **Backward compatibility**: All `FounderData::get_*()` helpers accept either a `foundr_store` or legacy in-memory `data.frame`/`list` objects so standalone `*App()` harnesses continue to work unchanged.

## Package Dependencies (`DESCRIPTION`)

| Package | `Imports` Additions | `Suggests` Additions | Rationale |
| --- | --- | --- | --- |
| **`FounderData`** | `fst`, `data.table`, `paws.storage`, `filelock`, `foundr` | `future`, `future.apply`, `promises`, `testthat` | Keeps writer and reader schemas version-locked; ensures `rsconnect::writeManifest()` and `renv::snapshot()` automatically capture S3 dependencies in every study repo. |
| **`foundrShiny`** | `FounderData` (`Remotes: byandell-sysgen/FounderData`) | *(none)* | Stays free of direct S3, FST, or cache-locking dependencies; only consumes `FounderData::*` accessors. |
| **`foundrHarmony`** | *(unchanged)* | `FounderData` (`Remotes: byandell-sysgen/FounderData`) | Optional direct FST store export without pulling in `shiny`, `plotly`, or `DT`. |

## Next Steps

- Review package roles in [Packages & Study Repos](packages.md).
- See [S3 Bucket Layout & Config](../storage/s3_layout.md) for the on-disk and S3 schema.
- See [Migration Roadmap](../roadmap/README.md) for the phased rollout schedule.
