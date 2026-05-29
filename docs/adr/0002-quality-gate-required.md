# ADR 0002: Require a quality gate for all non-trivial changes

## Status
Accepted

## Context
Fast LLM iteration increases the chance of subtle regressions in scene wiring, autoload interactions, save/load behavior, and gameplay flows. Manual spot-checking was not enough to keep the project stable.

## Decision
Require a repository quality gate for non-trivial changes. The quality gate must validate:
- workflow artifacts
- policy rules
- commit messages
- smoke tests

The local entry point is `scripts/ci/run_quality_gate.ps1`, and GitHub Actions runs the same gate in CI.

## Alternatives Considered
- Rely on manual testing:
  Too inconsistent for LLM-generated patches.
- Use only syntax validation:
  Misses runtime and integration regressions.

## Consequences
- Every meaningful change has a standard verification path.
- CI becomes part of the architecture, not just an optional convenience.
- Smoke tests must stay fast enough to run frequently.

## Related Artifacts
- Docs: `docs/llm_workflow.md`
- Scripts: `scripts/ci/run_quality_gate.ps1`, `scripts/ci/validate_llm_policy.ps1`
- Tests: `tests/smoke/`
