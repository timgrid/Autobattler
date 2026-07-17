## Summary

Describe the player-facing outcome and the main technical change.

## Task Routing

```text
Packet type:
```

## Agent Coordination Packet

```text
Task ID:
Milestone:
Lane:
Owner:
Branch:
Base SHA:
Depends on:
Owned files:
Exclusive files:
Do not change:
Contracts/signals checked:
Save impact:
Acceptance criteria:
Verification:
Handoff commit:
```

## Feature Packet

```text
Feature:
Scope:
Touched files:
Do not change:
Acceptance criteria:
Verification required:
Regression risks:
```

Use a specialized packet from `docs/templates/` when this PR is mainly scene, UI, system, save/load, or generated-content work.

## Review Report

```text
Task:
Files reviewed:
Scene paths reviewed:
Contracts checked:
State transitions checked:
Save compatibility checked:
Invariant checks:
Findings:
Residual risks:
Follow-up work:
```

## Verification

- [ ] Changed scripts validated
- [ ] `.\scripts\ci\validate_llm_workflow.ps1` passed
- [ ] `.\scripts\ci\run_quality_gate.ps1` passed
- [ ] Godot editor errors/warnings reviewed
- [ ] Save/load impact checked if serialization changed

## Notes

- Scenes touched:
- Autoloads/managers touched:
- Idiom drift:
- ADR impact:
- Contract drift:
- Generated scaffolding vs manual core note:
- Generated content note:
- Follow-up work:
