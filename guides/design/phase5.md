---
title: "Phase 5: FounderDietStudy Scale-Up"
grand_parent: "Guides"
parent: "Design & Migration"
nav_order: 6
---

# Phase 5: Scale-Up Study Migration (`AttieLab-Systems-Genetics/FounderDietStudy`)

> [!NOTE]
> **Local-First Execution Plan**: Because read-only S3 API keys (`AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`) are still pending, this guide is split into **Part A (Local-Only Track — Executable Now)** using `FOUNDER_DATA_BACKEND=local` and **Part B (S3 & Posit Connect Track — Deferred)** once credentials arrive. Everything in Part A can be built, benchmarked, and verified offline, and `staging/FounderDietStudy/` can optionally be uploaded to S3 via Globus File Manager as soon as local parity passes.

Phase 5 scales the validated `byandell/dataStore` + `byandell-sysgen/foundr` + `byandell-sysgen/foundrShiny` architecture from the compact Phase 4 pilot ([phase4.md](./phase4.md)) to [`AttieLab-Systems-Genetics/FounderDietStudy`](https://github.com/AttieLab-Systems-Genetics/FounderDietStudy) (and its liver-focused view `FounderLiverDietStudy`).

Unlike `FounderCalciumStudy`, `FounderDietStudy` exercises every remaining high-scale capability of the FST store:
1. **Large multi-omics tables**: `Physio`, `LivRna`, `LivMet`, `PlaMet0`, `PlaMet120`, etc., where eager RDS loading causes major startup and RAM pressure.
2. **Lazy per-dataset WGCNA modules (`Module.rds`)**: validates `has_module = TRUE` and `foundr::get_trait_module()` in **Contrasts → Module/Group**.
3. **Time-series traits (`timetraits_index.rds`)**: validates non-`NULL` time-trait indexing and `foundr::get_timetraits()` in the **Times** tab.
4. **Subset views without duplicating data (`FOUNDER_DATA_SUBSET`)**: validates serving `FounderLiverDietStudy` (or other focused apps) from the same FST store prefix.
5. **Optional `foundrHarmony` integration**: optionally adding `foundr` to `foundrHarmony`'s `Suggests` for direct FST store export after harmonization.

*(See [plan.md](./plan.md), [phase4.md](./phase4.md), [phase6.md](./phase6.md), [dataStore Refactor](../datastore/README.md), [Data Preparation & Sync](../../storage/data_prep.md), [S3 Bucket Layout & Config](../../storage/s3_layout.md), and [Migration Roadmap](../../roadmap/README.md) for suite-wide context.)*

---

## Part A: Local-Only Track *(Executable Now — No S3 Keys Required)*

### 1. Pre-Phase-5 Checkpoints & Workspace Setup

Before modifying `FounderDietStudy`:

1. **Ensure Upstream Packages Are Current** *(installed from GitHub so `manifest.json` captures `RemoteType: github`)*:
   ```bash
   Rscript -e 'pak::pak(c("byandell/dataStore", "byandell-sysgen/foundr", "byandell-sysgen/foundrShiny"))'
   ```
2. **Prepare `FounderDietStudy` Locally**:
   - Clone or pull `AttieLab-Systems-Genetics/FounderDietStudy` locally and locate its harmonized `.rds` inputs (local path or mounted Research Drive).
   - Add `FounderDietStudy` to your multi-folder workspace alongside `FounderTools` (keeping `dataStore`, `foundr`, and `foundrShiny` read-only unless a scale-up defect surfaces).
3. **Start a Fresh Conversation for Phase 5 Execution**:
   - Begin with a read-only audit of `FounderDietStudy` before editing any files.

---

### 2. Audit Existing `FounderDietStudy` & `FounderLiverDietStudy` Assets

Before building the FST store or updating `deploy/*/app.R`, inventory the current repository:

- **Harmonized inputs**: Locate `traitData`, `traitSignal`, `traitStats`, `traitModule`, dataset title mappings (`datasets`), and `help.md` (and check whether `FounderLiverDietStudy` has separate inputs or is a strict dataset subset of `FounderDietStudy`).
- **Dataset & feature inventory**:
  - List all dataset keys and row counts (`Physio`, `LivRna`, `LivMet`, `PlaMet0`, `PlaMet120`, etc.).
  - Confirm which datasets have WGCNA modules (`traitModule[[ds]]` non-empty).
  - Confirm `foundr::timetraitsall(traitSignal)` returns expected time-series traits.
- **Existing Shiny entrypoints**: Inspect all `deploy/*/app.R` files to record exact study-specific settings:
  - Application `title`
  - `customSettings$condition` (e.g., `"diet"`)
  - `customSettings$group` (WGCNA module/group label)
  - `customSettings$entrykey` (if used)
  - `help.md` paths and any custom UI/branding hooks
- **Legacy baseline metrics**: Record the legacy deployment bundle size (MB of bundled/mounted `.rds` files), app startup time, peak process RAM/RSS, and first-click vs. cached query latency on a large omics dataset (e.g., `LivRna`) so local benchmarks have an exact baseline.

---

### 3. Build & Validate the Local Staged FST Store

Following [Data Preparation & Sync](../../storage/data_prep.md) and the Phase 4 pattern:

1. **Gitignore Staging & Secrets**:
   Ensure `FounderDietStudy/.gitignore` excludes:
   ```gitignore
   staging/
   .env
   ```
2. **Add a Reproducible Store Build Script (`scripts/build_fst_store.R`)**:
   ```r
   foundr::foundr_build_fst_store(
     traitData   = traitData,
     traitSignal = traitSignal,
     traitStats  = traitStats,
     traitModule = traitModule,            # per-dataset WGCNA modules
     datasets    = datasets,
     help_path   = "help.md",              # adjust per app if needed
     out_dir     = "staging/FounderDietStudy",
     compress    = 50
   )
   ```
   *(Alternatively, test the generic CLI wrapper `system.file("scripts/prepare_foundr_fst.R", package = "foundr")` with `--dry-run` first, or `--datasets` to test a small subset before running the full multi-omics build.)*
3. **Verify Expected Directory Layout & Sizes**:
   Confirm `staging/FounderDietStudy/` contains:
   - `manifest.csv` — verify non-zero row counts matching source RDS tables and `has_module = TRUE` for every dataset with WGCNA modules.
   - `datasets.rds`, `terms_index.rds`, `timetraits_index.rds` (non-`NULL`), and `help.md`.
   - `datasets/<ds>/{Data,Data_rows,Signal,Signal_rows,Stats}.fst` plus `Module.rds` where `has_module = TRUE`.
   - Record total disk size of `staging/FounderDietStudy/` and per-dataset `.fst` / `Module.rds` sizes.
4. **Local Backend Smoke Check** *(remembering Phase 4 lesson: use an absolute `FOUNDER_DATA_ROOT` for Shiny runs)*:
   ```bash
   FOUNDER_DATA_BACKEND=local \
   FOUNDER_DATA_ROOT="$PWD/staging/FounderDietStudy" \
   Rscript -e '
     store <- foundr::foundrStore()
     ds <- foundr::get_dataset_names(store)
     print(ds)
     print(foundr::get_order_terms(store))
     tt <- foundr::get_timetraits(store)
     cat("Time traits:", length(tt), "\n")
     # Verify lazy Module.rds load for a dataset with modules
     mod <- foundr::get_trait_module(store, ds[[1]])
     cat("Module class:", paste(class(mod), collapse = ", "), "\n")
   '
   ```

---

### 4. Migrate `deploy/` App(s), Test `FOUNDER_DATA_SUBSET`, & Pin `manifest.json`

1. **Parameterize `deploy/<AppName>/app.R`**:
   Copy [`app_template.R`](https://github.com/byandell-sysgen/FounderTools/blob/main/deploy/posit_connect/app_template.R) into each deployment folder (`FounderDietStudy` and, if separate, `FounderLiverDietStudy`) and customize `title` and `customSettings`:
   - `help = foundr::foundr_local_path("help.md", must_exist = FALSE)`
   - `dataset = readRDS(foundr::foundr_local_path("datasets.rds"))`
   - Remove any bundled `.rds` data files from `deploy/<AppName>/`.
2. **Validate `FOUNDER_DATA_SUBSET` for Focused Views (`FounderLiverDietStudy`)**:
   Test launching against the **same** `staging/FounderDietStudy/` directory with `FOUNDER_DATA_SUBSET` restricted to the liver datasets (e.g., `FOUNDER_DATA_SUBSET=LivRna,LivMet,Physio` — adjust to the exact audited dataset keys):
   ```bash
   FOUNDER_DATA_BACKEND=local \
   FOUNDER_DATA_ROOT="$PWD/staging/FounderDietStudy" \
   FOUNDER_DATA_SUBSET="LivRna,LivMet" \
   Rscript -e '
     store <- foundr::foundrStore()
     print(foundr::get_dataset_names(store))
   '
   ```
   Confirm only the subsetted datasets appear in dropdowns, correlations, contrasts, and time traits without duplicating any FST files.
3. **Generate `manifest.json`** *(after confirming `dataStore`, `foundr`, and `foundrShiny` are installed from GitHub)*:
   ```r
   rsconnect::writeManifest(appDir = "deploy/<AppName>", appPrimaryDoc = "app.R")
   ```
   Audit `manifest.json` to confirm:
   - `dataStore` (`byandell/dataStore`), `foundr`, `foundrShiny`, `fst`, `data.table`, `paws.storage`, and `filelock` are captured (zero `FounderData` entries).
   - **Zero** `.rds`, `.fst`, or `.env` files are included in the bundle manifest.

---

### 5. Local End-to-End Parity & Benchmark Suite

Launch `shiny::runApp("deploy/<AppName>", port = 3838)` with `FOUNDER_DATA_BACKEND=local` and `FOUNDER_DATA_ROOT="$PWD/staging/FounderDietStudy"` (and again with `FOUNDER_DATA_SUBSET` for the liver subset view):

#### Functional Parity Checklist (`local` Now; `s3` Deferred to Part B)
- [x] (`local`) / [ ] (`s3`) App boots cleanly; startup logs show `[dataStore:FOUNDER]` config entries with **no secrets printed**.
- [x] (`local`) / [ ] (`s3`) Dataset dropdown lists all expected `FounderDietStudy` datasets (and only the configured subset when `FOUNDER_DATA_SUBSET` is set).
- [x] (`local`) / [ ] (`s3`) **Traits** tab (`traitSolos`) matches legacy RDS row-for-row across both small (`Physio`) and large (`LivRna`, `LivIso`) datasets.
- [x] (`local`) / [ ] (`s3`) **Correlations** tab (`bestcor`) computes top cross-dataset correlations identically.
- [x] (`local`) / [ ] (`s3`) **Contrasts → Stats** and **Contrasts → Module/Group** (`get_trait_module()` lazy `Module.rds`) match legacy RDS identically.
- [x] (`local`) / [ ] (`s3`) **Times** tab (`timetraits_index.rds`, `traitTimes()`) renders and matches legacy RDS identically.
- [x] (`local`) / [ ] (`s3`) **Stats** and **About** (`help.md`) tabs resolve and match legacy RDS.

#### Performance Benchmark Table (Fill In During Execution)

| Metric | Legacy RDS | `foundr` + `dataStore` (`local`) | `foundr` + `dataStore` (`s3`, cold cache) | `foundr` + `dataStore` (`s3`, warm cache) |
| --- | --- | --- | --- | --- |
| Deployment bundle size (MB) | `180.91` | `0.35` (`360 KB`, zero `.rds`/`.fst`) | `0.35` | `0.35` |
| App startup / boot time (s) | `38.62` | `0.75` (**51× faster**) | *Deferred (Part B)* | *Deferred (Part B)* |
| Peak process RAM / RSS (MB) | `1890.0` (post-load) / `4692.8` (post-query) | `211.2` (post-boot) / `491.8` (post-query) (**~9–10× less**) | *Deferred (Part B)* | *Deferred (Part B)* |
| First trait selection latency (`LivRna`, ms) | `3196.0` | `50.0` (**64× faster**) | *Deferred (Part B)* | *Deferred (Part B)* |
| Cached trait / tab latency (ms) | — | `8.0` | *Deferred (Part B)* | *Deferred (Part B)* |
| Lazy `Module.rds` load latency (ms) | *(eager at boot)* | `25.0` (`0.0` cached) | *Deferred (Part B)* | *Deferred (Part B)* |

---

### 6. Optional `foundrHarmony` Integration *(Local)*

If direct FST store export from harmonization pipelines is desired:
- Add `foundr` to `Suggests` in `byandell-sysgen/foundrHarmony/DESCRIPTION` (guarded with `requireNamespace("foundr", quietly = TRUE)` so `foundrHarmony` stays lightweight).
- Add a helper or example calling `foundr::foundr_build_fst_store()` at the end of harmonization.
- Verify with `devtools::document()` and `devtools::check()`.

---

### 7. Optional Globus Upload Prep *(No S3 API Keys Required)*

Once local parity passes, you can transfer `staging/FounderDietStudy/` to S3 via **Globus File Manager** ahead of Part B:
- Follow [Option 3: Globus File Manager (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/#option-3-globus-file-manager-institutional-s3-collections): select `FounderDietStudy` from `staging/` in Globus Connect Personal and transfer to the S3 bucket root (`/`), then confirm `manifest.csv` and `datasets/` sit directly under `FounderDietStudy/`.

---

## Part B: S3 & Posit Connect Track *(Deferred Pending Read-Only S3 Keys)*

Once read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` (and bucket/endpoint config) are available:

### 8. Verify S3 Connectivity & ETag Refresh

```bash
FOUNDER_DATA_BACKEND=s3 \
FOUNDER_S3_BUCKET=<SHARED_BUCKET> \
FOUNDER_S3_PREFIX=FounderDietStudy/ \
FOUNDER_CACHE_DIR=/tmp/founder_diet_test_cache \
Rscript -e '
  cfg <- foundr::foundr_config_refresh()
  print(dataStore::s3_list("", cfg = cfg))
  print(dataStore::s3_head("manifest.csv", cfg = cfg))
  p <- foundr::foundr_local_path("manifest.csv")
  cat("Cached manifest:", p, "\n")
  print(utils::read.csv(p))
'
```

Verify `FOUNDER_ETAG_CHECK_MODE=always` against the warm cache directory (no re-download when unchanged; clean refresh after a small `help.md` edit + re-sync).

### 9. S3 Benchmarks & Posit Connect / Docker Deployment

1. Complete the `s3` checkboxes and cold/warm cache columns in Section 5 above (verifying LRU cache bounds via `FOUNDER_CACHE_MAX_GB`).
2. Configure Posit Connect **Vars** (see [Posit Connect Deployment](../../deploy/posit_connect/README.md#2-configure-posit-connect-vars)) with `FOUNDER_DATA_BACKEND=s3`, `FOUNDER_S3_PREFIX=FounderDietStudy/`, `FOUNDER_CACHE_DIR=/tmp/foundr_cache`, `FOUNDER_ETAG_CHECK_MODE=on_stale`, encrypted read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`, and `FOUNDER_DATA_SUBSET` for liver/focused deployments.
3. Deploy via git-backed publishing (`manifest.json`) or Docker (`./launch_Rshiny.sh`), verify startup logs, and update the live app links in [Packages & Study Repos](../../suite/packages.md#founderdietstudy-phase-5-scale-up) and [Migration Roadmap](../../roadmap/README.md).

---

## 10. Phase 5 Execution Log & Decisions

### Part A — Local-Only Track *(Completed 2026-12-23)*
- **Scope**: Migrated `deploy/FounderDietStudy` only; `deploy/FounderLiverDietStudy` is deprecated and left untouched.
- **Package versions verified** (installed from GitHub): `dataStore` `0.1.0` (`b4b6c2f8`), `foundr` `1.6.0` (`cd9aa8db`), `foundrShiny` `0.6.2` (`b9b7b183`), plus CRAN `fst` `0.9.8`, `data.table` `1.18.6.1`, `paws.storage` `0.11.0`, `filelock` `1.0.3`.
- **Staged FST store (`scripts/build_fst_store.R` → `staging/FounderDietStudy/`)**:
  - Built from the 2025 harmonized RDS files (`180.91 MB` total, archived out of `deploy/FounderDietStudy/` into gitignored `local_archive/deploy_FounderDietStudy_rds/`).
  - Build time: `124.79 s` (after `38.15 s` RDS load). Total staged FST size: `681 MB` across 11 datasets (`LivIso` `541 MB` / 19.84M `Data` rows, `LivRna` `106 MB` / 3.17M rows, `PlaMet` `14 MB`, `LivMet` `8.4 MB`, `PlaEnrich` `3.3 MB`, `MixMod` `2.4 MB`, `Lipid` `2.1 MB`, `Module` `2.0 MB`, `Physio` `1.0 MB`, `Enrich` `500 KB`, `LivEnrich` `56 KB`).
  - `manifest.csv` verified exact row counts for all 11 datasets; `has_module = TRUE` for all 8 datasets with WGCNA modules (`Physio`, `LivRna`, `LivMet`, `Lipid`, `PlaEnrich`, `PlaMet`, `LivIso`, `MixMod`); `timetraits_index.rds` (`14 KB`) indexed `3,245` time traits.
  - Note: `foundr_build_fst_store()` preserved all 9 labels from the legacy `datasets.rds` identically and auto-appended `Module = "Module"` and `MixMod = "MixMod"` for the two module-eigentrait datasets present in the RDS tables.
- **Zero-data app & manifest (`deploy/FounderDietStudy/`)**:
  - Replaced legacy eager-RDS `app.R` with the `foundr` + `dataStore` template (`condition = "diet"`, `entrykey = "Founder"`, `title = "New Founder Diet Study"`).
  - Generated `deploy/FounderDietStudy/manifest.json` via `rsconnect::writeManifest()`: captures all GitHub/CRAN storage packages (`120` dependencies), zero `FounderData`, and zero `.rds`/`.fst`/`.env` files (`360 KB` bundle).
- **Parity, subset, & live boot verification**:
  - Row-for-row parity passed across `traitSolos` (`Physio`, `LivRna`, `LivIso`), `bestcor` (`LivRna` + `Physio`), `get_trait_stats`, lazy `get_trait_module` (`Physio`, `LivRna`, `MixMod`), `timetraitsall` vs `get_timetraits`, `traitTimes("Physio: BW", "week")`, and `help.md`.
  - `FOUNDER_DATA_SUBSET="Physio,LivMet,Lipid,LivRna,LivIso,MixMod"` restricted datasets to the 6 liver datasets and time traits from `3,245` to `161` without duplicating FST files.
  - Live `shiny::runApp("deploy/FounderDietStudy", port = 3842)` booted cleanly with HTTP 200 and `[dataStore:FOUNDER]` startup log (no secrets printed).
- **Next steps**: Optional Globus upload of `staging/FounderDietStudy/` to S3 (Section 7), followed by Part B S3 & Posit Connect verification once read-only S3 keys arrive.
