# Feature Packet

Use this template when handing work to an LLM or preparing a tightly scoped implementation task.

```text
Feature:
Short name and expected player-facing outcome.

Scope:
What the change includes, and what it explicitly does not include.

Touched files:
List the scripts, scenes, data files, and docs expected to change.

Do not change:
Files, systems, or behaviors that must remain untouched.

Acceptance criteria:
- Concrete observable result 1
- Concrete observable result 2
- Concrete observable result 3

Verification required:
- validate changed scripts
- run .\tests\smoke\run_smoke_tests.ps1
- inspect Godot editor errors/warnings

Regression risks:
- node paths
- autoload API drift
- save/load schema
- signal wiring
```
