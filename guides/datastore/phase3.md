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
- Note under Phase 2 that `byandell-sysgen/FounderData` was subsequently refactored into `byandell/dataStore` (generic storage/cache/FST layer) + `byandell-sysgen/foundr` (Founder store schema & accessors), linking to [dataStore Refactor Guides](../guides/datastore/README.md).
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

## 5. Retire `byandell-sysgen/FounderData` *(Manual Final Step)*

Once `foundr`, `foundrShiny`, `FounderCalciumStudy`, `FounderTools`, and `AttieLabData` are committed and pushed:

1. Add a brief deprecation notice at the top of `byandell-sysgen/FounderData/README.md` pointing to:
   - `https://github.com/byandell/dataStore` (generic local/S3, LRU cache, FST row-index layer)
   - `https://github.com/byandell-sysgen/foundr` (Founder-specific `foundrStore()`, `foundr_build_fst_store()`, and `get_trait_*()` accessors)
2. Archive `byandell-sysgen/FounderData` on GitHub (**Settings → Danger Zone → Archive this repository**, or `gh repo archive byandell-sysgen/FounderData --yes`).
3. Optionally remove the local `FounderData` package from your R library (`remove.packages("FounderData")`) to guarantee no scripts accidentally depend on it.
