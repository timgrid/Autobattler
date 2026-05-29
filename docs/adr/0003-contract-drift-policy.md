# ADR 0003: Record and police contract drift in core APIs

## Status
Accepted

## Context
Core APIs in autoloads, managers, and systems shape how the rest of the project behaves. In an `LLM-first` workflow, these changes are easy to make accidentally and easy to under-document, which leads to stale architectural context and broken assumptions in later patches.

## Decision
Treat contract drift as a first-class review concern.

When core API-facing files change, contributors must either:
- update `docs/contracts.md`, or
- state `Contract drift: none` in the PR body

This rule is enforced by the LLM policy validator in CI.

## Alternatives Considered
- No explicit contract policy:
  Too easy for docs to lag behind core code.
- Require `docs/contracts.md` on every core change:
  Correct but too noisy when implementation changes do not alter the contract.

## Consequences
- Core API changes become visible and reviewable.
- The architecture docs stay aligned with implementation intent.
- PR authors must make an explicit statement about contract drift instead of silently skipping it.

## Related Artifacts
- Docs: `docs/contracts.md`, `.github/pull_request_template.md`
- Scripts: `scripts/ci/validate_llm_policy.ps1`
- Tests: `tests/smoke/autoload_contract_test.gd`
