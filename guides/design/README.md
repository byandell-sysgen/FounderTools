---
title: "Design & Migration"
parent: "Guides"
nav_order: 1
has_children: true
---

# Design & Migration Guides

Architecture design plan and phase-by-phase implementation guides for migrating the Founder suite from monolithic `.rds` files to a shared S3/FST lazy data layer.

> [!NOTE]
> **Evolution from `FounderData` to `dataStore` + `foundr`**: During Phases 2–3, the S3/FST storage engine and Founder store accessors were initially built together in an intermediate package (`byandell-sysgen/FounderData`). That prototype was subsequently refactored into two clean layers—generic S3/FST/LRU storage in [`byandell/dataStore`](https://github.com/byandell/dataStore) and Founder-specific store builders/accessors in `byandell-sysgen/foundr`—documented in [dataStore Refactor](../datastore/README.md). The completed Phase 1–3 guides below preserve the original design and execution history, while Phase 4 (and active suite docs) use the current `dataStore` + `foundr` stack.

## In This Section

- [Design Plan](plan.md) — Original problem diagnosis, multi-repository suite architecture, FST/S3 schema design, and implementation blueprint (initially prototyped via `FounderData`, later split into `dataStore` + `foundr`).
- [Phase 1: FounderTools Metarepo](phase1.md) — Scaffolding `byandell-sysgen/FounderTools`, Just-the-Docs layout, and GitHub Pages setup.
- [Phase 2: FounderData Package](phase2.md) — Building the intermediate `byandell-sysgen/FounderData` package (later split into `byandell/dataStore` and `byandell-sysgen/foundr`; see [dataStore Phase 1](../datastore/phase1.md) and [Phase 2](../datastore/phase2.md)).
- [Phase 3: foundrShiny Migration](phase3.md) — Refactoring `byandell-sysgen/foundrShiny` to consume the lazy store with full legacy RDS compatibility (subsequently switched from `FounderData::*` to `foundr::*` in [dataStore Phase 2](../datastore/phase2.md)).
- [Phase 4: FounderCalciumStudy Pilot](phase4.md) — Piloting FST store creation (`foundr` + `dataStore`), shared S3 sync, and zero-data deployment on `AttieLab-Systems-Genetics/FounderCalciumStudy`.
- [Phase 5: FounderDietStudy Scale-Up](phase5.md) — Scaling up to multi-omics datasets, lazy `Module.rds`, time traits, and `FOUNDER_DATA_SUBSET` on `AttieLab-Systems-Genetics/FounderDietStudy` (local Part A complete; S3/Connect deferred to Phase 6).
- [Phase 6: S3 & Posit Connect Rollout](phase6.md) — Shared S3 upload and connectivity verification, ETag/LRU cache testing, cold/warm S3 benchmarks, Posit Connect production publishing, optional Docker & `foundrHarmony` integration, and suite wrap-up.

## Related Sections

- [dataStore Refactor](../datastore/README.md) — Extracting the generic S3/FST/LRU storage layer from `FounderData` into `byandell/dataStore` and relocating Founder accessors into `foundr`.
- [Architecture & Data Flow](../../suite/architecture.md) — Current suite-wide package boundaries (`dataStore`, `foundr`, `foundrShiny`, `foundrHarmony`).
- [Migration Roadmap](../../roadmap/README.md) — Summary checklist across Phases 1–6.
