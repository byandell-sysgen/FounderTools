---
title: "Phase 4: FounderCalciumStudy Pilot"
grand_parent: "Guides"
parent: "Design & Migration"
nav_order: 5
---

# Phase 4: Pilot Study Migration (`AttieLab-Systems-Genetics/FounderCalciumStudy`)

> [!NOTE]
> **Updated for `byandell/dataStore` + `byandell-sysgen/foundr`**: The initial local pilot (Section 7, 2026-12-22) was executed with the intermediate `FounderData` package. Following the [dataStore Refactor](../datastore/README.md), Sections 1–6 below use the current `byandell/dataStore` + `byandell-sysgen/foundr` APIs for the remaining S3 sync, benchmarks, and Posit Connect deployment (and as the template for Phase 5).

Phase 4 validates the end-to-end study-repo workflow from [Design Plan Section 4](./design.md#4-generic-preprocessing--study-repo-workflow) on a compact pilot study—[`AttieLab-Systems-Genetics/FounderCalciumStudy`](https://github.com/AttieLab-Systems-Genetics/FounderCalciumStudy) (`calcium`, `protein`, `basal`; no WGCNA `Module.rds`)—before scaling up to the much larger multi-omics `FounderDietStudy` in Phase 5.

Executing the pilot on `FounderCalciumStudy` proves out four critical links in the architecture:
1. **Generic FST store creation**: converting harmonized study RDS outputs into the standardized FST + `*_rows.fst` layout via `foundr::foundr_build_fst_store()` (backed by [`byandell/dataStore`](https://github.com/byandell/dataStore)) without requiring `foundrShiny` in the data-prep step.
2. **Shared S3 bucket sync & isolation**: uploading the staged store under `FounderCalciumStudy/` in the shared S3 bucket and verifying read-only prefix-scoped access and ETag cache refresh.
3. **Zero-data deployment bundle**: replacing bundled `.rds` files in `deploy/` with a parameterized `app.R` from [Posit Connect Deployment](../../deploy/posit_connect/README.md), `renv.lock`, and `manifest.json`.
4. **Empirical parity & performance**: benchmarking startup time, peak RAM, and cold- vs. warm-cache latency against the legacy RDS deployment.

*(See [design.md](./design.md), [dataStore Refactor](../datastore/README.md), [AWS S3 Bucket Guide](https://byandell.github.io/DocumentTools/github/connect/s3bucket/), [S3 Bucket Layout & Config](../../storage/s3_layout.md), [Data Preparation & Sync](../../storage/data_prep.md), and [Migration Roadmap](../../roadmap/README.md) for suite-wide context.)*

---

## 1. Pre-Phase-4 Checkpoints & Workspace Setup

Before modifying `FounderCalciumStudy`:

1. **Commit & Push Upstream Packages** *(manual)*:
   - Ensure [`byandell/dataStore`](https://github.com/byandell/dataStore), `byandell-sysgen/foundr`, and `byandell-sysgen/foundrShiny` are pushed to GitHub so `pak::pak()` / `renv::install()` and `Remotes:` resolve cleanly from GitHub (and install all three locally).
   - Commit and push `byandell-sysgen/FounderTools` so `guides/design/phase4.md`, `guides/datastore/`, and the updated roadmap are checkpointed.
2. **Prepare `FounderCalciumStudy` Locally**:
   - Clone or pull `AttieLab-Systems-Genetics/FounderCalciumStudy` locally and confirm where the harmonized `.rds` inputs live (or verify the harmonization script can regenerate them).
   - Add `FounderCalciumStudy` to your multi-folder workspace alongside `FounderTools` (keeping `dataStore`, `foundrShiny`, and `foundr` read-only unless a pilot defect surfaces).
3. **Confirm S3 Access & Credentials** *(outside Git)*:
   - Confirm the shared S3 bucket name (`FOUNDER_S3_BUCKET`), endpoint (`FOUNDER_S3_ENDPOINT`, if using UW on-prem S3/MinIO), region (`FOUNDER_S3_REGION`), and path-style setting (`FOUNDER_S3_FORCE_PATH_STYLE`).
   - Have a **write-capable** credential (CLI profile or `rclone` remote) for syncing `staging/FounderCalciumStudy/` to `s3://<SHARED_BUCKET>/FounderCalciumStudy/`, and a **read-only** IAM key pair scoped to `FounderCalciumStudy/*` (see [Read-Only IAM Policy Template](../../storage/s3_layout.md#read-only-iam-policy-template)) for app testing and Posit Connect **Vars**.
4. **Start a Fresh Conversation for Phase 4 Execution**:
   - Begin with a read-only audit of `FounderCalciumStudy` (existing harmonization outputs, `deploy/*/app.R`, `customSettings`, `help.md`, `.gitignore`) before editing any files.

---

## 2. Audit Existing `FounderCalciumStudy` Assets

Before building the FST store or updating `app.R`, record the current study configuration:

- **Harmonized inputs**: Locate `traitData`, `traitSignal`, `traitStats`, dataset title mappings (`datasets`), and `help.md` (if present). Confirm dataset keys (expected: `calcium`, `protein`, `basal`) and confirm `traitModule` is absent (`NULL`).
- **Existing Shiny entrypoint(s)**: Inspect `deploy/*/app.R` to capture exact study-specific settings:
  - Application `title`
  - `customSettings$condition` (e.g., `"diet"` or `"condition"`)
  - `customSettings$group` (expected `NULL` when no WGCNA modules exist)
  - `customSettings$entrykey` (if used)
  - Any custom `help.md` path or branding assets
- **Legacy baseline metrics**: Before replacing the legacy app, note the current deployment bundle size (MB of bundled `.rds` files), startup time, and RSS/RAM usage so Phase 4 benchmarks have an exact baseline.

---

## 3. Build & Validate the Local Staged FST Store

Following the generic study-repo workflow in [Design Plan Section 4](./design.md#4-generic-preprocessing--study-repo-workflow) and [Data Preparation & Sync](../../storage/data_prep.md):

1. **Gitignore Staging & Secrets**:
   Ensure `FounderCalciumStudy/.gitignore` excludes:
   ```gitignore
   staging/
   .env
   ```
2. **Generate the Staged Store**:
   Add a lightweight reproducible build step at the end of harmonization (or a dedicated script such as `scripts/build_fst_store.R`) calling `foundr::foundr_build_fst_store()`:
   ```r
   foundr::foundr_build_fst_store(
     traitData   = traitData,
     traitSignal = traitSignal,
     traitStats  = traitStats,
     traitModule = NULL,
     datasets    = datasets,
     help_path   = "help.md",   # omit or set NULL if not present
     out_dir     = "staging/FounderCalciumStudy",
     compress    = 50
   )
   ```
   *(Alternatively, run the generic CLI wrapper `system.file("scripts/prepare_foundr_fst.R", package = "foundr")` with `--dry-run` first.)*
3. **Verify Expected Directory Layout**:
   Confirm `staging/FounderCalciumStudy/` contains:
   ```text
   staging/FounderCalciumStudy/
   ├── manifest.csv
   ├── datasets.rds
   ├── terms_index.rds
   ├── timetraits_index.rds
   ├── help.md                  # if provided
   └── datasets/
       ├── calcium/
       │   ├── Data.fst
       │   ├── Data_rows.fst
       │   ├── Signal.fst
       │   ├── Signal_rows.fst
       │   └── Stats.fst
       ├── protein/
       │   └── ...
       └── basal/
           └── ...
   ```
   Verify `manifest.csv` reports `has_module = FALSE` for all datasets and non-zero row counts matching the source RDS tables.
4. **Local Backend Smoke Check**:
   ```bash
   FOUNDER_DATA_BACKEND=local \
   FOUNDER_DATA_ROOT=staging/FounderCalciumStudy \
   Rscript -e '
     store <- foundr::foundrStore()
     print(foundr::get_dataset_names(store))
     print(foundr::get_order_terms(store))
     print(foundr::get_timetraits(store))
   '
   ```

---

## 4. Sync to the Shared S3 Bucket & Verify Connectivity

*(For generic AWS CLI / `rclone` setup, IAM scoping, S3 Vars, and troubleshooting, see the [AWS S3 Bucket Guide](https://byandell.github.io/DocumentTools/github/connect/s3bucket/).)*

1. **Preview & Execute Sync**:
   - **Globus File Manager *(institutional S3 collections)***: Follow [Option 3: Globus File Manager](https://byandell.github.io/DocumentTools/github/connect/s3bucket/#option-3-globus-file-manager-institutional-s3-collections) — transfer `staging/FounderCalciumStudy/` (selecting the `FounderCalciumStudy` folder from `staging/`) to the S3 bucket root (`/`), and verify `manifest.csv` and `datasets/` sit directly under `FounderCalciumStudy/`. *(Note: Globus uses institutional login; R/Posit Connect still require read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` in Section 4.2 below.)*
   - **AWS CLI or `rclone`**: Always preview with `--dryrun` / `--dry-run` before executing `--delete`:
     ```bash
     # AWS CLI (omit --endpoint-url for standard AWS S3)
     aws s3 sync staging/FounderCalciumStudy/ s3://<SHARED_BUCKET>/FounderCalciumStudy/ \
       --endpoint-url https://<S3_ENDPOINT> \
       --delete --dryrun

     aws s3 sync staging/FounderCalciumStudy/ s3://<SHARED_BUCKET>/FounderCalciumStudy/ \
       --endpoint-url https://<S3_ENDPOINT> \
       --delete
     ```
     *(Or use `rclone sync staging/FounderCalciumStudy/ <remote>:<SHARED_BUCKET>/FounderCalciumStudy/ --dry-run` followed by `--progress`.)*

2. **Verify S3 Access from R (`foundr` + `dataStore`)**:
   Using the **read-only** credentials in a local shell or gitignored `.env`, verify listing, HEAD metadata, and cached download into a fresh temporary cache directory:
   ```bash
   FOUNDER_DATA_BACKEND=s3 \
   FOUNDER_S3_BUCKET=<SHARED_BUCKET> \
   FOUNDER_S3_PREFIX=FounderCalciumStudy/ \
   FOUNDER_CACHE_DIR=/tmp/founder_calcium_test_cache \
   Rscript -e '
     cfg <- foundr::foundr_config_refresh()
     print(dataStore::s3_list("", cfg = cfg))
     print(dataStore::s3_head("manifest.csv", cfg = cfg))
     p <- foundr::foundr_local_path("manifest.csv")
     cat("Cached manifest:", p, "\n")
     print(utils::read.csv(p))
   '
   ```

3. **Verify ETag Refresh (`FOUNDER_ETAG_CHECK_MODE=always`)**:
   - Run a second fetch with `FOUNDER_ETAG_CHECK_MODE=always` against the warm `/tmp/founder_calcium_test_cache` and confirm `foundr::foundr_local_path("manifest.csv")` validates the ETag cleanly with no re-download when unchanged.
   - Update a tiny non-breaking file (e.g., a whitespace/comment tweak in `help.md`), re-sync to S3, and confirm `FOUNDER_ETAG_CHECK_MODE=always` detects the new ETag and refreshes the cached file cleanly.

---

## 5. Migrate `FounderCalciumStudy/deploy/` & Pin Dependencies

1. **Parameterize `app.R`**:
   Copy [`app_template.R`](https://github.com/byandell-sysgen/FounderTools/blob/main/deploy/posit_connect/app_template.R) into `FounderCalciumStudy/deploy/<AppName>/app.R` and customize:
   - `title` — Founder Calcium Study title.
   - `customSettings` — `condition`, `group = NULL`, `entrykey`, `help = foundr::foundr_local_path("help.md", must_exist = FALSE)`, and `dataset = readRDS(foundr::foundr_local_path("datasets.rds"))`.
   - Remove any bundled `.rds` files from `deploy/<AppName>/` so the deployment directory stays lightweight.
2. **Pin Dependencies & Generate `manifest.json`**:
   ```r
   # Inside FounderCalciumStudy/deploy/<AppName>/
   renv::init()
   pak::pak(c(
     "byandell/dataStore",
     "byandell-sysgen/foundr",
     "byandell-sysgen/foundrShiny"
   ))
   renv::snapshot()

   rsconnect::writeManifest(appDir = ".", appPrimaryDoc = "app.R")
   ```
   Audit `manifest.json` to confirm:
   - `dataStore`, `foundrShiny`, `foundr`, `fst`, `data.table`, `paws.storage`, and `filelock` are captured (and zero `FounderData` entries remain).
   - **Zero** `.rds`, `.fst`, or `.env` files are included in the bundle manifest.
3. **Optional Docker Recipe**:
   If testing containerized deployment alongside Posit Connect, copy `FounderTools/deploy/docker/` (`Dockerfile`, `entrypoint.sh`, `launch_Rshiny.sh`, `.env.example`) into `FounderCalciumStudy/deploy/docker/` and create a local gitignored `.env` pointing to `FounderCalciumStudy/`.

---

## 6. End-to-End Verification, Benchmarks & Deployment

### Functional Parity Checklist (`local` and `s3` Backends)
Launch `shiny::runApp("deployCalcium", port = 3838)` first with `FOUNDER_DATA_BACKEND=local` (`FOUNDER_DATA_ROOT="$PWD/staging/FounderCalciumStudy"` — use an absolute path because Shiny sets `getwd()` to `appDir`), then with `FOUNDER_DATA_BACKEND=s3` (`FOUNDER_S3_PREFIX=FounderCalciumStudy/`, cold cache):

- [x] (`local`) / [ ] (`s3`) App boots cleanly (`shiny::shinyAppFile("deployCalcium/app.R")`); startup logs show `[dataStore]` / `foundr_config` entries with **no secrets printed**.
- [x] (`local`) / [ ] (`s3`) Dataset dropdown lists all expected `FounderCalciumStudy` datasets (`calcium`, `protein`, `basal`) with correct display labels (`datasets.rds`).
- [x] (`local`) / [ ] (`s3`) **Traits** tab (`traitSolos`) matches legacy RDS row-for-row across `calcium`, `protein`, and `basal`.
- [x] (`local`) / [ ] (`s3`) **Correlations** tab (`cor_table`) computes top correlations across datasets identically (`14,256` rows for `calcium: freq_8_1` vs `protein`).
- [x] (`local`) / [ ] (`s3`) **Contrasts** tab renders stats/contrasts cleanly and handles absent WGCNA modules (`has_module = FALSE`) without errors.
- [x] (`local`) / [ ] (`s3`) **Times** tab is hidden consistently (`timetraits_index.rds` is `NULL`).
- [x] (`local`) / [ ] (`s3`) **Stats** and **About** (`help.md`) tabs resolve and match legacy RDS.

### Performance Benchmark Table (Fill In During Execution)

| Metric | Legacy RDS | `foundr` + `dataStore` (`local`) | `foundr` + `dataStore` (`s3`, cold cache) | `foundr` + `dataStore` (`s3`, warm cache) |
| --- | --- | --- | --- | --- |
| Deployment bundle size (MB) | `3.51` (3 `.rds` + `app.R` + `help.md`) | `0.003` (`app.R` + `help.md`; `0.34` w/ `manifest.json`) | `0.003` (`0.34` w/ `manifest.json`) | `0.003` (`0.34` w/ `manifest.json`) |
| App startup / boot time (s) | `1.114` | `0.739` (-34%) | *Pending S3 sync* | *Pending S3 sync* |
| Peak process RAM / RSS (MB) | `253.8` | `227.8` (-26 MB) | *Pending S3 sync* | *Pending S3 sync* |
| First trait selection latency (ms) | `64.0` | `51.0` | *Pending S3 sync* | *Pending S3 sync* |
| Cached trait / tab latency (ms) | `32.0` | `4.0` (8x faster) | *Pending S3 sync* | *Pending S3 sync* |

### Posit Connect / Docker Smoke Test
1. Configure Posit Connect **Vars** (see [Posit Connect Deployment](../../deploy/posit_connect/README.md#2-configure-posit-connect-vars)) with `FOUNDER_DATA_BACKEND=s3`, `FOUNDER_S3_PREFIX=FounderCalciumStudy/`, `FOUNDER_CACHE_DIR=/tmp/foundr_cache`, `FOUNDER_ETAG_CHECK_MODE=on_stale`, and encrypted read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`.
2. Deploy via git-backed publishing (`manifest.json`) or Docker (`./launch_Rshiny.sh`), verify startup logs, and exercise all tabs in the deployed app.
3. Record any friction points or fixes needed before scaling up to `FounderDietStudy` in Phase 5, and update the live app link in [Packages & Study Repos](../../suite/packages.md#foundercalciumstudy-phase-4-pilot) and [Migration Roadmap](../../roadmap/README.md).

---

## 7. Phase 4 Execution Log & Decisions

### Completed (Local Store & `deployCalcium/` Migration — 2026-12-22)
- **Audit**: Inspected `FounderCalciumStudy` (`deployCalcium/`). Verified `traitObject.rds` is `identical()` to the legacy bundled `deployCalcium/traitData.rds` (252,076 rows), `traitSignal.rds` (70,782 rows), and `traitStats.rds` (33,446 rows); datasets are `calcium` (14 traits), `protein` (4,752 traits), and `basal` (4 traits); `traitModule` is absent (`NULL`); `timetraits` is `NULL`; legacy bundle data footprint was `3.51 MB`.
- **Reproducible FST Store Build**:
  - Updated `FounderCalciumStudy/.gitignore` to exclude `staging/` and `.env`.
  - Added `FounderCalciumStudy/scripts/build_fst_store.R` calling `FounderData::foundr_build_fst_store(..., compress = 50)`.
  - Generated `staging/FounderCalciumStudy/` (`9.2 MB` on disk) with `manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, `help.md`, and per-dataset `Data.fst` / `Data_rows.fst` / `Signal.fst` / `Signal_rows.fst` / `Stats.fst` (`has_module = FALSE` for all 3 datasets).
- **`deployCalcium/` Migration & Manifest**:
  - Updated `FounderCalciumStudy/deployCalcium/app.R` to call `FounderData::prewarm_on_boot()`, `FounderData::foundrStore()`, and `foundrShiny::foundrServer("foundr", customSettings = customSettings, store = store)` with `condition = "condition"` and `group = NULL`.
  - Removed bundled `deployCalcium/traitData.rds`, `traitSignal.rds`, and `traitStats.rds` (and stale `renv.lock`).
  - Installed `byandell-sysgen/FounderData` and `byandell-sysgen/foundrShiny` from GitHub so `rsconnect::writeManifest(appDir = "deployCalcium", appPrimaryDoc = "app.R")` captured all 120 dependencies (`FounderData`, `foundrShiny`, `foundr` from `github`; `fst`, `data.table`, `paws.storage`, `filelock` from `CRAN`) with **zero** `.rds`, `.fst`, or `.env` files in `deployCalcium/manifest.json`.
- **Parity & Local Benchmarks**: Verified `deployCalcium/app.R` boot, `foundrServer` initialization via `shiny::testServer()`, and exact row-count parity for `traitSolos`, `cor_table`, `get_trait_stats`, `get_trait_module` (`NULL`), `get_timetraits` (`NULL`), and `help.md`. Local FST store reduced boot time by 34% (`1.114s` → `0.739s`), peak RSS by 26 MB (`253.8 MB` → `227.8 MB`), and cached trait queries by 8x (`32.0 ms` → `4.0 ms`).

### Completed (Refactor to `byandell/dataStore` + `byandell-sysgen/foundr` — 2026-12-23)
- Migrated `FounderCalciumStudy/deployCalcium/app.R` and `FounderCalciumStudy/scripts/build_fst_store.R` from intermediate `FounderData` to `foundr` (backed by [`byandell/dataStore`](https://github.com/byandell/dataStore)) and re-verified local boot and parity (see [dataStore Phase 2](../datastore/phase2.md)).

### Friction Points / Lessons Learned for Phase 5
1. **Absolute `FOUNDER_DATA_ROOT` for Local Shiny Runs**: `shiny::runApp("deployCalcium")` and `shiny::shinyAppFile("deployCalcium/app.R")` temporarily `setwd()` into `deployCalcium/`. Passing a relative `FOUNDER_DATA_ROOT=staging/FounderCalciumStudy` fails to locate `manifest.csv`; always pass an absolute path (`FOUNDER_DATA_ROOT="$PWD/staging/FounderCalciumStudy"`) when testing `backend=local`.
2. **GitHub Metadata Before `rsconnect::writeManifest()`**: Local `R CMD INSTALL` omits `RemoteType: github` from installed `DESCRIPTION` files. Always install `byandell/dataStore`, `byandell-sysgen/foundr`, and `byandell-sysgen/foundrShiny` from GitHub (via `pak::pak()` or `renv::install()`) prior to running `rsconnect::writeManifest()`.

### Remaining Manual Steps (Requires S3 Credentials)
- Push `byandell/dataStore`, `byandell-sysgen/foundr`, and `byandell-sysgen/foundrShiny`, and push the regenerated `deployCalcium/manifest.json` (`byandell/dataStore`, zero `FounderData` entries) to GitHub.
- *(Done via Globus or sync via AWS CLI / `rclone`)*: Ensure `staging/FounderCalciumStudy/` is uploaded to `s3://<SHARED_BUCKET>/FounderCalciumStudy/` (see [Globus File Manager instructions](https://byandell.github.io/DocumentTools/github/connect/s3bucket/#option-3-globus-file-manager-institutional-s3-collections)).
- Once read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` are available, run Section 4.2–4.3 S3 connectivity and `FOUNDER_ETAG_CHECK_MODE=always` checks, and fill in the `s3` cold/warm benchmark columns above.
- Configure Posit Connect **Vars** and publish `deployCalcium/` via git-backed publishing (`manifest.json`).
