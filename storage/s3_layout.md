---
title: "S3 Bucket Layout & Config"
parent: "S3 & FST Data Layer"
nav_order: 1
---

# S3 Bucket Layout & Config

Study applications built on `dataStore`, `foundr`, and `foundrShiny` share a single S3 bucket (the same bucket, endpoint, region, path-style setting, and IAM model used by [AttieLab-QTL-Viewer-deployment](https://github.com/AttieLab-Systems-Genetics/AttieLab-QTL-Viewer-deployment/blob/main/DEVELOPER.md)), isolated per study via `FOUNDER_S3_PREFIX`.

## Shared Bucket Prefix Convention

Prefixes are configured per study repository—never hardcoded in `dataStore`, `foundr`, or `foundrShiny`:

- `<StudyPrefix>/` — Generic template placeholder used across `FounderTools/deploy/`.
- `FounderCalciumStudy/` — Pilot study app.
- `FounderDietStudy/` — Full multi-omics diet study app.
- `FounderLiverDietStudy/` — Liver-focused subset (either its own prefix or `FounderDietStudy/` filtered via `FOUNDER_DATA_SUBSET`).

## Standard Study Prefix Schema

Each study prefix under `FOUNDER_S3_PREFIX` (or `FOUNDER_DATA_ROOT` when `FOUNDER_DATA_BACKEND=local`) uses the same directory layout:

```text
<FOUNDER_S3_PREFIX>/
├── manifest.csv                 # Pinned: dataset registry, row counts, file availability flags
├── datasets.rds                 # Pinned: named vector/list mapping dataset keys to display titles
├── terms_index.rds              # Pinned: unique statistical terms (for mainParServer order_choices)
├── timetraits_index.rds         # Pinned: precomputed foundr::timetraitsall() table (may be empty)
├── help.md                      # Pinned (optional): rendered help documentation for About tab
└── datasets/
    ├── <DatasetA>/
    │   ├── Data.fst             # Sorted by `trait`
    │   ├── Data_rows.fst        # Sidecar: trait, .row_min, .row_max
    │   ├── Signal.fst           # Sorted by `trait`
    │   ├── Signal_rows.fst      # Sidecar: trait, .row_min, .row_max
    │   ├── Stats.fst            # Sorted by `term`, `p.value`
    │   └── Module.rds           # Optional: WGCNA nested list for this dataset only
    └── <DatasetB>/
        └── ...
```

### Why This Layout Scales

- **Sub-second boot**: Startup fetches only ~5 tiny pinned files (< 1–2 MB total) rather than loading hundreds of MB of `.rds` tables into RAM.
- **Fast dataset switching**: Selecting a dataset loads only that dataset's columnar `Stats.fst`.
- **O(1) trait slicing**: Selecting individual traits reads only `[.row_min, .row_max]` from `Data.fst` and `Signal.fst` using the `*_rows.fst` sidecar index.
- **Lazy WGCNA modules**: `Module.rds` is partitioned per dataset and fetched only when a user opens **Contrasts → Module/Group** (and omitted when `has_module = FALSE` in `manifest.csv`).

## Environment Variables (`FOUNDER_*` and `AWS_*`)

`foundr::foundr_config()` delegates to `dataStore::datastore_config(env_prefix = "FOUNDER")`, mirroring `AttieLab-QTL-Viewer`'s `QTLAPP_*` convention with generic `FOUNDER_*` names while keeping standard `AWS_*` credential variables:

| Variable | Default | Description |
| --- | --- | --- |
| `FOUNDER_DATA_BACKEND` | `local` | Storage backend: `local` or `s3`. |
| `FOUNDER_DATA_ROOT` | `"."` | Root directory when `backend=local` (overridden by study app or env). |
| `FOUNDER_S3_BUCKET` | *(none)* | Shared S3 bucket name (required when `backend=s3`). |
| `FOUNDER_S3_PREFIX` | `""` | Study/instance prefix in the shared bucket (e.g., `<StudyPrefix>/`). |
| `FOUNDER_S3_ENDPOINT` | *(AWS default)* | HTTPS URL for on-prem MinIO/Ceph/UW S3 endpoint. |
| `FOUNDER_S3_REGION` | `us-east-1` | S3 region (falls back to `AWS_DEFAULT_REGION`). |
| `FOUNDER_S3_FORCE_PATH_STYLE` | `true` | Path-style URLs for MinIO/Ceph compatibility. |
| `AWS_ACCESS_KEY_ID` | *(none)* | S3 access key (stored encrypted in Posit Connect Vars or local `.env`). |
| `AWS_SECRET_ACCESS_KEY` | *(none)* | S3 secret key (stored encrypted in Posit Connect Vars or local `.env`). |
| `FOUNDER_CACHE_DIR` | `file.path(tempdir(), "foundr_cache")` | On-disk cache directory (`/cache` in Docker; `/tmp/foundr_cache` on Posit Connect). |
| `FOUNDER_CACHE_MAX_GB` | `10` | Disk cache cap before LRU eviction of unpinned files. |
| `FOUNDER_ETAG_CHECK_MODE` | `on_stale` | Cache freshness mode: `never`, `on_stale`, or `always`. |
| `FOUNDER_ETAG_CHECK_TTL_SECONDS` | `600` | ETag re-verification TTL for `on_stale` mode. |
| `FOUNDER_PREWARM` | `true` | Pre-fetch small pinned metadata and index files on boot. |
| `FOUNDER_FUTURE_WORKERS` | `4` | Parallel background workers for S3 prefetching. |
| `FOUNDER_DATA_SUBSET` | `""` | Optional comma-separated list of dataset keys to expose (empty = all datasets in `manifest.csv`). |

## Read-Only IAM Policy Template

Deployed Shiny apps only require read-only access scoped to their study prefix. Replace `<SHARED_BUCKET>` and `<StudyPrefix>` when provisioning credentials:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ListStudyPrefix",
      "Effect": "Allow",
      "Action": ["s3:ListBucket"],
      "Resource": ["arn:aws:s3:::<SHARED_BUCKET>"],
      "Condition": {
        "StringLike": {
          "s3:prefix": ["<StudyPrefix>/*"]
        }
      }
    },
    {
      "Sid": "ReadStudyObjects",
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:HeadObject"],
      "Resource": ["arn:aws:s3:::<SHARED_BUCKET>/<StudyPrefix>/*"]
    }
  ]
}
```

Never commit live credentials, `.env` files, or bucket secrets to Git.

## Related Pages

- [AWS S3 Bucket Guide (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/)
- [Data Preparation & Sync](data_prep.md)
- [Posit Connect Deployment](../deploy/posit_connect/README.md)
- [Docker Deployment](../deploy/docker/README.md)
