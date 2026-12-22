---
title: "Phase 4: FounderCalciumStudy Pilot"
parent: "Guides"
nav_order: 5
---

# Phase 4: Pilot Study Migration (`AttieLab-Systems-Genetics/FounderCalciumStudy`)

Phase 4 validates the end-to-end study-repo workflow from [Design Plan Section 4](./design.md#4-generic-preprocessing--study-repo-workflow) on a compact pilot study—[`AttieLab-Systems-Genetics/FounderCalciumStudy`](https://github.com/AttieLab-Systems-Genetics/FounderCalciumStudy) (`calcium`, `protein`, `basal`; no WGCNA `Module.rds`)—before scaling up to the much larger multi-omics `FounderDietStudy` in Phase 5.

Executing the pilot on `FounderCalciumStudy` proves out four critical links in the architecture:
1. **Generic FST store creation**: converting harmonized study RDS outputs into the standardized FST + `*_rows.fst` layout via `FounderData::foundr_build_fst_store()` without requiring `foundrShiny` in the data-prep step.
2. **Shared S3 bucket sync & isolation**: uploading the staged store under `FounderCalciumStudy/` in the shared S3 bucket and verifying read-only prefix-scoped access and ETag cache refresh.
3. **Zero-data deployment bundle**: replacing bundled `.rds` files in `deploy/` with a parameterized `app.R` from [Posit Connect Deployment](../deploy/posit_connect/README.md), `renv.lock`, and `manifest.json`.
4. **Empirical parity & performance**: benchmarking startup time, peak RAM, and cold- vs. warm-cache latency against the legacy RDS deployment.

*(See [design.md](./design.md), [S3 Bucket Layout & Config](../storage/s3_layout.md), [Data Preparation & Sync](../storage/data_prep.md), and [Migration Roadmap](../roadmap/README.md) for suite-wide context.)*

---

## 1. Pre-Phase-4 Checkpoints & Workspace Setup

Before modifying `FounderCalciumStudy`:

1. **Commit & Push Phase 3 Changes** *(manual)*:
   - Ensure `byandell-sysgen/FounderData` and `byandell-sysgen/foundrShiny` are pushed to GitHub so `renv::install()` and `Remotes:` resolve cleanly from GitHub (and install the latest `foundr`, `FounderData`, and `foundrShiny` locally).
   - Commit and push `byandell-sysgen/FounderTools` so `guides/phase4.md` and the updated roadmap are checkpointed.
2. **Prepare `FounderCalciumStudy` Locally**:
   - Clone or pull `AttieLab-Systems-Genetics/FounderCalciumStudy` locally and confirm where the harmonized `.rds` inputs live (or verify the harmonization script can regenerate them).
   - Add `FounderCalciumStudy` to your multi-folder workspace alongside `FounderTools` (keeping `FounderData`, `foundrShiny`, and `foundr` read-only unless a pilot defect surfaces).
3. **Confirm S3 Access & Credentials** *(outside Git)*:
   - Confirm the shared S3 bucket name (`FOUNDER_S3_BUCKET`), endpoint (`FOUNDER_S3_ENDPOINT`, if using UW on-prem S3/MinIO), region (`FOUNDER_S3_REGION`), and path-style setting (`FOUNDER_S3_FORCE_PATH_STYLE`).
   - Have a **write-capable** credential (CLI profile or `rclone` remote) for syncing `staging/FounderCalciumStudy/` to `s3://<SHARED_BUCKET>/FounderCalciumStudy/`, and a **read-only** IAM key pair scoped to `FounderCalciumStudy/*` (see [Read-Only IAM Policy Template](../storage/s3_layout.md#read-only-iam-policy-template)) for app testing and Posit Connect **Vars**.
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

Following the generic study-repo workflow in [Design Plan Section 4](./design.md#4-generic-preprocessing--study-repo-workflow) and [Data Preparation & Sync](../storage/data_prep.md):

1. **Gitignore Staging & Secrets**:
   Ensure `FounderCalciumStudy/.gitignore` excludes:
   ```gitignore
   staging/
   .env
   ```
2. **Generate the Staged Store**:
   Add a lightweight reproducible build step at the end of harmonization (or a dedicated script such as `scripts/build_fst_store.R`) calling `FounderData::foundr_build_fst_store()`:
   ```r
   FounderData::foundr_build_fst_store(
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
   *(Alternatively, run the generic CLI wrapper `system.file("scripts/prepare_foundr_fst.R", package = "FounderData")` with `--dry-run` first.)*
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
     store <- FounderData::foundrStore()
     print(FounderData::get_dataset_names(store))
     print(FounderData::get_order_terms(store))
     print(FounderData::get_timetraits(store))
   '
   ```

---

## 4. Sync to the Shared S3 Bucket & Verify Connectivity

1. **Preview & Execute Sync**:
   Always preview with `--dryrun` / `--dry-run` before executing `--delete`:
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

2. **Verify S3 Access from R (`FounderData`)**:
   Using the **read-only** credentials in a local shell or gitignored `.env`, verify listing, HEAD metadata, and cached download into a fresh temporary cache directory:
   ```bash
   FOUNDER_DATA_BACKEND=s3 \
   FOUNDER_S3_BUCKET=<SHARED_BUCKET> \
   FOUNDER_S3_PREFIX=FounderCalciumStudy/ \
   FOUNDER_CACHE_DIR=/tmp/founder_calcium_test_cache \
   Rscript -e '
     FounderData::foundr_config_refresh()
     print(FounderData::s3_list(""))
     print(FounderData::s3_head("manifest.csv"))
     p <- FounderData::local_path("manifest.csv")
     cat("Cached manifest:", p, "\n")
     print(utils::read.csv(p))
   '
   ```

3. **Verify ETag Refresh (`FOUNDER_ETAG_CHECK_MODE=always`)**:
   - Run a second fetch with `FOUNDER_ETAG_CHECK_MODE=always` against the warm `/tmp/founder_calcium_test_cache` and confirm `local_path("manifest.csv")` validates the ETag cleanly with no re-download when unchanged.
   - Update a tiny non-breaking file (e.g., a whitespace/comment tweak in `help.md`), re-sync to S3, and confirm `FOUNDER_ETAG_CHECK_MODE=always` detects the new ETag and refreshes the cached file cleanly.

---

## 5. Migrate `FounderCalciumStudy/deploy/` & Pin Dependencies

1. **Parameterize `app.R`**:
   Copy [`app_template.R`](https://github.com/byandell-sysgen/FounderTools/blob/main/deploy/posit_connect/app_template.R) into `FounderCalciumStudy/deploy/<AppName>/app.R` and customize:
   - `title` — Founder Calcium Study title.
   - `customSettings` — `condition`, `group = NULL`, `entrykey`, `help = FounderData::local_path("help.md", must_exist = FALSE)`, and `dataset = readRDS(FounderData::local_path("datasets.rds"))`.
   - Remove any bundled `.rds` files from `deploy/<AppName>/` so the deployment directory stays lightweight.
2. **Pin Dependencies & Generate `manifest.json`**:
   ```r
   # Inside FounderCalciumStudy/deploy/<AppName>/
   renv::init()
   renv::install(c(
     "byandell-sysgen/foundr",
     "byandell-sysgen/FounderData",
     "byandell-sysgen/foundrShiny"
   ))
   renv::snapshot()

   rsconnect::writeManifest(appDir = ".", appPrimaryDoc = "app.R")
   ```
   Audit `manifest.json` to confirm:
   - `FounderData`, `foundrShiny`, `foundr`, `fst`, `data.table`, `paws.storage`, and `filelock` are captured.
   - **Zero** `.rds`, `.fst`, or `.env` files are included in the bundle manifest.
3. **Optional Docker Recipe**:
   If testing containerized deployment alongside Posit Connect, copy `FounderTools/deploy/docker/` (`Dockerfile`, `entrypoint.sh`, `launch_Rshiny.sh`, `.env.example`) into `FounderCalciumStudy/deploy/docker/` and create a local gitignored `.env` pointing to `FounderCalciumStudy/`.

---

## 6. End-to-End Verification, Benchmarks & Deployment

### Functional Parity Checklist (`local` and `s3` Backends)
Launch `shiny::runApp("deploy/<AppName>", port = 3838)` first with `FOUNDER_DATA_BACKEND=local` (`FOUNDER_DATA_ROOT=staging/FounderCalciumStudy`), then with `FOUNDER_DATA_BACKEND=s3` (`FOUNDER_S3_PREFIX=FounderCalciumStudy/`, cold cache):

- [ ] App boots cleanly; startup logs show `foundr_config`, `prewarm_on_boot`, and (in `s3` mode) `s3_get` entries with **no secrets printed**.
- [ ] Dataset dropdown lists all expected `FounderCalciumStudy` datasets (`calcium`, `protein`, `basal`) with correct display labels.
- [ ] **Traits** tab renders trait plots and tables matching the legacy RDS app.
- [ ] **Correlations** tab computes top correlations across datasets and caches repeated queries.
- [ ] **Contrasts** tab renders stats/contrasts cleanly and handles absent WGCNA modules (`has_module = FALSE`) without errors.
- [ ] **Times** tab is shown or hidden consistently with `timetraits_index.rds`.
- [ ] **Stats** and **About** (`help.md`) tabs render identically to the legacy app.

### Performance Benchmark Table (Fill In During Execution)

| Metric | Legacy RDS | `FounderData` (`local`) | `FounderData` (`s3`, cold cache) | `FounderData` (`s3`, warm cache) |
| --- | --- | --- | --- | --- |
| Deployment bundle size (MB) | *TBD* | *TBD* | *TBD* | *TBD* |
| App startup / boot time (s) | *TBD* | *TBD* | *TBD* | *TBD* |
| Peak process RAM / RSS (MB) | *TBD* | *TBD* | *TBD* | *TBD* |
| First trait selection latency (ms) | *TBD* | *TBD* | *TBD* | *TBD* |
| Cached trait / tab latency (ms) | *TBD* | *TBD* | *TBD* | *TBD* |

### Posit Connect / Docker Smoke Test
1. Configure Posit Connect **Vars** (see [Posit Connect Deployment](../deploy/posit_connect/README.md#2-configure-posit-connect-vars)) with `FOUNDER_DATA_BACKEND=s3`, `FOUNDER_S3_PREFIX=FounderCalciumStudy/`, `FOUNDER_CACHE_DIR=/tmp/foundr_cache`, `FOUNDER_ETAG_CHECK_MODE=on_stale`, and encrypted read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`.
2. Deploy via git-backed publishing (`manifest.json`) or Docker (`./launch_Rshiny.sh`), verify startup logs, and exercise all tabs in the deployed app.
3. Record any friction points or fixes needed before scaling up to `FounderDietStudy` in Phase 5, and update the live app link in [Packages & Study Repos](../suite/packages.md#foundercalciumstudy-phase-4-pilot) and [Migration Roadmap](../roadmap/README.md).

---

## 7. Phase 4 Execution Log & Decisions

*(To be populated during Phase 4 execution in `FounderCalciumStudy`.)*
