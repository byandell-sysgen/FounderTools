---
title: "Migration Roadmap"
nav_order: 4
---

# 5-Phase Migration Roadmap

This roadmap coordinates the transition of the Founder suite from eager monolithic `.rds` loading to a shared S3/FST lazy data layer across `FounderTools`, `FounderData`, `foundrShiny`, `foundrHarmony`, and study repositories.

## Overview

```mermaid
flowchart LR
  P1["Phase 1: FounderTools Metarepo"] --> P2["Phase 2: FounderData Package"]
  P2 --> P3["Phase 3: foundrShiny Migration"]
  P3 --> P4["Phase 4: FounderCalciumStudy Pilot"]
  P4 --> P5["Phase 5: FounderDietStudy Scale-Up"]
```

## Phase 1: Scaffold `byandell-sysgen/FounderTools` Metarepo *(Completed)*

- Initialize `byandell-sysgen/FounderTools` with `_config.yml`, `README.md`, `AGENTS.md`, `suite/`, `storage/`, `deploy/posit_connect/`, `deploy/docker/`, and `roadmap/`.
- Enable GitHub Pages from branch `main` (`/`) at `https://byandell-sysgen.github.io/FounderTools/`.
- Optionally update `DocumentTools/github/design.md` to promote `FounderTools` from *(planned)* to *(active)*.
- **Verify**: Markdown link audit (`check-links` skill), single `# H1` and 3-level Just-the-Docs frontmatter check (`refactor-docs` conventions), and study-agnostic template audit.

## Phase 2: Build `byandell-sysgen/FounderData` R Package *(Completed)*

- Create package scaffold (`DESCRIPTION`, `NAMESPACE`, `AGENTS.md`, `R/`, `tests/testthat/`, `inst/scripts/`).
- Add `fst`, `data.table`, `paws.storage`, `filelock`, and `foundr` to `Imports`; `future`, `future.apply`, `promises`, and `testthat` to `Suggests`.
- Implement `R/config.R`, `R/s3_io.R`, `R/s3_cache.R`, `R/data_source.R`, `R/fst_rows.R`, `R/prewarm.R`, `R/data_provider.R`, `R/build_fst_store.R`, and `inst/scripts/prepare_foundr_fst.R` with full `roxygen2` docs and explicit `pkg::func()` namespacing.
- Add `tests/testthat/test-data-layer.R` covering config parsing, local backend resolution, disk cache + `filelock` + LRU eviction, `create_fst_rows_index()` / `read_fst_traits()` parity against `dplyr::filter()`, and dual `foundr_store` vs. legacy in-memory accessor parity.
- **Verify**: `devtools::document()`, `devtools::test()`, `devtools::check()` (0 errors, 0 warnings).

## Phase 3: Migrate `byandell-sysgen/foundrShiny` to Consume `FounderData`

- Add `FounderData` to `foundrShiny` `DESCRIPTION` (`Imports` and `Remotes: byandell-sysgen/FounderData`).
- Migrate `foundrSetup.R`, `foundrApp.R`, `panelApp.R`, `mainParApp.R`, `traitOrderApp.R`, `statsApp.R`, `traitTableApp.R`, `corTableApp.R`, `contrastApp.R`, `contrastTableApp.R`, `contrastGroupApp.R`, `timeTableApp.R`, `timeTraitsApp.R`, `aboutApp.R`, and `foundr_helpers.R` to call `FounderData::get_*()` while preserving legacy in-memory RDS compatibility.
- Add `shiny::bindCache()` on hot reactives (`cors_table`, `contrast_table`, `trait_table`) and `shiny::debounce()` on slider inputs.
- Update `foundrShiny` developer vignettes to reference `FounderData` and `FounderTools`.
- **Verify**: `shiny::testServer()` parity tests (legacy RDS vs. `FounderData::foundrStore()`), standalone `*App()` smoke tests, and `devtools::check()`.

## Phase 4: Pilot Study Migration (`AttieLab-Systems-Genetics/FounderCalciumStudy`)

- Run `FounderData::foundr_build_fst_store()` on harmonized RDS outputs and sync to `s3://<SHARED_BUCKET>/FounderCalciumStudy/`.
- Parameterize `FounderCalciumStudy/deploy/*/app.R` from [Posit Connect Deployment](../deploy/posit_connect/README.md) and test locally with both `FOUNDER_DATA_BACKEND=local` and `FOUNDER_DATA_BACKEND=s3`.
- **Verify**: S3 connectivity (`s3_list()`, `s3_head()`, `local_path("manifest.csv")`), ETag refresh (`FOUNDER_ETAG_CHECK_MODE=always`), startup/RAM/latency benchmarks vs. legacy RDS, and Posit Connect / Docker deployment smoke test.

## Phase 5: Scale-Up Study Migration (`AttieLab-Systems-Genetics/FounderDietStudy`)

- Apply the validated workflow to `FounderDietStudy` and `FounderLiverDietStudy`, exercising large omics datasets (`LivRna`, `LivMet`, `PlaMet0`, `PlaMet120`), lazy per-dataset `Module.rds`, time-series traits, and `FOUNDER_DATA_SUBSET`.
- Optionally add `FounderData` to `foundrHarmony` `Suggests` for direct FST store export from harmonization pipelines.
- **Verify**: Tab-by-tab parity (including **Contrasts → Module/Group** and **Times**) and memory/latency benchmarks on Posit Connect.

## Related Pages

- [Architecture & Data Flow](../suite/architecture.md)
- [S3 Bucket Layout & Config](../storage/s3_layout.md)
- [Data Preparation & Sync](../storage/data_prep.md)
- [Deployment Templates](../deploy/README.md)
- [Guides](../guides/README.md)
