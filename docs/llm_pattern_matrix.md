# LLM Pattern Matrix

This file tracks which `LLM-first` development patterns are active in the repository and what each one is supposed to do.

## Status Key
- `Adopted`: documented and expected by the repository workflow.
- `Partial`: used in practice, but not fully enforced.
- `Missing`: not implemented as a repository rule or tool yet.

## Patterns
| Pattern | Status | What It Does | Where It Lives | Next Gap |
| --- | --- | --- | --- | --- |
| Spec -> Task -> Patch | Adopted | Turns a feature request into a bounded implementation packet before code changes start. | `docs/llm_workflow.md`, `docs/templates/feature_packet.md` | Keep all new feature work using the packet format. |
| Scene-first coding | Adopted | Reads scenes and node structure before changing scene-bound scripts. | `docs/llm_playbook.md`, `docs/templates/scene_packet.md` | Prefer MCP scene tools again when server stability improves. |
| One-feature work packets | Adopted | Splits large work into small units that LLMs can change safely. | `docs/llm_workflow.md`, issue templates | Enforce packet size during review. |
| Read-before-write protocol | Adopted | Requires reading affected files before editing, reducing blind patches. | `docs/llm_workflow.md`, `AGENTS.md` | Keep review focused on violations. |
| Diff-only workflow | Adopted | Prefers minimal patches over full-file rewrites. | Contributor guidance, patch-based workflow | No major gap. |
| Contract-driven systems | Adopted | Makes system boundaries explicit through public methods, signals, and expected inputs. | `docs/contracts.md`, smoke tests | Expand contracts as APIs grow. |
| Data-first gameplay | Adopted | Pushes tunable gameplay behavior into serializable data instead of hardcoding it everywhere. | `docs/llm_playbook.md`, `scripts/data/` | Keep new tuning surfaces out of hardcoded UI logic. |
| Autoload boundary pattern | Adopted | Limits autoloads to coordination and persistence instead of letting them absorb all logic. | `docs/architecture_overview.md`, autoload smoke checks | Expand contract checks when autoload APIs change. |
| Tool-assisted verification | Adopted | Requires script validation, error review, and smoke tests after changes. | `scripts/ci/run_quality_gate.ps1`, `tests/smoke/` | Keep CI green and stable. |
| Error-log repair loop | Adopted | Fixes runtime issues by iterating from concrete errors instead of guesswork. | CI workflow, regression loop | No major gap. |
| Generated scaffolding, manual core | Adopted | Lets LLMs scaffold scenes and boilerplate, while humans retain tighter control over critical logic. | `docs/llm_playbook.md`, PR template | Keep core areas called out explicitly in reviews. |
| UI-to-code extraction | Adopted | Builds UI from explicit states, data needs, and event flows instead of vague visual prompts. | `docs/llm_playbook.md`, `docs/templates/ui_packet.md` | Keep UI packets mandatory for interface-heavy work. |
| State-machine authoring | Adopted | Models turn flows, reports, and AI transitions with named states and explicit transitions. | `docs/llm_playbook.md`, `docs/contracts.md`, full-day flow tests | Document new stateful loops when they are added. |
| Prompt templates per subsystem | Adopted | Uses different task templates for UI, systems, save/load, and content work. | `docs/templates/`, `docs/llm_playbook.md` | Keep template selection explicit in PRs. |
| Review mode as default | Adopted | Runs a dedicated regression review after implementation, not just style review. | `docs/llm_workflow.md`, `docs/templates/review_report.md`, PR template | Require review reports on non-trivial changes. |
| Architecture memory files | Adopted | Stores stable project rules in docs so LLMs depend less on chat memory. | `docs/architecture_overview.md`, `docs/llm_workflow.md`, `docs/regression_checklist.md`, `docs/contracts.md` | Keep docs updated when systems move. |
| Gameplay invariant checks | Adopted | Encodes rules that must stay true, such as safe save/load or valid world state. | `tests/smoke/data_invariants_test.gd` | Add more invariants for combat and economy. |
| Content generation pipeline | Adopted | Uses LLMs to generate content offline and then normalizes it into game data. | `content/generated/README.md`, `docs/templates/content_packet.md`, `docs/llm_playbook.md` | Add project-specific content batches when needed. |
| Regression notebook / fix registry | Adopted | Records recurring failure modes so future LLM changes check them by default. | `docs/regression_checklist.md` | Expand with new CI/runtime failures. |
| Human as technical director | Adopted | Keeps architectural ownership with the human while LLMs implement scoped tasks. | Workflow and contributor rules | No major gap. |

## Current Read
All 20 patterns are now adopted at the repository-workflow level. Some of them are enforced by tests or CI, while others are enforced by required docs, packets, and PR structure. The next maturity step is not inventing more patterns, but keeping tooling stable, especially Godot MCP and CI, so the workflow stays cheap to follow.
