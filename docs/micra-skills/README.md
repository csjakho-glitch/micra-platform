# MICRA Master Skill Library

Version: 1.0.0  
Status: Working baseline — not frozen  
Architecture: Hybrid Master Agent + modular specialist skills  
Knowledge: Notion + GitHub

## Structure

- `registry/` — master skill registry and governance.
- `skills/SK-01-aquaculture-engineering/` — first detailed specialist skill.
- `skills/SK-02` through `SK-10` — reserved for staged development.
- `schemas/` — future skill metadata and validation schemas.
- `tests/` — representative and missing-input test cases.

## Storage responsibilities

Notion is the governed knowledge and decision layer. GitHub is the version-controlled source for reusable skill instructions, schemas, tests and change history.

## Safety boundary

This documentation branch does not authorise application-code changes, database or Supabase operations, deployments, procurement, external submissions or changes to frozen MICRA baselines.

## First skill

See [MICRA-SK-01 — Aquaculture Engineering](skills/SK-01-aquaculture-engineering/SKILL.md).

## Registry

See [Master Registry](registry/MASTER-SKILL-REGISTRY.md).
