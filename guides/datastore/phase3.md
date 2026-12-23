---
title: "Phase 3: Docs, Templates & Cleanup"
grand_parent: "Guides"
parent: "dataStore Refactor"
nav_order: 4
---

# Phase 3: Update Documentation, Deployment Templates & Retire `FounderData`

Phase 3 completes the `dataStore` refactor by updating all active documentation, deployment templates, and workspace files across `FounderTools` and `AttieLabData` to reflect the clean split (`byandell/dataStore` + `byandell-sysgen/foundr`), validating links and Jekyll frontmatter with `DocumentTools` skills (`check-links`, `refactor-docs`, `agents-craft`), and retiring `byandell-sysgen/FounderData`.

*(Historical migration records in [guides/design/](../design/README.md) are intentionally preserved as-is; only active suite docs, templates, and roadmaps are updated.)*

---

## 1. Pre-Phase-3 Checkpoints *(Manual)*

Before finalizing `FounderCalciumStudy/deployCalcium/manifest.json` and archiving `FounderData`:

1. **Commit & push `byandell-sysgen/foundr` and `byandell-sysgen/foundrShiny`** from Phase 2.
2. **Regenerate `FounderCalciumStudy/deployCalcium/manifest.json`** once `foundr` and `foundrShiny` are pushed:
   ```bash
   cd /Users/brianyandell/Documents/GitHub/attie/FounderCalciumStudy
   Rscript -e 'pak::pak(c("byandell/dataStore", "byandell-sysgen/foundr", "byandell-sysgen/foundrShiny"))'
   Rscript -e 'rsconnect::writeManifest("deployCalcium")'
   ```
   Verify `manifest.json` records `byandell/dataStore` and has zero `FounderData` entries.

---

## 2. Update `FounderTools` Documentation, Templates & Workspace

### A. Root Governance & Workspace (`agents-craft` skill)
- **`AGENTS.md`**: Replace `FounderData` with `byandell/dataStore` (generic local/S3 + LRU cache + FST row slicing) and `foundr` (Founder-specific store builder & dual-mode accessors).
- **`README.md`**: Update the Suite Repositories table (replace `FounderData` row with `byandell/dataStore`, update `foundr` description/status, link to `guides/datastore/`).
- **`FounderTools.code-workspace`**: Replace `{ "name": "FounderData", "path": "../FounderData" }` with `{ "name": "dataStore", "path": "../../dataStore" }`.

### B. Suite & Storage Docs (`refactor-docs` skill)
- **`suite/README.md`**: Update package list (`dataStore`, `foundr`, `foundrShiny`, `foundrHarmony`).
- **`suite/architecture.md`**:
  - Update Mermaid architecture & data-flow diagrams to show `foundrShiny` → `foundr` (`foundrStore()`, `get_trait_*()`, `foundr_build_fst_store()`) → `dataStore` (`local_path()`, `read_fst_rows()`, `s3_cache`, `s3_io`).
  - Update Responsibility Matrix and Dependency Boundary table (`dataStore` = pure CRAN deps; `foundr` imports `dataStore`; `foundrShiny` imports `foundr` with zero direct storage deps).
- **`suite/packages.md`**: Replace the `FounderData` section with `byandell/dataStore` (Active) and update `foundr`, `foundrShiny`, `foundrHarmony`, and `FounderCalciumStudy` boundaries.
- **`storage/README.md`**, **`storage/s3_layout.md`**, **`storage/data_prep.md`**:
  - Replace `FounderData::foundr_build_fst_store()` → `foundr::foundr_build_fst_store()`, `FounderData::foundr_config()` → `foundr::foundr_config()` (noting delegation to `dataStore::datastore_config(env_prefix = "FOUNDER")`), `FounderData::foundrStore()` → `foundr::foundrStore()`, and `FounderData::get_*()` → `foundr::get_*()`.
  - Update `system.file("scripts/prepare_foundr_fst.R", package = "foundr")`.

### C. Deployment Templates (`deploy/`)
Keep all templates strictly study-agnostic (`FOUNDER_*` / `AWS_*` env vars, `<StudyPrefix>/` placeholders):
- **`deploy/README.md`**: Update `FounderData` → `foundr` + `dataStore`.
- **`deploy/posit_connect/app_template.R`**:
  - Replace `library(FounderData)` with `library(foundr)`.
  - Replace `FounderData::prewarm_on_boot()` → `foundr::foundr_prewarm_on_boot()`, `FounderData::foundrStore()` → `foundr::foundrStore()`, and `FounderData::local_path(...)` → `foundr::foundr_local_path(...)`.
- **`deploy/posit_connect/README.md`**: Update package list (`byandell/dataStore`, `byandell-sysgen/foundr`, `byandell-sysgen/foundrShiny`) using `pak::pak(...)` and `foundr::foundr_local_path("datasets.rds")`.
- **`deploy/docker/Dockerfile`** & **`deploy/docker/README.md`**: Replace `"byandell-sysgen/FounderData"` with `"byandell/dataStore"` (using `pak::pak` or `remotes::install_github`).

### D. Roadmap (`roadmap/README.md`)
- Note under Phase 2 that `byandell-sysgen/FounderData` was subsequently refactored into `byandell/dataStore` (generic storage/cache/FST layer) + `byandell-sysgen/foundr` (Founder store schema & accessors), linking to [dataStore Refactor Guides](README.md).
- Update Phase 4/5 bullet references from `FounderData::foundr_build_fst_store()` → `foundr::foundr_build_fst_store()`.

---

## 3. Update Cross-Repo References in `AttieLabData`

- **`../../attie/AttieLabData/roadmap/repos.md`**: Update `FounderTools` description (replace `FounderData` with `byandell/dataStore` + `foundr`) and add a row for `byandell/dataStore` if appropriate.
- **`../../attie/AttieLabData/guides/design.md`**: Update Mermaid diagram and companion-metarepo table to replace `FounderData` with `dataStore` + `foundr`.

---

## 4. Verification (`check-links` & `refactor-docs` Skills)

1. **Zero stale active references**:
   ```bash
   grep -rn "FounderData" AGENTS.md README.md FounderTools.code-workspace suite/ storage/ deploy/
   ```
   (Confirm 0 unintended matches outside historical notes in `roadmap/README.md` and `guides/`.)
2. **Frontmatter & single H1 audit**: Verify every modified `.md` file has valid 3-level Just-the-Docs frontmatter (`title`, `parent`, optional `grand_parent`, non-colliding `nav_order`) and exactly one `# H1`.
3. **External & internal link audit**:
   ```bash
   python3 /Users/brianyandell/Documents/GitHub/DocumentTools/scripts/check_links.py
   ```
   (Confirm exit code 0 / no broken HTTP >= 400 links.)
4. **Site build check** *(if Jekyll is installed locally)*: `bundle exec jekyll build`.

---

## 5. Empirical Execution & Verification Log *(Completed)*

- **Updated `FounderTools` active docs, templates, and workspace**:
  - Root & workspace: `AGENTS.md`, `README.md`, `FounderTools.code-workspace` (`../FounderData` → `../../dataStore`).
  - Docs: `suite/README.md`, `suite/architecture.md`, `suite/packages.md`, `storage/README.md`, `storage/s3_layout.md`, `storage/data_prep.md`, `roadmap/README.md`.
  - Deployment templates: `deploy/README.md`, `deploy/posit_connect/README.md`, `deploy/posit_connect/app_template.R`, `deploy/docker/README.md`, `deploy/docker/Dockerfile`.
- **Updated `AttieLabData`** *(separate peer metarepo at `../../attie/AttieLabData`, intentionally outside `FounderTools.code-workspace`; commit/push separately)*:
  - `roadmap/repos.md` (line 29): Updated the `FounderTools` row in the Coordinated Repositories table from `foundr, FounderData, ...` to `byandell/dataStore, foundr, ...`.
  - `guides/design.md` (lines 91 and 116): Updated the `CROSS_ORG` Mermaid diagram node (`FT[...]`) and the Coordinated Repository Matrix row for `FounderTools` to replace `FounderData` with `byandell/dataStore` + `foundr`.
- **Prepared `FounderData` deprecation notice**: Added `[!IMPORTANT]` deprecation banner at the top of `byandell-sysgen/FounderData/README.md` pointing to `byandell/dataStore` and `byandell-sysgen/foundr`.
- **Verification**:
  - `grep -rn "FounderData"` across active `FounderTools` files (`AGENTS.md`, `README.md`, `FounderTools.code-workspace`, `suite/`, `storage/`, `deploy/`) and `AttieLabData`: **0 stale references**.
  - Internal relative Markdown link audit across all 24 `.md` files in `FounderTools`: **0 broken relative links**.
  - `DocumentTools/scripts/check_links.py`: **48/53 references HTTP 200** (including `https://github.com/byandell/dataStore`); the only 5 flagged entries were `http://localhost:3838` (local Docker preview) and 4× GitHub HTTP `429` rate-limit responses on `AttieLab-QTL-Viewer-deployment/blob/main/DEVELOPER.md` (not 404).

---

## 6. Retire `byandell-sysgen/FounderData` *(Manual Final Step)*

Once `foundr`, `foundrShiny`, `FounderCalciumStudy`, `FounderTools`, and `AttieLabData` are committed and pushed, retire `byandell-sysgen/FounderData` in three steps:

### 1. Commit and push the deprecation notice *(must be done before archiving)*

Archiving makes a repository read-only on GitHub, so commit and push the updated `README.md` banner first:

```bash
cd /Users/brianyandell/Documents/GitHub/byandell-sysgen/FounderData
git status
git add README.md
git commit -m "Add deprecation notice pointing to byandell/dataStore and byandell-sysgen/foundr"
git push origin main
```

### 2. Archive `byandell-sysgen/FounderData` on GitHub

- **Option A — GitHub CLI (`gh`)**:
  ```bash
  gh repo archive byandell-sysgen/FounderData --yes
  ```

- **Option B — GitHub Web UI *(when `gh` is not installed or not authenticated)***:
  1. Open `https://github.com/byandell-sysgen/FounderData/settings` in your browser.
  2. Scroll to the bottom **Danger Zone** section.
  3. Click **Archive this repository**.
  4. Type `byandell-sysgen/FounderData` to confirm, then click **I understand the consequences, archive this repository**.

### 3. Remove legacy `FounderData` from your local R library *(optional)*

Removing the local installation guarantees no scripts or `renv` snapshots accidentally resolve to the deprecated package:

```bash
Rscript -e 'if ("FounderData" %in% rownames(installed.packages())) remove.packages("FounderData")'
Rscript -e 'cat("FounderData installed:", "FounderData" %in% rownames(installed.packages()), "\n")'
```
