---
title: "Deployment Templates"
nav_order: 3
has_children: true
---

# Deployment Templates

`FounderTools` maintains **study-agnostic** deployment templates for Shiny apps powered by `dataStore`, `foundr`, and `foundrShiny`. Concrete study apps live in their respective study repositories (`AttieLab-Systems-Genetics/Founder*`) and parameterize these templates via `FOUNDER_*` / `AWS_*` environment variables and study-specific `customSettings`.

## In This Section

- [Posit Connect](posit_connect/README.md) — Guide for lightweight `app.R` bundles (`renv`, `rsconnect::writeManifest()`, and Posit Connect **Vars** configuration), paired with `app_template.R`.
- [Docker](docker/README.md) — Generic Shiny Server container template (`Dockerfile`, `entrypoint.sh`, `launch_Rshiny.sh`, `.env.example`) with persistent `/cache` volume support.

## Core Rules for Study Deployments

- **Never bundle `.rds` or `.fst` data files** in deployment directories; serve data from S3 (`FOUNDER_DATA_BACKEND=s3`) or a local mount (`FOUNDER_DATA_BACKEND=local`).
- **Never commit secrets** (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, or `.env` files); configure secrets in Posit Connect **Vars** or local gitignored `.env` files.
- **Keep templates generic**; isolate study titles, `FOUNDER_S3_PREFIX`, `FOUNDER_DATA_SUBSET`, and `customSettings` inside each study repo's `deploy/<AppName>/` directory.

## Related Sections

- [S3 Bucket Layout & Config](../storage/s3_layout.md)
- [Data Preparation & Sync](../storage/data_prep.md)
- [Migration Roadmap](../roadmap/README.md)
