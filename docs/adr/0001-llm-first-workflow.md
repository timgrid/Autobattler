# ADR 0001: Adopt an LLM-first workflow

## Status
Accepted

## Context
The project is being developed with LLMs acting as implementation agents. Chat-only instructions were too fragile: decisions disappeared across sessions, patches risked crossing architectural boundaries, and verification was inconsistent.

## Decision
Adopt a repository-backed `LLM-first` workflow with:
- task packets in `docs/templates/`
- workflow rules in `docs/llm_workflow.md`
- operating rules in `docs/llm_playbook.md`
- architecture memory files such as `docs/architecture_overview.md` and `docs/contracts.md`

LLMs are expected to read the relevant repo context before writing code and to work through a read -> patch -> verify -> review loop.

## Alternatives Considered
- Keep instructions only in chat:
  Too easy to lose context across sessions and contributors.
- Let code be the only source of truth:
  Not enough for architectural intent, policy, and review expectations.

## Consequences
- The repository becomes the durable memory for LLM-driven work.
- New contributors and new chats can recover the workflow quickly.
- Docs must be kept current when core process rules change.

## Related Artifacts
- Docs: `docs/llm_workflow.md`, `docs/llm_playbook.md`, `docs/templates/`
- Scripts: `scripts/ci/validate_llm_workflow.ps1`
- Tests: `tests/smoke/`
