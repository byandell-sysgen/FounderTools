---
title: "Posit Connect"
parent: "Deployment Templates"
nav_order: 1
---

# Posit Connect Deployment

Each study repository deploys a tiny Shiny bundle (`app.R`, `renv.lock`, `manifest.json`) to Posit Connect with **zero bundled data files**. All omics tables are fetched lazily from S3 via `foundr` + `dataStore` and cached on disk.

## Template File

Copy [`app_template.R`](https://github.com/byandell-sysgen/FounderTools/blob/main/deploy/posit_connect/app_template.R) into your study repository's `deploy/<AppName>/app.R` and customize:

- `title` — Study application title.
- `customSettings` — Study-specific `condition`, optional `group`, optional `entrykey`, and `dataset` labels (loaded from `foundr::foundr_local_path("datasets.rds")`).

## 1. Pin Dependencies (`renv` & `manifest.json`)

Because `foundr` imports `byandell/dataStore` (which declares `fst`, `data.table`, `paws.storage`, and `filelock` in `Imports`), `renv::snapshot()` and `rsconnect::writeManifest()` capture all S3/FST dependencies automatically:

```r
# Inside deploy/<AppName>/
renv::init()
pak::pak(c(
  "byandell/dataStore",
  "byandell-sysgen/foundr",
  "byandell-sysgen/foundrShiny"
))
renv::snapshot()

rsconnect::writeManifest(appDir = ".", appPrimaryDoc = "app.R")
```

Verify that no `.rds`, `.fst`, or `.env` files are listed in `manifest.json`.

## 2. Configure Posit Connect **Vars**

In the Posit Connect content dashboard → **Vars**, set the environment variables for your study prefix:

| Variable | Example Value | Secret? |
| --- | --- | --- |
| `FOUNDER_DATA_BACKEND` | `s3` | No |
| `FOUNDER_S3_BUCKET` | `<SHARED_BUCKET>` | No |
| `FOUNDER_S3_PREFIX` | `<StudyPrefix>/` | No |
| `FOUNDER_S3_ENDPOINT` | `https://<S3_ENDPOINT>` *(if on-prem S3/MinIO)* | No |
| `FOUNDER_S3_REGION` | `us-east-1` | No |
| `FOUNDER_S3_FORCE_PATH_STYLE` | `true` | No |
| `AWS_ACCESS_KEY_ID` | `<read-only access key>` | **Yes** |
| `AWS_SECRET_ACCESS_KEY` | `<read-only secret key>` | **Yes** |
| `FOUNDER_CACHE_DIR` | `/tmp/foundr_cache` | No |
| `FOUNDER_CACHE_MAX_GB` | `10` | No |
| `FOUNDER_ETAG_CHECK_MODE` | `on_stale` | No |
| `FOUNDER_ETAG_CHECK_TTL_SECONDS` | `600` | No |
| `FOUNDER_PREWARM` | `true` | No |
| `FOUNDER_FUTURE_WORKERS` | `4` | No |
| `FOUNDER_DATA_SUBSET` | *(optional comma-separated dataset keys)* | No |

## 3. Local Smoke Test Before Publishing

Test both `local` and `s3` backends locally before pushing `manifest.json`:

```bash
# Local FST staging test (use an absolute path since Shiny sets wd to appDir)
FOUNDER_DATA_BACKEND=local \
FOUNDER_DATA_ROOT="$PWD/staging/<StudyPrefix>" \
Rscript -e 'shiny::runApp("deploy/<AppName>", port = 3838)'
```

Check startup logs for `foundr_config`, `prewarm_on_boot`, and (in `s3` mode) `s3_get` entries without any leaked credentials.

## Related Pages

- [AWS S3 Bucket Guide (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/)
- [S3 Bucket Layout & Config](../../storage/s3_layout.md)
- [Docker Deployment](../docker/README.md)
- [Migration Roadmap](../../roadmap/README.md)
