---
title: "Phase 6: S3 & Posit Connect Rollout"
grand_parent: "Guides"
parent: "Design & Migration"
nav_order: 7
---

# Phase 6: Shared S3 Rollout, Posit Connect Deployment & Suite Wrap-Up

> [!NOTE]
> **Prerequisite**: Read-only S3 API credentials (`AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`), bucket name, and endpoint configuration for the shared Attie Lab S3 bucket. Both pilot (`FounderCalciumStudy`, [Phase 4](./phase4.md)) and scale-up (`FounderDietStudy`, [Phase 5](./phase5.md)) studies have already passed full local FST parity and benchmark verification (`FOUNDER_DATA_BACKEND=local`).

Phase 6 completes the deferred S3 and production deployment tracks across the Founder suite, bringing both [`FounderCalciumStudy`](https://github.com/AttieLab-Systems-Genetics/FounderCalciumStudy) and [`FounderDietStudy`](https://github.com/AttieLab-Systems-Genetics/FounderDietStudy) live on Posit Connect (and optionally Docker) backed by the shared S3 bucket, and finalizes suite-wide documentation and optional `foundrHarmony` integration.

*(See [plan.md](./plan.md), [phase4.md](./phase4.md), [phase5.md](./phase5.md), [dataStore Refactor](../datastore/README.md), [AWS S3 Bucket Guide](https://byandell.github.io/DocumentTools/github/connect/s3bucket/), [S3 Bucket Layout & Config](../../storage/s3_layout.md), [Posit Connect Deployment](../../deploy/posit_connect/README.md), and [Migration Roadmap](../../roadmap/README.md) for suite-wide context.)*

---

## 1. Pre-Flight: Upstream Push & Shared S3 Upload

Before testing `FOUNDER_DATA_BACKEND=s3` or publishing to Posit Connect:

1. **Verify Upstream GitHub Repositories Are Pushed**:
   Ensure the commits captured in `manifest.json` are pushed to GitHub so Posit Connect can install exact package SHAs:
   - `byandell/dataStore` (`0.1.0`)
   - `byandell-sysgen/foundr` (`1.6.0`)
   - `byandell-sysgen/foundrShiny` (`0.6.2`)
   - `AttieLab-Systems-Genetics/FounderCalciumStudy` (`deployCalcium/app.R` + `manifest.json`)
   - `AttieLab-Systems-Genetics/FounderDietStudy` (`deploy/FounderDietStudy/app.R` + `manifest.json`)
2. **Upload Staged FST Stores to Shared S3 Prefixes**:
   Transfer both locally verified staging directories to their respective prefixes in `<SHARED_BUCKET>` (via [Globus File Manager](https://byandell.github.io/DocumentTools/github/connect/s3bucket/#option-3-globus-file-manager-institutional-s3-collections), `aws s3 sync`, or `rclone sync`):
   - `staging/FounderCalciumStudy/` (`9.2 MB`) → `s3://<SHARED_BUCKET>/FounderCalciumStudy/`
   - `staging/FounderDietStudy/` (`681 MB`) → `s3://<SHARED_BUCKET>/FounderDietStudy/`
   Confirm `manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, `help.md`, and `datasets/<ds>/` sit directly under each prefix (no doubled `FounderDietStudy/FounderDietStudy/` nesting).

---

## 2. S3 Connectivity, ETag Freshness & LRU Cache Verification

Run read-only S3 checks locally (using a clean `/tmp` cache directory and credentials in `.env` or shell environment — never committed to Git):

### 2.1 Connectivity & Prewarm Check (Both Study Prefixes)
```bash
for PREFIX in FounderCalciumStudy/ FounderDietStudy/; do
  echo "=== Testing prefix: $PREFIX ==="
  FOUNDER_DATA_BACKEND=s3 \
  FOUNDER_S3_BUCKET=<SHARED_BUCKET> \
  FOUNDER_S3_PREFIX="$PREFIX" \
  FOUNDER_CACHE_DIR="/tmp/founder_s3_test_${PREFIX%/}" \
  Rscript -e '
    cfg <- foundr::foundr_config_refresh()
    cat("Listed keys:", length(dataStore::s3_list("", cfg = cfg)), "\n")
    print(dataStore::s3_head("manifest.csv", cfg = cfg))
    foundr::foundr_prewarm_on_boot()
    store <- foundr::foundrStore()
    cat("Datasets:", paste(foundr::get_dataset_names(store), collapse = ", "), "\n")
    cat("Time traits:", nrow(foundr::get_timetraits(store) %||% data.frame()), "\n")
  '
done
```

### 2.2 ETag Freshness Verification (`FOUNDER_ETAG_CHECK_MODE=always`)
1. Re-run `foundr::foundr_local_path("help.md")` against the warm `/tmp/founder_s3_test_FounderCalciumStudy` cache with `FOUNDER_ETAG_CHECK_MODE=always` and verify **no re-download** occurs when the ETag is unchanged.
2. Make a trivial non-breaking edit to `help.md`, re-upload to S3, re-run with `FOUNDER_ETAG_CHECK_MODE=always`, and confirm `dataStore` detects the ETag mismatch and refreshes the cached file atomically.

### 2.3 LRU Eviction Verification (`FOUNDER_CACHE_MAX_GB`)
Against `FounderDietStudy/` (where `LivIso` is `541 MB` and `LivRna` is `106 MB`), set a tight temporary cap (e.g., `FOUNDER_CACHE_MAX_GB=0.25`) and query `LivRna`, `PlaMet`, and `LivMet` sequentially:
- Confirm `.datastore_cache_index.rds` stays under the configured cap by evicting the oldest unpinned `.fst` files.
- Confirm pinned metadata (`manifest.csv`, `datasets.rds`, `terms_index.rds`, `timetraits_index.rds`, `help.md`, and `*_rows.fst` sidecars) are **never** evicted.

---

## 3. S3 Cold-Cache vs. Warm-Cache Benchmarks

Measure and record S3 performance for both studies (and copy the results back into the deferred S3 columns of [Phase 4](./phase4.md#performance-benchmark-table-fill-in-during-execution) and [Phase 5](./phase5.md#performance-benchmark-table-fill-in-during-execution)):

| Study | Metric | `local` Baseline | `s3` (Cold Cache) | `s3` (Warm Cache) |
| --- | --- | --- | --- | --- |
| `FounderCalciumStudy` | Boot + `prewarm_on_boot()` (s) | `0.739` | *TBD* | *TBD* |
| `FounderCalciumStudy` | Peak RSS (MB) | `227.8` | *TBD* | *TBD* |
| `FounderCalciumStudy` | First / cached trait latency (ms) | `51.0` / `4.0` | *TBD* | *TBD* |
| `FounderDietStudy` | Boot + `prewarm_on_boot()` (s) | `0.75` | *TBD* | *TBD* |
| `FounderDietStudy` | Peak RSS (MB) | `211.2` (boot) / `491.8` (queries) | *TBD* | *TBD* |
| `FounderDietStudy` | First / cached `LivRna` latency (ms) | `50.0` / `8.0` | *TBD* | *TBD* |
| `FounderDietStudy` | Lazy `Module.rds` load (`LivRna`, ms) | `25.0` (`0.0` cached) | *TBD* | *TBD* |

---

## 4. Posit Connect Production Deployment

Deploy both study apps via git-backed publishing using their zero-data `manifest.json` bundles (see [Posit Connect Deployment](../../deploy/posit_connect/README.md)):

### 4.1 Posit Connect **Vars** Configuration

| Variable | `FounderCalciumStudy` | `FounderDietStudy` |
| --- | --- | --- |
| `FOUNDER_DATA_BACKEND` | `s3` | `s3` |
| `FOUNDER_S3_BUCKET` | `<SHARED_BUCKET>` | `<SHARED_BUCKET>` |
| `FOUNDER_S3_PREFIX` | `FounderCalciumStudy/` | `FounderDietStudy/` |
| `FOUNDER_S3_ENDPOINT` | *(UW/MinIO endpoint, if applicable)* | *(UW/MinIO endpoint, if applicable)* |
| `FOUNDER_S3_REGION` | `us-east-1` *(or bucket region)* | `us-east-1` *(or bucket region)* |
| `FOUNDER_S3_FORCE_PATH_STYLE` | `true` | `true` |
| `FOUNDER_CACHE_DIR` | `/tmp/foundr_cache` | `/tmp/foundr_cache` |
| `FOUNDER_CACHE_MAX_GB` | `2` | `10` |
| `FOUNDER_ETAG_CHECK_MODE` | `on_stale` | `on_stale` |
| `AWS_ACCESS_KEY_ID` | *(encrypted read-only key)* | *(encrypted read-only key)* |
| `AWS_SECRET_ACCESS_KEY` | *(encrypted read-only secret)* | *(encrypted read-only secret)* |

### 4.2 Production Smoke-Test Checklist
- [ ] `FounderCalciumStudy` (`deployCalcium/`): builds cleanly on Posit Connect from `manifest.json`, logs `[dataStore:FOUNDER]` with **zero secrets**, and passes all tabs (**Traits**, **Correlations**, **Contrasts**, **Stats**, **About**; **Times** hidden).
- [ ] `FounderDietStudy` (`deploy/FounderDietStudy/`): builds cleanly on Posit Connect from `manifest.json`, logs `[dataStore:FOUNDER]` with **zero secrets**, and passes all tabs (**Traits** across `Physio`/`LivRna`/`LivIso`, **Correlations**, **Contrasts → Stats & Module/Group**, **Times**, **Stats**, **About**).
- [ ] Verify Posit Connect process RAM stays well below server memory limits during multi-dataset browsing and `LivIso`/`LivRna` queries.

---

## 5. Optional Docker Container Smoke Test

If containerized deployment is also desired alongside Posit Connect (see [Docker Deployment](../../deploy/docker/README.md)):
1. Copy `FounderTools/deploy/docker/` (`Dockerfile`, `entrypoint.sh`, `launch_Rshiny.sh`, `.env.example`) into a study repo (or test directly with a gitignored `.env`).
2. Launch `./launch_Rshiny.sh` with `FOUNDER_DATA_BACKEND=s3`, verify `/cache` persistence across container restarts, and confirm no secrets leak in `docker logs`.

---

## 6. Optional `foundrHarmony` Integration & Suite Wrap-Up

1. **Optional `foundrHarmony` FST Export**:
   - Add `foundr` to `Suggests` in `byandell-sysgen/foundrHarmony/DESCRIPTION` (guarded with `requireNamespace("foundr", quietly = TRUE)`).
   - Document or add a convenience wrapper calling `foundr::foundr_build_fst_store()` at the end of harmonization pipelines; verify with `devtools::document()` and `devtools::check()`.
2. **Update Live App Links & Suite Status**:
   - Add verified Posit Connect URLs to [Packages & Study Repos](../../suite/packages.md) and mark Phases 4–6 complete in [Migration Roadmap](../../roadmap/README.md).
   - Confirm intermediate `byandell-sysgen/FounderData` is cleanly archived/deprecated with a pointer to `byandell/dataStore` + `byandell-sysgen/foundr`.
3. **Final Documentation Audit**:
   - Run link audit (`check-links`) and Just-the-Docs frontmatter verification across `FounderTools`.

---

## 7. Phase 6 Execution Log & Decisions

*(To be filled in once read-only S3 credentials are available and production deployments are executed.)*
