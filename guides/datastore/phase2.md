---
title: "Phase 2: Relocate Layer 2 to foundr & Migrate Consumers"
grand_parent: "Guides"
parent: "dataStore Refactor"
nav_order: 3
---

# Phase 2: Relocate Founder Store Layer to `foundr` & Migrate Consumers

Phase 2 completes the Option 1 clean split by moving Founder-specific Layer 2 (store builder, `foundr_store` S3 class, and dual-mode `get_*()` accessors) from `byandell-sysgen/FounderData` into `byandell-sysgen/foundr` (backed by `byandell/dataStore`), migrating `byandell-sysgen/foundrShiny` and `AttieLab-Systems-Genetics/FounderCalciumStudy`, and updating `AGENTS.md` in `foundr` and `foundrShiny`.

*(See [Prompt, Verification & Plan](plan.md) and [Phase 1: Scaffold & Verify dataStore](phase1.md) for context.)*

---

## 1. Pre-Phase-2 Checkpoints

Before editing `foundr`, `foundrShiny`, or `FounderCalciumStudy`:

1. **Commit, push, and install `byandell/dataStore`** *(manual — see [Phase 1 Section 4](phase1.md#4-next-steps))*:
   - Push `/Users/brianyandell/Documents/GitHub/dataStore` to `https://github.com/byandell/dataStore` so `Remotes: byandell/dataStore` resolves cleanly in `DESCRIPTION` and `rsconnect::writeManifest()`.
   - Install `dataStore` into your local R library:
     ```bash
     Rscript -e 'pak::local_install("/Users/brianyandell/Documents/GitHub/dataStore")'
     # or from GitHub:
     Rscript -e 'pak::pak("byandell/dataStore")'
     ```
2. **Checkpoint `FounderTools`**: Optionally commit and push the `guides/` reorganization (`guides/design/` and `guides/datastore/`).

---

## 2. Relocate Layer 2 into `byandell-sysgen/foundr`

### A. Update `foundr/DESCRIPTION`
- Add `dataStore`, `data.table`, and `fst` to `Imports`.
- Add `Remotes: byandell/dataStore`.
- Add `testthat (>= 3.0.0)` and `withr` to `Suggests`.
- Add `Roxygen: list(markdown = TRUE)` and `Config/testthat/edition: 3`.

### B. Add Founder-Prefix Wrappers & Store Modules in `foundr/R/`
Move and adapt Layer 2 from `FounderData` so all Founder apps keep using `FOUNDER_*` environment variables with **zero breaking changes** to Posit Connect Vars or `.env` files:

1. **`R/foundr_config.R`** *(thin wrappers around `dataStore`)*:
   - `foundr_config(quiet = FALSE)` → delegates to `dataStore::datastore_config(env_prefix = "FOUNDER", quiet = quiet)`.
   - `foundr_config_refresh(quiet = FALSE)` → delegates to `dataStore::datastore_config_refresh(env_prefix = "FOUNDER", quiet = quiet)`.
   - `foundr_local_path(rel_key, must_exist = TRUE)` → delegates to `dataStore::local_path(rel_key, must_exist = must_exist, cfg = foundr_config())`.
   - `foundr_prewarm_on_boot(parallel = TRUE)` → delegates to `dataStore::prewarm_on_boot()` with Founder's pinned root keys (`manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, `help.md`), `sidecar_prefix = "datasets/"`, and `FOUNDER_DATA_SUBSET` filtering.
2. **`R/build_fst_store.R`** *(ported from `FounderData/R/build_fst_store.R`)*:
   - Export `foundr_build_fst_store()`, calling `dataStore::create_fst_rows_index(path, key_col = "trait", compress = compress)` and internal `timetraitsall(tsig)` directly (no external `foundr::` hop needed).
3. **`R/data_provider.R`** *(ported from `FounderData/R/data_provider.R`)*:
   - Export `foundrStore()`, `is_foundr_store()`, `print.foundr_store()`, `get_dataset_names()`, `get_order_terms()`, `get_timetraits()`, `get_trait_stats()`, `get_trait_signal()`, `get_trait_data()`, and `get_trait_module()`.
   - Route file resolution through `dataStore::local_path(..., cfg = foundr_config())` and row slicing through `dataStore::read_fst_rows(..., key_col = "trait", cfg = foundr_config())`.
4. **`inst/scripts/prepare_foundr_fst.R`** *(ported from `FounderData/inst/scripts/prepare_foundr_fst.R`)*:
   - Update `FounderData::foundr_build_fst_store()` → `foundr::foundr_build_fst_store()`.

### C. Add Hermetic Offline Tests & Update `foundr/AGENTS.md`
- Create `tests/testthat.R` and `tests/testthat/test-foundr-store.R` (porting sections 5–6 of `FounderData/tests/testthat/test-data-layer.R`):
  - `foundr_config()` / `FOUNDER_*` delegation to `dataStore`.
  - `foundr_build_fst_store()` with and without `traitModule` / time traits.
  - Dual-mode parity (`foundr_store` vs. legacy in-memory `data.frame`/`list`) across all `get_*()` accessors and `FOUNDER_DATA_SUBSET`.
  - `foundr_prewarm_on_boot()` no-op checks.
- Update `foundr/AGENTS.md` (`agents-craft` skill) to note the `dataStore`-backed FST store layer and `devtools::test()` / `devtools::check()` verification.

### D. Verify `foundr`
```bash
Rscript -e 'devtools::document("../foundr"); devtools::test("../foundr"); devtools::check("../foundr")'
Rscript -e 'pak::local_install("../foundr")'
```
Target: **0 errors, 0 warnings** (install locally before migrating `foundrShiny`).

---

## 3. Migrate `byandell-sysgen/foundrShiny`

### A. Update `foundrShiny/DESCRIPTION`
- Remove `FounderData` from `Imports` and `byandell-sysgen/FounderData` from `Remotes`.
- Keep `foundr` in `Imports` and `byandell-sysgen/foundr` in `Remotes` (since `foundr` imports `dataStore`, `foundrShiny` needs no direct `dataStore` dependency unless calling `dataStore::*` directly; calling `foundr::foundr_local_path()` keeps `foundrShiny` 100% free of direct storage dependencies).

### B. Update Call Sites in `foundrShiny/R/`
Replace `FounderData::*` with `foundr::*` across:
- `R/foundrSetup.R` (`foundr::foundr_config()`, `foundr::foundr_prewarm_on_boot()`, `foundr::foundrStore()`)
- `R/foundrApp.R`, `R/panelApp.R` (`foundr::is_foundr_store()`, roxygen links)
- `R/aboutApp.R` (`foundr::foundr_local_path()`)
- `R/mainParApp.R`, `R/traitOrderApp.R`, `R/statsApp.R`, `R/traitTableApp.R`, `R/corTableApp.R`, `R/contrastApp.R`, `R/contrastTableApp.R`, `R/contrastGroupApp.R`, `R/contrastTimeApp.R`, `R/timeTableApp.R`, `R/timeTraitsApp.R`, `R/foundr_helpers.R` (`foundr::get_*()`, `foundr::is_foundr_store()`)

### C. Update Tests, Vignettes, & `foundrShiny/AGENTS.md`
- Update `tests/testthat/test-founderdata-parity.R` (or rename to `test-foundr-store-parity.R`) to use `foundr::*`.
- Update `vignettes/devel_guide/data_flow.Rmd`, `data_prep.Rmd`, and `deploy.Rmd` to reference `foundr` + `byandell/dataStore`.
- Update `foundrShiny/AGENTS.md` (`agents-craft` skill) to reflect `foundr` + `dataStore` instead of `FounderData`.

### D. Verify `foundrShiny`
```bash
Rscript -e 'devtools::document("../foundrShiny"); devtools::test("../foundrShiny"); devtools::check("../foundrShiny", vignettes = FALSE)'
```
Target: **0 errors, 0 warnings**, and 100% parity tests passing.

---

## 4. Update Pilot Study (`AttieLab-Systems-Genetics/FounderCalciumStudy`)

1. **`deployCalcium/app.R`**:
   - Replace `library(FounderData)` with `library(foundr)` (and `library(foundrShiny)`).
   - Replace `FounderData::prewarm_on_boot()`, `FounderData::foundrStore()`, and `FounderData::local_path(...)` with `foundr::foundr_prewarm_on_boot()`, `foundr::foundrStore()`, and `foundr::foundr_local_path(...)`.
2. **`scripts/build_fst_store.R`**:
   - Replace `FounderData` checks and `FounderData::foundr_build_fst_store(...)` with `foundr` and `foundr::foundr_build_fst_store(...)`.
3. **Local smoke test**:
   ```bash
   cd ../../attie/FounderCalciumStudy
   FOUNDER_DATA_BACKEND=local FOUNDER_DATA_ROOT="$PWD/staging/FounderCalciumStudy" \
     Rscript -e 'shiny::runApp("deployCalcium", port = 3838)'
   ```
4. **Regenerate `deployCalcium/manifest.json`** *(after pushing `byandell/dataStore`, `byandell-sysgen/foundr`, and `byandell-sysgen/foundrShiny`)*:
   ```bash
   Rscript -e 'rsconnect::writeManifest("deployCalcium")'
   ```
   Verify `manifest.json` includes `dataStore` (`GithubUsername: byandell`, `GithubRepo: dataStore`) and no longer lists `FounderData`.

---

## 5. Empirical Execution & Verification Log *(Completed)*

- **`byandell-sysgen/foundr`**:
  - Added `dataStore`, `data.table`, and `fst` to `Imports` (`Remotes: byandell/dataStore`), plus `testthat (>= 3.0.0)` and `withr` to `Suggests`.
  - Added `R/foundr_config.R`, `R/build_fst_store.R`, `R/data_provider.R`, `inst/scripts/prepare_foundr_fst.R`, `tests/testthat.R`, `tests/testthat/test-foundr-store.R`, and updated `AGENTS.md`.
  - Verified with `devtools::document()`, `devtools::test()` (**`[ FAIL 0 | WARN 0 | SKIP 0 | PASS 42 ]`**), and `devtools::check(vignettes = FALSE)` (**0 errors**, 0 new warnings; 4 pre-existing warnings in untouched files). Installed locally via `pak::local_install("../foundr", dependencies = FALSE)`.
- **`byandell-sysgen/foundrShiny`**:
  - Removed `FounderData` from `DESCRIPTION` (`Imports` and `Remotes`).
  - Migrated all `FounderData::*` call sites across `R/*.R`, `inst/shinyApp/TraitData.R`, `tests/testthat/test-founderdata-parity.R`, `vignettes/devel_guide/*.Rmd`, and `AGENTS.md` to `foundr::*` (zero remaining `FounderData` references).
  - Verified with `devtools::document()`, `devtools::test()` (**`[ FAIL 0 | WARN 7 | SKIP 0 | PASS 27 ]`**), and `devtools::check(vignettes = FALSE)` (**`0 errors ✔ | 0 warnings ✔ | 3 notes`**).
- **`AttieLab-Systems-Genetics/FounderCalciumStudy`**:
  - Updated `deployCalcium/app.R` and `scripts/build_fst_store.R` from `FounderData` to `foundr`.
  - Verified local smoke test against `staging/FounderCalciumStudy`: `source("deployCalcium/app.R")$value` returned a valid `shiny.appobj` with `dataStore` loaded, `FounderData` unloaded, and datasets `calcium, protein, basal` resolved via `[dataStore:FOUNDER]`.
  - *Pending manual step*: Commit & push `foundr` and `foundrShiny` to GitHub, then run `rsconnect::writeManifest("deployCalcium")` in `FounderCalciumStudy` so `manifest.json` records `byandell/dataStore` and drops `FounderData`.

---

## 6. Next Steps (Deferred to Phase 3)

- **Phase 3 (Documentation & Cleanup)**: Update `FounderTools` (`suite/`, `storage/`, `deploy/`, `roadmap/`, `AGENTS.md`, `FounderTools.code-workspace`) and `AttieLabData` references using `check-links` and `refactor-docs` skills, run `scripts/check_links.py`, and archive `byandell-sysgen/FounderData` on GitHub.
