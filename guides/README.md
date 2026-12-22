---
title: "Guides"
nav_order: 5
has_children: true
---

# Guides

Detailed architecture design notes and phase-by-phase implementation guides for migrating the Founder suite to the shared S3/FST lazy data layer.

## In This Section

- [Design Plan](design.md) — Problem diagnosis, multi-repository suite architecture, FST/S3 schema design, and cross-package implementation blueprint.
- [Phase 1: FounderTools Metarepo](phase1.md) — Scaffolding `byandell-sysgen/FounderTools`, Just-the-Docs layout, and GitHub Pages setup.
- [Phase 2: FounderData Package](phase2.md) — Building `byandell-sysgen/FounderData` with S3/local I/O, LRU cache, FST row slicing, and store builder.
- [Phase 3: foundrShiny Migration](phase3.md) — Refactoring `byandell-sysgen/foundrShiny` to consume `FounderData` with full legacy RDS compatibility.
- [Phase 4: FounderCalciumStudy Pilot](phase4.md) — Piloting FST store creation, shared S3 sync, and zero-data deployment on `AttieLab-Systems-Genetics/FounderCalciumStudy`.

## Related Sections

- [AWS S3 Bucket Guide (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/) — Generic guide to shared S3 bucket setup, IAM scoping, setting S3 Vars (Posit Connect, Docker, local), CLI syncing, caching, and troubleshooting.
- [Founder Suite](../suite/README.md) — High-level architecture and package overview.
- [S3 & FST Data Layer](../storage/README.md) — Bucket layout, environment variables, and data preparation.
- [Migration Roadmap](../roadmap/README.md) — Summary checklist across Phases 1–5.
