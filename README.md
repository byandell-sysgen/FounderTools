---
title: "Home"
nav_order: 0
permalink: /
---

# FounderTools

`FounderTools` is the documentation site and lightweight coordination metarepo for the **Founder multi-parent study suite**. It documents how the R packages and study repositories fit together, standardizes the shared S3/FST data layer, provides study-agnostic deployment templates for Posit Connect and Docker, and tracks the 5-phase migration roadmap.

## Suite Repository Map

The suite separates reusable R packages (`byandell/dataStore`, `byandell-sysgen/foundr*`), study-specific harmonization and deployments (`AttieLab-Systems-Genetics/Founder*`), and suite-level coordination (`byandell-sysgen/FounderTools`):

| Repository | Organization | Role | Status |
| --- | --- | --- | --- |
| [FounderTools](https://github.com/byandell-sysgen/FounderTools) | `byandell-sysgen` | Suite docs, S3 conventions, generic deployment templates, roadmap | Active |
| [dataStore](https://github.com/byandell/dataStore) | `byandell` | Generic local/S3 I/O, multi-process LRU disk cache, FST row-index slicing | Active |
| [foundr](https://github.com/byandell-sysgen/foundr) | `byandell-sysgen` | Core statistical analysis, plotting, Founder FST store builder & `foundrStore()` accessors | Active |
| [foundrShiny](https://github.com/byandell-sysgen/foundrShiny) | `byandell-sysgen` | Modular `bslib` Shiny UI and reactive servers | Active |
| [foundrHarmony](https://github.com/byandell-sysgen/foundrHarmony) | `byandell-sysgen` | Data harmonization pipelines for multi-omics founder traits | Active |
| [FounderCalciumStudy](https://github.com/AttieLab-Systems-Genetics/FounderCalciumStudy) | `AttieLab-Systems-Genetics` | Pilot study harmonization and Shiny app deployment | Active (Phase 4 pilot) |
| [FounderDietStudy](https://github.com/AttieLab-Systems-Genetics/FounderDietStudy) | `AttieLab-Systems-Genetics` | Multi-omics diet study harmonization and Shiny deployments | Active (Phase 5 scale-up) |

*Live deployed Shiny app URLs will be added here as Phases 4–5 deployments go live.*

## Documentation Sections

- [Founder Suite](suite/README.md) — Suite dependency architecture, responsibility matrix, and package/study guide.
- [S3 & FST Data Layer](storage/README.md) — Shared S3 bucket layout, `FOUNDER_*` environment variables, IAM policy template, and FST data preparation workflow.
- [Deployment Templates](deploy/README.md) — Study-agnostic templates for [Posit Connect](deploy/posit_connect/README.md) and [Docker](deploy/docker/README.md).
- [Migration Roadmap](roadmap/README.md) — Phased implementation plan and verification checklist from `FounderTools` scaffolding through study scale-up.
- [Guides](guides/README.md) — Architecture design plan and phase-by-phase implementation guides.

## Related References

- [Design a GitHub Repo](https://byandell.github.io/DocumentTools/github/design/) — Repository archetypes and lightweight metarepo pattern followed by `FounderTools`.
- [AttieLab QTL Viewer Deployment (`DEVELOPER.md`)](https://github.com/AttieLab-Systems-Genetics/AttieLab-QTL-Viewer-deployment/blob/main/DEVELOPER.md) — Reference S3/FST data abstraction and deployment architecture.
