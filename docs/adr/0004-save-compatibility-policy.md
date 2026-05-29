# ADR 0004: Preserve backward-compatible save/load behavior

## Status
Accepted

## Context
The project uses serialized manager and data state for saves. LLM-generated changes to data classes or save flow can easily break existing saves if default handling, missing-key tolerance, or normalization is forgotten.

## Decision
Treat save compatibility as a policy, not a best effort.

Save-affecting work must:
- use the save packet template
- preserve missing-key defaults where practical
- verify a save/load roundtrip
- surface compatibility review in the PR body

## Alternatives Considered
- Allow schema drift and rely on migrations later:
  Too risky for a fast-moving project with small iterative patches.
- Freeze save schema early:
  Too restrictive for active development.

## Consequences
- Save/load changes receive extra scrutiny.
- Data classes must remain defensive during deserialization.
- Smoke coverage for save/load stays mandatory.

## Related Artifacts
- Docs: `docs/templates/save_packet.md`, `docs/llm_workflow.md`
- Scripts: `scripts/ci/validate_llm_policy.ps1`
- Tests: `tests/smoke/smoke_test.gd`
