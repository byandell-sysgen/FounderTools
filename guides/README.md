---
title: "Guides"
nav_order: 5
has_children: true
---

# Guides

Detailed architecture design notes and phase-by-phase implementation guides for migrating the Founder suite to the shared S3/FST lazy data layer.

## In This Section

- [Design & Migration](design/README.md) — Original S3/FST architecture design plan and Phases 1–6 migration guides (`FounderTools`, `FounderData` → `dataStore` + `foundr`, `foundrShiny`, `FounderCalciumStudy`, `FounderDietStudy`, and S3/Posit Connect rollout).
- [dataStore Refactor](datastore/README.md) — Verification, Option 1 architectural plan, and phase guides for extracting the generic S3/local/LRU/FST engine into `byandell/dataStore` and relocating Founder-specific store accessors into `foundr`.

## Related Sections

- [AWS S3 Bucket Guide (DocumentTools)](https://byandell.github.io/DocumentTools/github/connect/s3bucket/) — Generic guide to shared S3 bucket setup, IAM scoping, setting S3 Vars (Posit Connect, Docker, local), CLI syncing, caching, and troubleshooting.
- [Founder Suite](../suite/README.md) — High-level architecture and package overview.
- [S3 & FST Data Layer](../storage/README.md) — Bucket layout, environment variables, and data preparation.
- [Migration Roadmap](../roadmap/README.md) — Summary checklist across Phases 1–6.
