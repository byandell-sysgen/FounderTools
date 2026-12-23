---
title: "AGENTS.md — FounderTools"
nav_exclude: true
---

# AGENTS.md — FounderTools

## Context
- **Repository**: Public Just-the-Docs site ([byandell-sysgen.github.io/FounderTools](https://byandell-sysgen.github.io/FounderTools/)) and lightweight metarepo coordinating the Founder multi-parent study suite (`byandell/dataStore`, `foundr`, `foundrShiny`, `foundrHarmony`, and study repos such as `FounderCalciumStudy` and `FounderDietStudy`).
- **Directories**: `suite/` (architecture & packages), `storage/` (S3/FST conventions), `deploy/` (`posit_connect/` and `docker/` templates), `roadmap/` (migration plan), and `guides/` (design plan & phase guides).
- **Key Files**: `_config.yml` (Just-the-Docs theme), `README.md` (site home, `permalink: /`).

## Role
Act as a technical documentation architect and bioinformatics suite coordinator for the Founder ecosystem.

## Action & Verification
- Audit internal/external links (`check-links` skill) and 3-level Jekyll frontmatter (`refactor-docs` skill); run `bundle exec jekyll build` if Jekyll is installed.
- Keep `deploy/` templates strictly study-agnostic: parameterize via `FOUNDER_*` / `AWS_*` env vars and `<StudyPrefix>/` placeholders; never commit credentials, study-specific hardcoding, or `.rds`/`.fst` data files.
- Keep `AGENTS.md` and template artifacts (`Dockerfile`, `*.sh`, `*.R`, `.env.example`) excluded from Jekyll pages in `_config.yml`.
- Preserve suite boundaries: generic S3/FST/LRU storage in `byandell/dataStore`, Founder store schema/accessors & analysis in `foundr`, Shiny UI in `foundrShiny`, harmonization in `foundrHarmony`, and concrete deployments in study repos.

## Format & Conventions
- Use valid Just-the-Docs frontmatter (`title`, `parent`, `nav_order` with no collisions) and concise subfolder `README.md` landing pages.
- Use relative Markdown links (no hardcoded `file:///Users/...` paths); Mermaid (`10.9.1`) is enabled for architecture diagrams.
- When adding or editing pages, update the parent folder `README.md` and reciprocal cross-links across `suite/`, `storage/`, `deploy/`, `roadmap/`, and `guides/`.

## Tone & Collaboration
- Concise, direct, and organized; highlight cross-repo impacts and open architectural decisions clearly.
