# Architecture Decision Records

This directory stores Architecture Decision Records (`ADR`) for decisions that should outlive a single chat, branch, or sprint.

Use ADRs when a decision changes:
- architectural boundaries
- quality gates
- save/load guarantees
- public contracts for core systems
- the repository's `LLM-first` workflow

## Naming
- `0000-template.md` is the starting template.
- New records should use zero-padded numbering:
  - `0001-llm-first-workflow.md`
  - `0002-quality-gate-required.md`
  - `0005-road-centric-city-navigation.md`
  - `0006-street-hierarchy-and-patrol-access.md`
  - `0007-canonical-seeded-city-layouts.md`
  - `0008-road-graph-patrol-and-pursuit-flow.md`
  - `0011-at-grade-road-intersection-semantics.md`
  - `0013-deterministic-tactical-combat.md`

## Status Values
- `Proposed`
- `Accepted`
- `Superseded`
- `Deprecated`

## When To Write One
Write an ADR when "why we chose this" matters as much as "what the code does." This is especially important for `LLM-first` development, where the model should understand intent, not just implementation.

## PR Policy
For architecture- or workflow-relevant changes, the PR must state `ADR impact:` with one of:
- `new adr`
- `update existing`
- `none`

Use `new adr` when the change introduces a new long-lived architectural rule or tradeoff.
Use `update existing` when the change alters the reasoning or consequences of an accepted decision already recorded in `docs/adr/`.
Use `none` only when the change does not alter architectural intent, even if it touches core code.
