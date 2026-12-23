---
title: "S3 & FST Data Layer"
nav_order: 2
has_children: true
---

# S3 & FST Data Layer

The Founder suite replaces eager monolithic `.rds` loading with a per-dataset `.fst` store backed by either local disk (`FOUNDER_DATA_BACKEND=local`) or a shared S3 bucket (`FOUNDER_DATA_BACKEND=s3`) with a multi-process LRU disk cache.

## In This Section

- [S3 Bucket Layout & Config](s3_layout.md) — Shared S3 bucket prefix conventions, per-study directory schema, `FOUNDER_*` / `AWS_*` environment variables, and read-only IAM policy template.
- [Data Preparation & Sync](data_prep.md) — End-to-end preprocessing workflow from `foundrHarmony` through `foundr::foundr_build_fst_store()` to `aws s3 sync` / `rclone sync`.

## Related Sections

- [Architecture & Data Flow](../suite/architecture.md) — How `dataStore`, `foundr`, and `foundrShiny` consume the FST/S3 store.
- [Deployment Templates](../deploy/README.md) — Passing `FOUNDER_*` and `AWS_*` variables in Posit Connect and Docker.
