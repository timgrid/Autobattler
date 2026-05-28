# LLM-First Workflow

## Goal
Use LLMs as implementation agents without giving them uncontrolled write access to the project. Every change should move through a small, repeatable loop: read, plan, patch, verify, review.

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

## Execution Loop
1. Read the affected scene, scripts, autoloads, and data classes before editing.
2. Write a short plan that names the exact files and risks.
3. Apply the smallest patch that satisfies the acceptance criteria.
4. Run the verification steps.
5. Run a review pass focused on regressions, not style.

## Layer Rules
- `scripts/autoloads/`: global coordination and persistence only.
- `scripts/managers/`: domain state ownership.
- `scripts/systems/`: simulation and calculations.
- `scripts/ui/`: presentation and input handling.
- `scripts/data/`: serializable state and resource-like data objects.

Do not move logic across layers unless the task explicitly includes refactoring.

## Required Verification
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
