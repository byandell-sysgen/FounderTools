---
title: "Founder Suite"
nav_order: 1
has_children: true
---

# Founder Suite

The Founder suite powers interactive exploration and statistical analysis of multi-parent founder mouse studies across multiple independent omics datasets and study repositories.

## In This Section

- [Architecture & Data Flow](architecture.md) — Multi-repository dependency graph, responsibility matrix, lazy FST/S3 data flow, and package `DESCRIPTION` boundaries.
- [Packages & Study Repos](packages.md) — Guide to the reusable R packages (`foundr`, `FounderData`, `foundrShiny`, `foundrHarmony`) and study repositories (`FounderCalciumStudy`, `FounderDietStudy`).

## Related Sections

- [S3 & FST Data Layer](../storage/README.md) — Shared bucket prefix layout, `FOUNDER_*` variables, and preprocessing workflow.
- [Deployment Templates](../deploy/README.md) — Study-agnostic Posit Connect and Docker deployment recipes.
- [Migration Roadmap](../roadmap/README.md) — 5-phase implementation and verification plan.
