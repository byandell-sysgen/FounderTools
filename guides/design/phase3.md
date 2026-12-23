---
title: "Phase 3: foundrShiny Migration"
grand_parent: "Guides"
parent: "Design & Migration"
nav_order: 4
---

# Phase 3: Migrate `byandell-sysgen/foundrShiny` to Consume `FounderData`

> [!NOTE]
> **Historical Record (`FounderData` → `foundr` + `dataStore`)**: Phase 3 initially wired `foundrShiny` to the intermediate `byandell-sysgen/FounderData` package. In [dataStore Phase 2](../datastore/phase2.md), those calls were migrated to `foundr::*` (backed by [`byandell/dataStore`](https://github.com/byandell/dataStore)), removing `FounderData` from `foundrShiny/DESCRIPTION`. This page is preserved as the historical Phase 3 implementation log; for the current API boundary, see [Architecture & Data Flow](../../suite/architecture.md) and [dataStore Phase 2](../datastore/phase2.md).

Phase 3 refactors `byandell-sysgen/foundrShiny` to consume the lazy S3/FST data layer provided by `byandell-sysgen/FounderData` (completed in [phase2.md](./phase2.md)) while preserving **100% backward compatibility** with legacy in-memory `traitData`, `traitSignal`, `traitStats`, and `traitModule` objects.

Keeping `foundrShiny` strictly storage-agnostic ensures:
1. **Zero cloud/storage bloat in `foundrShiny`**: no direct `paws.storage`, `fst`, `data.table`, or `filelock` dependencies—only `FounderData::*` calls.
2. **Seamless dual-mode operation**: both `foundrServer()` and direct `panelServer()` / standalone `*App()` callers accept either a `FounderData::foundrStore()` object (`foundr_store`) or legacy in-memory data frames/lists without changing existing module signatures.
3. **Snappier UI**: boot reads only tiny pinned metadata (`manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`), trait views read only contiguous FST row slices, and hot reactives use `shiny::bindCache()` and `shiny::debounce()`.

*(See [design.md](./design.md), [phase2.md](./phase2.md), [Architecture & Data Flow](../../suite/architecture.md), and [Migration Roadmap](../../roadmap/README.md) for suite-wide context.)*

---

## 1. Pre-Phase-3 Checkpoints & Workspace Setup

Before modifying `foundrShiny`:

1. **Commit & Push `FounderTools` and `FounderData`** *(manual)*:
   - Push `byandell-sysgen/FounderData` to GitHub so `Remotes: byandell-sysgen/FounderData` in `foundrShiny/DESCRIPTION` resolves cleanly (and install `FounderData` into your local R library via `devtools::install("../FounderData")`).
   - Commit and push `byandell-sysgen/FounderTools` so the `FounderData` / `FOUNDER_*` docs and `guides/design/phase1.md`–`phase3.md` are checkpointed.
2. **Open the Multi-Folder Workspace**:
   - Open [FounderTools.code-workspace](../../FounderTools.code-workspace) in Antigravity IDE / VS Code so `FounderTools`, `FounderData`, `foundr`, `foundrShiny`, and `foundrHarmony` are all active together.
3. **Start a Fresh Conversation for Phase 3**:
   - Start a new chat once the multi-folder workspace is open so the agent has direct read/write access to both `FounderTools` and `foundrShiny` (plus read access to `FounderData` and `foundr`).
   - Kick off by auditing the current `foundrShiny` R files against the plan below before making edits.

---

## 2. Package Metadata & Conventions (`foundrShiny`)

### `DESCRIPTION` Updates
- Add `FounderData` to `Imports`.
- Add `byandell-sysgen/FounderData` to `Remotes` (alongside `byandell-sysgen/foundr`).
- Do **not** add `fst`, `data.table`, `paws.storage`, or `filelock` to `foundrShiny`—those stay encapsulated inside `FounderData`.

### Coding & Safety Conventions
- Use explicit `FounderData::func()` namespacing in all migrated Shiny modules and helpers (matching global R rules and avoiding namespace collisions).
- Keep all existing module function signatures (`traitData`, `traitSignal`, `traitStats`, `traitModule`, `customSettings`) intact so existing study apps and standalone `*App()` test harnesses continue to work unchanged.
- Review or update `foundrShiny/AGENTS.md` (if present) to document the `FounderData` boundary.

### Available `FounderData` API (Verified in Phase 2)
- **Config & Boot**: `foundr_config()`, `foundr_config_refresh()`, `prewarm_on_boot()`
- **Store**: `foundrStore()`, `is_foundr_store()`
- **Path Resolution**: `local_path()`, `data_exists()`, `resolve_data_path()`
- **Dual-Mode Accessors** *(accept either `foundr_store` or legacy in-memory objects)*:
  - `get_dataset_names(x)`
  - `get_order_terms(x)`
  - `get_timetraits(x, datasets = NULL)`
  - `get_trait_stats(x, datasets = NULL, datatraits = NULL)`
  - `get_trait_signal(x, datasets = NULL, datatraits = NULL)`
  - `get_trait_data(x, datatraits)`
  - `get_trait_module(x, dataset)`

---

## 3. Module-by-Module Migration Plan

| File (in `foundrShiny`) | Current Behavior | Phase 3 Target Behavior |
| --- | --- | --- |
| `R/foundrSetup.R` & `inst/shinyApp/TraitData.R` | Eagerly reads full RDS files into `globalenv()`. | Add `use_store = TRUE` mode calling `FounderData::foundr_config()`, `FounderData::prewarm_on_boot()`, and `FounderData::foundrStore()`, while preserving legacy RDS loading when `use_store = FALSE`. Keep `foundrSetup()` study-agnostic. |
| `R/foundrApp.R` | Passes static objects into `foundrServer()`. | Accept a `foundr_store` (via a `store` argument or passed in place of `traitData`/`traitSignal`/`traitStats`/`traitModule`) and forward to `panelServer()`. |
| `R/panelApp.R` | Calls `foundr::timetraitsall(traitSignal)` eagerly at session start. | Call `FounderData::get_timetraits(traitSignal)` (reads tiny pinned `timetraits_index.rds` in <1 ms). |
| `R/mainParApp.R` | Reads `unique(traitStats$dataset)` and `order_choices(traitStats)`. | Use `FounderData::get_dataset_names(traitStats)` and `FounderData::get_order_terms(traitStats)` from pinned metadata. |
| `R/traitOrderApp.R` | Filters full `traitStats` by `main_par$dataset` or `keepDatatraits()`. | Call `FounderData::get_trait_stats(traitStats, datasets = main_par$dataset, datatraits = keepDatatraits())`. |
| `R/statsApp.R` | Filters full `traitStats` by `main_par$dataset`. | Call `FounderData::get_trait_stats(traitStats, datasets = main_par$dataset)`. |
| `R/traitTableApp.R` | Calls `foundr::subset_trait_names(traitData, key_trait())` and `foundr::traitSolos(traitData, traitSignal, trait_names(), ...)`. | Fetch only selected `trait_names()` slices via `FounderData::get_trait_data(traitData, trait_names())` and `FounderData::get_trait_signal(traitSignal, datatraits = trait_names())` before passing to `foundr::traitSolos()`. |
| `R/corTableApp.R` & `R/foundr_helpers.R` | `datasets <- unique(traitSignal$dataset)`; `cor_table()` runs `select_data_pairs(traitSignal, ...)` on full `traitSignal`. | Use `FounderData::get_dataset_names(traitSignal)` for UI choices; in `cor_table()`, fetch only the key trait slice + `Signal.fst` for selected `reldataset` via `FounderData::get_trait_signal()`, then call `foundr::bestcor()`. |
| `R/contrastApp.R`, `R/contrastTableApp.R`, `R/contrastGroupApp.R` | Passes full `traitSignal`, `traitStats`, `traitModule`; computes `timetraitsall()` on `traitSignal`. | Use `FounderData::get_timetraits(traitSignal, datasets)` for time-trait check; fetch per-dataset `Signal.fst` & `Stats.fst` in `contrastTableServer`; lazy-load `FounderData::get_trait_module(traitModule, dataset)` in `contrastGroupServer`. |
| `R/timeApp.R`, `R/timeTableApp.R`, `R/timeTraitsApp.R`, `R/timePlotApp.R` | Scans full `traitSignal` with `timetraitsall()`; passes full `traitData`/`traitSignal`/`traitStats` to `foundr::traitTimes()`. | Use `FounderData::get_timetraits(traitSignal)` for time-trait discovery; fetch only the selected time traits' slices via `FounderData::get_trait_data()`, `FounderData::get_trait_signal()`, and `FounderData::get_trait_stats()` before calling `foundr::traitTimes()`. |
| `R/aboutApp.R` | Reads `customSettings$help` from a local path. | When backed by a `foundr_store` (or relative key), resolve via `FounderData::local_path("help.md", must_exist = FALSE)` while preserving literal local paths when they exist. |

---

## 4. Shiny Responsiveness Improvements

- **`shiny::bindCache()`**: Cache hot table reactives (`cors_table`, `contrast_table`, `trait_table`) keyed on their reactive inputs and active dataset/trait selections.
- **`shiny::debounce()`**: Debounce slider inputs in `R/plotParApp.R` (`volsd`, `volvert`) and `R/panelParApp.R` (`height`) by ~300 ms to avoid redundant re-renders during drag.

---

## 5. Vignette & Documentation Updates

Update `foundrShiny` developer documentation to reflect the split across `FounderData` and `FounderTools`:
- `vignettes/devel_guide/data_flow.Rmd` — document `foundr_store` vs. legacy in-memory flow through `FounderData::get_*()`.
- `vignettes/devel_guide/data_prep.Rmd` — point to `FounderData::foundr_build_fst_store()` and `FounderTools/storage/data_prep.md`.
- `vignettes/devel_guide/deploy.Rmd` — point to `FounderTools/deploy/` (`FOUNDER_*` / `AWS_*` env vars, Posit Connect & Docker templates).

---

## 6. Testing & Verification Plan

1. **Dual-Mode `shiny::testServer()` Parity Tests**:
   - Build a temporary local FST store in `tests/testthat/` using `FounderData::foundr_build_fst_store()` from small fixture objects (`FOUNDER_DATA_BACKEND=local`).
   - Run `shiny::testServer()` on key modules (`mainParServer`, `traitOrderServer`, `statsServer`, `traitTableServer`, `corTableServer`, `contrastTableServer`, `contrastGroupServer`, `timeTraitsServer`, `panelServer`) comparing outputs from legacy in-memory RDS objects vs. `FounderData::foundrStore()`.
2. **Standalone `*App()` Smoke Tests**:
   - Verify `traitApp()`, `corTableApp()`, `contrastApp()`, `statsApp()`, and `timeApp()` instantiate cleanly with both legacy objects and a `foundr_store`.
3. **Package Checks**:
   ```r
   devtools::document()
   devtools::test()
   devtools::check()
   ```
   Target: **0 errors, 0 warnings**.

---

## 7. Phase 3 Execution Log & Decisions

### Prompt

> Phase 3: Proceed with guides/phase3.md. Modify foundrShiny and FounderTools (read-only on FounderData and foundr). Document this prompt and results in guides/phase3.md and roadmap/.

### Completed Changes (`byandell-sysgen/foundrShiny`)

- **Package Metadata & Rules**:
  - Updated `DESCRIPTION`: added `FounderData` to `Imports`, `byandell-sysgen/FounderData` and `byandell-sysgen/foundr` to `Remotes`, and `testthat (>= 3.0.0)` + `withr` to `Suggests` (`Config/testthat/edition: 3`). Kept `foundrShiny` free of direct `fst`, `data.table`, `paws.storage`, and `filelock` dependencies.
  - Updated `AGENTS.md` to document the `FounderData` storage boundary, dual-mode `foundr_store` / legacy compatibility, and `tests/testthat/`.
- **Setup & App Entrypoints**:
  - Updated `R/foundrSetup.R` and `inst/shinyApp/TraitData.R`: added `use_store = TRUE` default mode invoking `FounderData::foundr_config()`, `FounderData::prewarm_on_boot()`, and `FounderData::foundrStore(data_subset = data_subset)`, while preserving full legacy RDS loading when `use_store = FALSE`.
  - Updated `R/foundrApp.R` and `R/panelApp.R`: added optional `store = NULL` argument (and automatic `FounderData::is_foundr_store(traitData)` propagation) so callers can pass a single `foundr_store` or legacy objects without changing existing module signatures.
- **Module-by-Module Migration (`FounderData::get_*()`)**:
  - `R/panelApp.R`: replaced eager `timetraitsall(traitSignal)` with `FounderData::get_timetraits(traitSignal)`.
  - `R/mainParApp.R` & `R/foundr_helpers.R`: switched dataset discovery to `FounderData::get_dataset_names()` and `order_choices()` to `FounderData::get_order_terms()`.
  - `R/traitOrderApp.R` & `R/statsApp.R`: migrated stats filtering to `FounderData::get_trait_stats()`.
  - `R/traitTableApp.R`: migrated `keyData` and `trait_table` to slice only selected `trait_names()` via `FounderData::get_trait_data()` and `FounderData::get_trait_signal()`.
  - `R/corTableApp.R` & `R/foundr_helpers.R`: switched UI dataset choices to `FounderData::get_dataset_names()` and updated `cor_table()` to fetch only the key trait slice + selected `reldataset` `Signal.fst` tables before calling `foundr::bestcor()`.
  - `R/contrastApp.R`, `R/contrastTableApp.R`, `R/contrastGroupApp.R`, `R/contrastTimeApp.R`: migrated time-trait checks to `FounderData::get_timetraits()`, per-dataset contrasts to `FounderData::get_trait_signal()` / `FounderData::get_trait_stats()`, and WGCNA module access to lazy `FounderData::get_trait_module()`.
  - `R/timeTableApp.R` & `R/timeTraitsApp.R`: migrated time-trait discovery to `FounderData::get_timetraits()`, updated `time_trait_subset()` to call `FounderData::get_trait_stats()`, and added `resolve_time_datatraits()` in `R/foundr_helpers.R` to map untimed time-trait selections to exact `(dataset, trait)` slices for `foundr::traitTimes()`.
  - `R/aboutApp.R`: resolved `helppath` and fallback `help.md` via `FounderData::local_path(..., must_exist = FALSE)` while preserving literal local paths when present.
- **Shiny Responsiveness**:
  - Added session-scoped `shiny::bindCache(..., cache = "session")` to `trait_table` (`R/traitTableApp.R`), `cors_table` (`R/corTableApp.R`), and `contrast_table` (`R/contrastTableApp.R`) to avoid cross-session stale cache hits while caching repeated evaluations within a session.
  - Added 300 ms `shiny::debounce()` to `volsd` and `volvert` in `R/plotParApp.R` and `height` in `R/panelParApp.R`, wrapped in `shiny::reactiveValues()` to preserve existing `plot_par$*` / `panel_par$*` accessor syntax.
- **Documentation & Pre-Existing Rd Hygiene**:
  - Updated `vignettes/devel_guide/data_flow.Rmd`, `vignettes/devel_guide/data_prep.Rmd`, and `vignettes/devel_guide/deploy.Rmd` to document `foundr_store` vs. legacy data flow, `FounderData::foundr_build_fst_store()`, and `FounderTools` deployment templates.
  - Added `R/data.R` documenting `foundrEdge` and `foundrNode`, and fixed pre-existing `@param` mismatches in 8 module files so `R CMD check` passes cleanly.
- **Verification**:
  - Installed `FounderData 0.1.0` locally (read-only on `FounderData` and `foundr`).
  - Added dual-mode parity & smoke test suite `tests/testthat/test-founderdata-parity.R` + `tests/testthat.R` comparing legacy in-memory objects vs. `FounderData::foundrStore()` across `mainParServer`, `traitOrderServer`, `statsServer`, `traitTableServer`, `corTableServer`, `contrastTableServer`, `contrastGroupServer`, `timeTraitsServer`, `timeTableServer` (`resolve_time_datatraits` + `foundr::traitTimes`), `panelServer`, `foundrServer`, `aboutServer`, and standalone `*App()` constructors.
  - `devtools::document()`: updated `man/*.Rd` cleanly.
  - `devtools::test()`: **27 passed, 0 failed, 0 skipped**.
  - `devtools::check(vignettes = FALSE)`: **0 errors, 0 warnings** (3 pre-existing notes: top-level `AGENTS.md`/`DEVELOPER.md`/`LICENSE`, pre-existing unused `Imports`, and `foundrSetup()` globalenv assignments).
- Ready for manual `git add` / `git commit` / `git push` in `foundrShiny` and `FounderTools`, then proceeding to Phase 4 (`FounderCalciumStudy` pilot).
