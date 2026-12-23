---
title: "dataStore Refactor"
parent: "Guides"
nav_order: 2
has_children: true
---

# `dataStore` Refactor Guides

Refactoring `byandell-sysgen/FounderData` by extracting its generic local/S3, multi-process LRU disk cache, and FST row-index sidecar engine into a standalone, domain-agnostic R package (`byandell/dataStore`), while relocating Founder-specific store builders and accessors into `byandell-sysgen/foundr` (Option 1).

## In This Section

- [Prompt, Verification & Plan](plan.md) — Original prompt, empirical audit of `FounderData` and `AttieLab-QTL-Viewer`, CRAN/Bioconductor comparison, and Option 1 execution plan.
- [Phase 1: Scaffold & Verify `byandell/dataStore`](phase1.md) — Extracting and decoupling the generic storage/cache/FST package, scaffolding `AGENTS.md`, and running `devtools::check()`.
- [Phase 2: Relocate Layer 2 to `foundr` & Migrate Consumers](phase2.md) — Moving Founder-specific store builders/accessors into `foundr` and migrating `foundrShiny` and `FounderCalciumStudy`.
- [Phase 3: Docs, Templates & Cleanup](phase3.md) — Updating `FounderTools` and `AttieLabData` docs/templates, auditing links, and archiving `FounderData`.
- [Phase 4: Upgrade AttieLab-QTL-Viewer](phase4.md) — Planned refactor of `AttieLab-QTL-Viewer` (`qtlApp`) and its deployment repo to consume `byandell/dataStore` with zero breaking changes.

## Related Sections

- [Design & Migration](../design/README.md) — Original S3/FST design plan and Phases 1–5 implementation guides.
- [Architecture & Data Flow](../../suite/architecture.md) — Suite-wide package boundaries and data flow.
- [S3 & FST Data Layer](../../storage/README.md) — Bucket layout, environment variables, and data preparation.
