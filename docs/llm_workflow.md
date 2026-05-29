# LLM-First Workflow

## Goal
Use LLMs as implementation agents without giving them uncontrolled write access to the project. Every change should move through a small, repeatable loop: read, plan, patch, verify, review.

Pattern status and short definitions live in `docs/llm_pattern_matrix.md`.
Pattern-specific working rules live in `docs/llm_playbook.md`.
Long-lived decision history lives in `docs/adr/`.
Repository-specific style idioms live in `docs/idioms.md`.

## Feature Packet Format
Each task should start with a short spec:

```text
Feature:
Scope:
Touched files:
Do not change:
Acceptance criteria:
Verification required:
Regression risks:
```

Keep packets narrow. Good packets are single-screen UI work, one gameplay rule, one save/load change, or one manager/system integration.
When the task is specialized, prefer the matching packet in `docs/templates/` over the generic feature packet.

## Execution Loop
1. Read the affected scene, scripts, autoloads, and data classes before editing.
2. If scenes or UI are touched, capture the relevant node paths and visible states in a scene or UI packet.
3. Check `docs/idioms.md` and match the surrounding layer's local style instead of importing a new one.
4. Write a short plan that names the exact files, contracts, and risks.
5. Apply the smallest patch that satisfies the acceptance criteria.
6. Run the verification steps.
7. Run a review pass focused on regressions and idiom drift, and record it using `docs/templates/review_report.md`.

If the task changes a long-lived architectural rule or introduces a new one, add or update an ADR in `docs/adr/`. PRs for architecture- or workflow-relevant changes must also state `ADR impact:` as `new adr`, `update existing`, or `none`.

## Layer Rules
- `scripts/autoloads/`: global coordination and persistence only.
- `scripts/managers/`: domain state ownership.
- `scripts/systems/`: simulation and calculations.
- `scripts/ui/`: presentation and input handling.
- `scripts/data/`: serializable state and resource-like data objects.

Do not move logic across layers unless the task explicitly includes refactoring.
Prefer data-first changes for tunable gameplay rules and keep stable contracts aligned with `docs/contracts.md`.

## Core Ownership
LLMs may scaffold scenes, boilerplate, tests, and serialization helpers. Human review should stay stricter for core logic in save/load, combat resolution, economy, reputation, and other systems that can invalidate existing runs.

## Required Verification
- Run `.\scripts\ci\validate_llm_workflow.ps1`.
- Run `.\scripts\ci\validate_llm_policy.ps1` to classify the changed paths and enforce packet-policy rules when applicable.
- Run `.\scripts\ci\validate_idioms.ps1` to catch style drift, forbidden layer access, and changed-file idiom violations.
- Validate changed GDScript files.
- Check Godot editor errors and warnings.
- Run the smoke suite in `tests/smoke/`.
- For save-affecting work, verify a save/load roundtrip.

## Commit Protocol
After a task passes verification, create a commit message using the repository template in `.gitmessage.txt`.
- Use `Conventional Commits`: `<type>[optional scope]: <description>`.
- Prefer `feat`, `fix`, `refactor`, `docs`, `test`, `chore`, or `perf`.
- Fill in `Why`, `What`, `Verification`, and `Risks` when a body is useful.
- New commits are checked locally by `.githooks/commit-msg` and in CI by `scripts/git/validate_commit_messages.ps1`.

## Review Checklist
Before merging, ask the LLM to review for:
- broken node paths
- autoload API drift
- `class_name` collisions
- save schema compatibility
- signal connections to missing nodes or methods
- state transition drift
- generated content normalization issues

If core API-facing files change and `docs/contracts.md` is intentionally unchanged, the PR must state `Contract drift: none`.
