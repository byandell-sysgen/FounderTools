---
title: "Docker"
parent: "Deployment Templates"
nav_order: 2
---

# Docker Deployment

The generic Docker templates run `foundrShiny` + `foundr` + `dataStore` on `rocker/shiny-verse:4.4` with an on-disk LRU cache mounted at `/cache` and runtime configuration supplied via a gitignored `.env` file.

## Template Files

All files in [`deploy/docker/`](https://github.com/byandell-sysgen/FounderTools/tree/main/deploy/docker) are study-agnostic and excluded from Jekyll site builds:

- `Dockerfile` — Builds a Shiny Server image on `rocker/shiny-verse:4.4` with `dataStore`, `foundr`, and `foundrShiny` installed.
- `entrypoint.sh` — Propagates `FOUNDER_*` and `AWS_*` environment variables to `/srv/shiny-server/.Renviron`, prepares `/cache` permissions for the `shiny` user, and launches `shiny-server`.
- `launch_Rshiny.sh` — Helper script to build and launch the container with `--env-file .env` and a persistent host cache mount.
- `.env.example` — Template environment file with `<StudyPrefix>/` and `<SHARED_BUCKET>` placeholders.

## Quickstart (Inside a Study Deployment Folder)

1. Copy the template files from `FounderTools/deploy/docker/` and `FounderTools/deploy/posit_connect/app_template.R` (as `app.R`) into your study repo's `deploy/<AppName>/` directory.
2. Create a local gitignored `.env` from `.env.example`:
   ```bash
   cp .env.example .env
   ```
   Fill in `FOUNDER_S3_BUCKET`, `FOUNDER_S3_PREFIX=<StudyPrefix>/`, `FOUNDER_S3_ENDPOINT` (if applicable), and read-only `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`.
3. Build and launch:
   ```bash
   chmod +x entrypoint.sh launch_Rshiny.sh
   ./launch_Rshiny.sh
   ```
4. Open `http://localhost:3838` and inspect container logs (`docker logs -f <container>`) to confirm `foundr_config` and `prewarm_on_boot` initialized cleanly.

## Local Backend Testing in Docker

To test a local staged FST store without S3 credentials, set `FOUNDER_DATA_BACKEND=local` and `FOUNDER_DATA_ROOT=/data` in `.env`, then mount your staging directory with `-v /path/to/staging/<StudyPrefix>:/data:ro`.

## Related Pages

- [S3 Bucket Layout & Config](../../storage/s3_layout.md)
- [Posit Connect Deployment](../posit_connect/README.md)
- [Migration Roadmap](../../roadmap/README.md)
