---
title: "Phase 1: FounderTools Metarepo"
grand_parent: "Guides"
parent: "Design & Migration"
nav_order: 2
---

# Phase 1: Scaffold `byandell-sysgen/FounderTools` Metarepo

> [!NOTE]
> **Historical Record**: References below to `FounderData` reflect the initial Phase 1–2 layout. `byandell-sysgen/FounderData` served as an intermediate step and was later refactored into [`byandell/dataStore`](https://github.com/byandell/dataStore) + `byandell-sysgen/foundr` (see [dataStore Refactor](../datastore/README.md) and current [Architecture & Data Flow](../../suite/architecture.md)).

`byandell-sysgen/FounderTools` serves two roles:

1. **Explaining repo for the Founder suite**: A public Just-the-Docs GitHub Pages site (`https://byandell-sysgen.github.io/FounderTools/`) introducing the multi-parent founder study ecosystem, explaining how the packages and study repos fit together, and linking to each repo and deployed app.
2. **Suite manager (lightweight metarepo)**: Coordinates cross-repo architecture, `AGENTS.md` rules, shared S3/FST storage conventions, generic Posit Connect & Docker deployment templates, and the 5-phase migration roadmap (per [Design a GitHub Repo](https://byandell.github.io/DocumentTools/github/design/)).

---

## 1. Create the Repository Locally & on GitHub

From `~/Documents/GitHub/byandell-sysgen/` (sibling to `foundrShiny`, `FounderCalciumStudy`, `FounderDietStudy`, etc.), create and clone the empty repo using **either** the GitHub CLI or the GitHub web UI:

### Option A: GitHub CLI (`gh`)

If `gh` is not yet installed on macOS, install and authenticate once:

```bash
brew install gh
gh auth login
```

Then create and clone the repo:

```bash
cd ~/Documents/GitHub/byandell-sysgen
gh repo create byandell-sysgen/FounderTools --public --clone
```

### Option B: GitHub Web UI + `git clone`

1. Open <https://github.com/organizations/byandell-sysgen/repositories/new> (or click **+** → **New repository** and select **Owner: `byandell-sysgen`**).
2. Name it **`FounderTools`**, set it to **Public**, and leave it empty (no README or `.gitignore` needed).
3. Clone it locally:

   ```bash
   cd ~/Documents/GitHub/byandell-sysgen
   git clone https://github.com/byandell-sysgen/FounderTools.git
   ```

   *(Or `git clone git@github.com:byandell-sysgen/FounderTools.git` if using SSH.)*

---

## 2. Make `FounderTools` Your Primary Workspace

Open `~/Documents/GitHub/byandell-sysgen/FounderTools` as the primary active workspace for all future Founder suite development. Rather than working out of `foundrShiny` and adding `FounderTools` on the side, reverse the workflow: coordinate from `FounderTools` and add sibling repositories (`foundr`, `FounderData`, `foundrShiny`, `foundrHarmony`, `FounderCalciumStudy`, `FounderDietStudy`, etc.) to a multi-folder workspace (**File → Add Folder to Workspace...**, or open [FounderTools.code-workspace](../../FounderTools.code-workspace), added in Phase 2) as needed for each migration phase.

### Craft `AGENTS.md` First

After moving the planning chats (`phase1.md`, `streamline.md`) from `../foundrShiny` into `chats/`, scaffold `AGENTS.md` before building the rest of the site:

**Prompt:**

> Streamline Founder Suite: I have created repo FounderTools and am in it. I have moved the chats from `../foundrShiny` to this repo. Read `chats/phase1.md` and use skills to craft AGENTS.md for this repo.

**Result:**

- Created [AGENTS.md](../../AGENTS.md) (28 lines) using the `agents-craft` skill (CRAFT framework: `Context`, `Role`, `Action & Verification`, `Format & Conventions`, `Tone & Collaboration`).
- Added `nav_exclude: true` YAML frontmatter for Just-the-Docs and avoided duplicating universal rules from `~/.agents/AGENTS.md`.
- Documented suite boundaries (`FounderData`, `foundrShiny`, `foundrHarmony`, study repos), study-agnostic `deploy/` template rules (`FOUNDER_*` / `AWS_*` env vars, `<StudyPrefix>/` placeholders), and Jekyll exclusions (`AGENTS.md`, `guides/`, and template files).
- Verified 28 lines and a single `# H1` heading (`# AGENTS.md — FounderTools`).

---

## 3. Target Folder Layout & Just-the-Docs Navigation

Follow the same Just-the-Docs Jekyll setup used in `DocumentTools` (`remote_theme: just-the-docs/just-the-docs`, `jekyll-relative-links`, `mermaid: version: "10.9.1"`), with clean `title` / `parent` / `nav_order` frontmatter:

```text
FounderTools/
├── _config.yml                  # Just-the-Docs config (url, baseurl, mermaid, nav_external_links)
├── README.md                    # Home (nav_order: 0, permalink: /): suite overview & repo map
├── AGENTS.md                    # Suite-wide metarepo rules (excluded from Jekyll pages)
├── guides/                      # Planning & phase guides (design.md, phase1.md..; excluded from Jekyll)
│   ├── design.md
│   └── phase1.md
├── suite/
│   ├── README.md                # Section landing (nav_order: 1): Founder Suite Packages & Studies
│   ├── architecture.md          # Dependency graph, responsibility matrix, FST/S3 data flow
│   └── packages.md              # Explaining guide: foundr, FounderData, foundrShiny, foundrHarmony, studies
├── storage/
│   ├── README.md                # Section landing (nav_order: 2): S3 & FST Data Layer
│   ├── s3_layout.md             # Shared bucket layout, FOUNDER_* env vars, IAM policy template
│   └── data_prep.md             # Harmonization -> foundr_build_fst_store() -> aws s3 sync / rclone
├── deploy/
│   ├── README.md                # Section landing (nav_order: 3): Deployment Templates
│   ├── posit_connect/
│   │   ├── README.md            # Posit Connect guide (renv, writeManifest, Vars table)
│   │   └── app_template.R       # Study-agnostic app.R wiring FounderData + foundrShiny
│   └── docker/
│       ├── README.md            # Docker deployment guide
│       ├── Dockerfile           # Generic Shiny Server (rocker/shiny-verse:4.4) + FounderData/foundrShiny
│       ├── entrypoint.sh        # Propagates FOUNDER_* / AWS_* to .Renviron & sets /cache perms
│       ├── launch_Rshiny.sh
│       └── .env.example         # Template env file with <StudyPrefix>/ placeholder
└── roadmap/
    └── README.md                # Section landing (nav_order: 4): 5-Phase Migration Roadmap
```

**Why `guides/` lives at repo root (`FounderTools/guides/`)**:

- Keeps internal planning notes and per-phase guides (`design.md`, `phase1.md`, future `phase2.md`–`phase5.md`) cleanly separated from public Just-the-Docs sections (`suite/`, `storage/`, `deploy/`, `roadmap/`).
- Sits alongside `AGENTS.md` as a top-level metarepo artifact and is excluded from GitHub Pages builds with a single `- "guides/"` entry in `_config.yml`.

### `_config.yml` Baseline (Matching `DocumentTools`)

```yaml
title: "FounderTools"
description: "Architecture, documentation, and deployment templates for the Founder multi-parent study suite"
url: "https://byandell-sysgen.github.io"
baseurl: "/FounderTools"
permalink: pretty

plugins:
  - jekyll-relative-links
  - jekyll-remote-theme
  - jekyll-redirect-from

relative_links:
  enabled: true
  collections: true

nav_external_links:
  - title: FounderTools on GitHub
    url: https://github.com/byandell-sysgen/FounderTools
    hide_icon: false
    opens_in_new_tab: true

remote_theme: just-the-docs/just-the-docs

mermaid:
  version: "10.9.1"

exclude:
  - "AGENTS.md"
  - "guides/"
  - "**/Dockerfile"
  - "**/*.sh"
  - "**/*.R"
  - "**/.env.example"

defaults:
  - scope:
      path: ""
      type: pages
    values:
      layout: default
```

---

## 4. Verify, Push & Enable GitHub Pages

1. **Audit**: Run the `check-links` skill across all Markdown pages, verify single `# H1` headings and valid 3-level Jekyll frontmatter (`refactor-docs` conventions), and confirm all deployment templates are strictly study-agnostic.
2. **Commit & Push** *(manual)*: Stage, commit, and push `FounderTools` to `byandell-sysgen/FounderTools`.
3. **Enable GitHub Pages**: In `byandell-sysgen/FounderTools` → **Settings → Pages**, deploy from branch `main` (root `/`) so Just-the-Docs builds live at `https://byandell-sysgen.github.io/FounderTools/`.
4. **Optional Cross-Link**: Update [Design a GitHub Repo](https://byandell.github.io/DocumentTools/github/design/) (`DocumentTools/github/design.md`) to promote `FounderTools` from *(planned)* to *(active)* with its live URL.

---

## 5. Phase 1 Execution Log & Decisions

### Decisions Confirmed During Scaffolding

- **Workspace direction**: `FounderTools` is the primary workspace for all future Founder suite development; sibling repos are added to a multi-folder workspace alongside `FounderTools` as needed.
- **`guides/` placement**: Kept at repo root (`FounderTools/guides/`) and excluded from Jekyll builds via `_config.yml`.
- **GitHub organization split**:
  - `byandell-sysgen`: `FounderTools` and the core R packages (`foundr`, `FounderData`, `foundrShiny`, `foundrHarmony`).
  - `AttieLab-Systems-Genetics`: `Founder*` study repositories (`FounderCalciumStudy`, `FounderDietStudy`).
- **Deployed app URLs**: Deferred as placeholders in `README.md` and `suite/packages.md` until Phases 4–5 deployments go live.
- **Docker base image**: Pinned to `rocker/shiny-verse:4.4` in `deploy/docker/Dockerfile`.

### Scaffolding & Audit Results

- Created `_config.yml`, `README.md`, `AGENTS.md`, `suite/` (`README.md`, `architecture.md`, `packages.md`), `storage/` (`README.md`, `s3_layout.md`, `data_prep.md`), `deploy/posit_connect/` (`README.md`, `app_template.R`), `deploy/docker/` (`README.md`, `Dockerfile`, `entrypoint.sh`, `launch_Rshiny.sh`, `.env.example`), and `roadmap/README.md`.
- Verified all 12 site Markdown files pass YAML frontmatter, `has_children` / `parent` matching, `nav_order` uniqueness, single `# H1` heading, and relative link checks.
- Verified `deploy/` templates are strictly study-agnostic (no study names or credentials) and shell scripts pass `bash -n`.
- Promoted `FounderTools` from *(planned)* to *(active)* in `DocumentTools/github/design.md` with its live site and GitHub links.
- Ready for manual `git commit` / `git push` (in both `FounderTools` and `DocumentTools`) and enabling GitHub Pages (`main` branch, root `/`).
