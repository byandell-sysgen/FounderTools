---
title: "Migration Roadmap"
nav_order: 4
---

# 6-Phase Migration Roadmap

This roadmap coordinates the transition of the Founder suite from eager monolithic `.rds` loading to a shared S3/FST lazy data layer across `FounderTools`, `byandell/dataStore`, `foundr`, `foundrShiny`, `foundrHarmony`, and study repositories.

## Overview

```mermaid
flowchart LR
  P1["Phase 1: FounderTools Metarepo"] --> P2["Phase 2: dataStore & foundr Store Layer"]
  P2 --> P3["Phase 3: foundrShiny Migration"]
  P3 --> P4["Phase 4: FounderCalciumStudy Pilot"]
  P4 --> P5["Phase 5: FounderDietStudy Scale-Up"]
  P5 --> P6["Phase 6: S3 & Posit Connect Rollout"]
```

## Phase 1: Scaffold `byandell-sysgen/FounderTools` Metarepo *(Completed)*

- Initialize `byandell-sysgen/FounderTools` with `_config.yml`, `README.md`, `AGENTS.md`, `suite/`, `storage/`, `deploy/posit_connect/`, `deploy/docker/`, and `roadmap/`.
- Enable GitHub Pages from branch `main` (`/`) at `https://byandell-sysgen.github.io/FounderTools/`.
- Optionally update `DocumentTools/github/design.md` to promote `FounderTools` from *(planned)* to *(active)*.
- **Verify**: Markdown link audit (`check-links` skill), single `# H1` and 3-level Just-the-Docs frontmatter check (`refactor-docs` conventions), and study-agnostic template audit.

## Phase 2: Build S3/FST Data Layer (`byandell/dataStore` + `byandell-sysgen/foundr`) *(Completed — Refactored from `FounderData`)*

- Initially scaffolded as `byandell-sysgen/FounderData`, then cleanly split into two layers (see [dataStore Refactor Guides](../guides/datastore/README.md)):
  - **`byandell/dataStore`**: Domain-agnostic local/S3 key resolution, per-PID `paws.storage` I/O, multi-process `filelock` LRU disk cache, `create_fst_rows_index()` / `read_fst_rows()`, and `prewarm_on_boot()` (pure CRAN dependencies; **74 passed**, `0 errors | 0 warnings | 0 notes`).
  - **`byandell-sysgen/foundr`**: Founder-specific `foundr_config()`, `foundr_local_path()`, `foundr_prewarm_on_boot()`, `foundrStore()`, dual-mode `get_trait_*()` accessors, `foundr_build_fst_store()`, and `inst/scripts/prepare_foundr_fst.R` (**42 passed**, `0 errors`).

## Phase 3: Migrate `byandell-sysgen/foundrShiny` to Consume Lazy `foundr_store` *(Completed)*

- Migrated `foundrSetup.R`, `inst/shinyApp/TraitData.R`, `foundrApp.R`, `panelApp.R`, `mainParApp.R`, `traitOrderApp.R`, `statsApp.R`, `traitTableApp.R`, `corTableApp.R`, `contrastApp.R`, `contrastTableApp.R`, `contrastGroupApp.R`, `contrastTimeApp.R`, `timeTableApp.R`, `timeTraitsApp.R`, `aboutApp.R`, and `foundr_helpers.R` to call `foundr::get_*()` / `foundr::foundrStore()` (backed by `byandell/dataStore`) while preserving 100% legacy in-memory RDS compatibility.
- Added session-scoped `shiny::bindCache(..., cache = "session")` on hot reactives (`trait_table`, `cors_table`, `contrast_table`) and 300 ms `shiny::debounce()` on slider inputs (`volsd`, `volvert`, `height`).
- Updated `foundrShiny` developer vignettes (`data_flow.Rmd`, `data_prep.Rmd`, `deploy.Rmd`) and `AGENTS.md` to reference `foundr` + `dataStore` and `FounderTools`.
- **Verified**: `tests/testthat/test-founderdata-parity.R` (**27 passed, 0 failed**), standalone `*App()` smoke tests, `devtools::document()`, and `devtools::check(vignettes = FALSE)` (**0 errors, 0 warnings**). See [Phase 3 Guide](../guides/design/phase3.md) and [dataStore Phase 2 Guide](../guides/datastore/phase2.md).

## Phase 4: Pilot Study Migration (`AttieLab-Systems-Genetics/FounderCalciumStudy`) *(Local Complete; S3 Deferred to Phase 6)*

- Built local staged FST store (`staging/FounderCalciumStudy/`, `9.2 MB`), migrated `deployCalcium/app.R` to `foundr` + `dataStore`, generated zero-data `manifest.json` (`340 KB`), and verified row-for-row local parity and benchmarks (boot `-34%`, cached queries `8×` faster). See [Phase 4 Guide](../guides/design/phase4.md).

## Phase 5: Scale-Up Study Migration (`AttieLab-Systems-Genetics/FounderDietStudy`) *(Local Complete; S3 Deferred to Phase 6)*

- Built local staged FST store (`staging/FounderDietStudy/`, `681 MB` across 11 datasets including 19.84M-row `LivIso`, 8 lazy `Module.rds` WGCNA stores, and 3,245 indexed time traits), migrated `deploy/FounderDietStudy/app.R` (`deploy/FounderLiverDietStudy` deprecated), generated zero-data `manifest.json` (`360 KB`), and verified row-for-row parity, `FOUNDER_DATA_SUBSET`, and benchmarks (boot `38.6 s` → `0.75 s`, post-boot RSS `1,890 MB` → `211 MB`, first `LivRna` query `3,196 ms` → `50 ms`). See [Phase 5 Guide](../guides/design/phase5.md).

## Phase 6: Shared S3 Rollout, Posit Connect Deployment & Suite Wrap-Up *(Pending Read-Only S3 Keys)*

- Push upstream package/study commits and upload staged FST stores to shared S3 prefixes (`FounderCalciumStudy/` and `FounderDietStudy/`).
- Verify S3 connectivity, `FOUNDER_ETAG_CHECK_MODE=always` refresh, `FOUNDER_CACHE_MAX_GB` LRU eviction, and cold/warm S3 benchmarks.
- Configure Posit Connect **Vars**, publish both apps via git-backed `manifest.json`, optionally validate Docker & `foundrHarmony` `Suggests: foundr`, and update live app links across `FounderTools`. See [Phase 6 Guide](../guides/design/phase6.md).

## Related Pages

- [Architecture & Data Flow](../suite/architecture.md)
- [S3 Bucket Layout & Config](../storage/s3_layout.md)
- [Data Preparation & Sync](../storage/data_prep.md)
- [Deployment Templates](../deploy/README.md)
- [Guides](../guides/README.md)
