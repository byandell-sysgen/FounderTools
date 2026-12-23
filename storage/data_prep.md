---
title: "Data Preparation & Sync"
parent: "S3 & FST Data Layer"
nav_order: 2
---

# Data Preparation & Sync

Data preparation runs inside each **study repository** (e.g., `FounderCalciumStudy`, `FounderDietStudy`) using `foundrHarmony` and `foundr::foundr_build_fst_store()`. Keeping the Founder writer (`foundr_build_fst_store()`) and reader (`foundrStore()`, `get_trait_*()`) in `foundr`—backed by `byandell/dataStore`—guarantees schema parity across pipelines and Shiny apps.

## End-to-End Workflow

```mermaid
flowchart LR
  RAW["Raw Study Data"] --> HARM["foundrHarmony / Study Harmonization"]
  HARM --> BUILD["foundr::foundr_build_fst_store()"]
  BUILD --> STAGE["Local Staging Dir (staging/<StudyPrefix>/)"]
  STAGE --> LOCAL["Local Smoke Test (FOUNDER_DATA_BACKEND=local)"]
  STAGE --> SYNC["aws s3 sync / rclone sync"]
  SYNC --> S3["Shared S3 Bucket (<StudyPrefix>/)"]
```

## 1. Build the FST Store in R

After harmonization produces `traitData`, `traitSignal`, `traitStats` (and optional `traitModule`, `datasets`, and `help.md`), emit the standardized FST store to a local staging directory:

```r
foundr::foundr_build_fst_store(
  traitData   = traitData,
  traitSignal = traitSignal,
  traitStats  = traitStats,
  traitModule = traitModule,            # NULL if study has no WGCNA modules
  datasets    = datasets,               # named vector/list of dataset titles
  help_path   = "help.md",              # optional
  out_dir     = "staging/<StudyPrefix>",
  compress    = 50
)
```

For batch or scripted conversion from existing `.rds` files, `foundr` also ships a generic CLI wrapper (`inst/scripts/prepare_foundr_fst.R`) supporting `--dry-run` and `--datasets`:

```bash
Rscript -e 'system.file("scripts/prepare_foundr_fst.R", package = "foundr")'
Rscript /path/to/prepare_foundr_fst.R \
  --input-dir path/to/harmonized_rds \
  --output-dir staging/<StudyPrefix> \
  --dry-run
```

## 2. Validate Locally Before Uploading

Before syncing to S3, verify the staged store with `FOUNDER_DATA_BACKEND=local`:

```bash
FOUNDER_DATA_BACKEND=local \
FOUNDER_DATA_ROOT=staging/<StudyPrefix> \
Rscript -e '
  store <- foundr::foundrStore()
  print(foundr::get_dataset_names(store))
  print(foundr::get_order_terms(store))
'
```

## 3. Sync Staging Directory to S3

Sync the staged directory to the study's prefix in the shared bucket. Always preview with `--dryrun` (AWS CLI) or `--dry-run` (`rclone`) before running with `--delete`.

### Using AWS CLI (`aws s3 sync`)

```bash
# Preview changes first
aws s3 sync staging/<StudyPrefix>/ s3://<SHARED_BUCKET>/<StudyPrefix>/ \
  --endpoint-url https://<S3_ENDPOINT> \
  --delete --dryrun

# Execute sync
aws s3 sync staging/<StudyPrefix>/ s3://<SHARED_BUCKET>/<StudyPrefix>/ \
  --endpoint-url https://<S3_ENDPOINT> \
  --delete
```

*(Omit `--endpoint-url` when targeting standard AWS S3.)*

### Using `rclone` (MinIO / Ceph / UW On-Prem S3)

```bash
# Preview changes first
rclone sync staging/<StudyPrefix>/ <rclone_remote>:<SHARED_BUCKET>/<StudyPrefix>/ --dry-run

# Execute sync
rclone sync staging/<StudyPrefix>/ <rclone_remote>:<SHARED_BUCKET>/<StudyPrefix>/ --progress
```

### Using Globus File Manager (Institutional S3 Collections)

If your S3 bucket is exposed as a Globus collection, transfer the `<StudyPrefix>` folder from your local `staging/` directory to the S3 bucket root (`/`) using Globus Connect Personal (with sync enabled for updates). See [Option 3: Globus File Manager (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/#option-3-globus-file-manager-institutional-s3-collections) for step-by-step instructions and how to map Globus `Collection`/`Path` to `FOUNDER_S3_BUCKET`/`FOUNDER_S3_PREFIX`.

## 4. Verify S3 Freshness & ETag Refresh

After syncing updated data, apps running with `FOUNDER_ETAG_CHECK_MODE=on_stale` automatically refresh cached objects once `FOUNDER_ETAG_CHECK_TTL_SECONDS` (default `600` seconds) elapses. For immediate verification in a local test session, set `FOUNDER_ETAG_CHECK_MODE=always`.

## Related Pages

- [AWS S3 Bucket Guide (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/)
- [S3 Bucket Layout & Config](s3_layout.md)
- [Posit Connect Deployment](../deploy/posit_connect/README.md)
- [Docker Deployment](../deploy/docker/README.md)
