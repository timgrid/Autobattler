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

## Status Values
- `Proposed`
- `Accepted`
- `Superseded`
- `Deprecated`

## When To Write One
Write an ADR when "why we chose this" matters as much as "what the code does." This is especially important for `LLM-first` development, where the model should understand intent, not just implementation.
