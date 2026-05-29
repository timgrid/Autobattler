# LLM Playbook

This playbook turns the repository's `LLM-first` patterns into default working rules.

## Scene-First Coding
If a task touches a `.tscn` scene or a scene-bound script, start with a scene packet. Record the scene path, the nodes that matter, the node paths that must remain stable, and the expected visual states before editing code.

Use `docs/templates/scene_packet.md` for:
- scene hierarchy changes
- signal rewiring
- UI state changes tied to existing nodes
- camera, map, popup, and report scene work

## Contract-Driven Systems
Before changing managers, autoloads, or systems, note the public contract:
- callable methods
- emitted signals
- required input data
- state mutated as a side effect

Store contract changes in the task packet and review them against `docs/contracts.md`.

## Data-First Gameplay
Gameplay rules should prefer data objects over hardcoded logic when tuning is likely. Add or extend serializable data in `scripts/data/` for:
- rewards
- requirements
- traits
- generated event parameters
- save-compatible gameplay state

If a gameplay change introduces a new tuning surface, the packet must name the data object or explain why code-only logic is justified.

## Generated Scaffolding, Manual Core
LLMs may scaffold:
- new UI scenes and view scripts
- boilerplate signals
- test shells
- serialization helpers

Core logic stays under tighter human review in:
- `scripts/autoloads/`
- save/load flows
- combat resolution
- economy and reputation systems
- any schema that affects existing saves

When a patch touches core logic, the PR must state what remained human-directed.

## UI-to-Code Extraction
UI work should start from explicit states, data, and events instead of visuals alone. Use `docs/templates/ui_packet.md` and define:
- user goal
- visible states
- data sources
- user actions
- empty, loading, and error states

## State-Machine Authoring
When a feature changes a loop or progression flow, define:
- named states
- valid transitions
- entry effects
- exit effects
- rollback or cancellation behavior

This applies to day flow, popups, route editing, deployment, investigations, and reports. Record the state graph in the packet or in `docs/contracts.md` if it becomes stable architecture.

## Prompt Templates Per Subsystem
Use a packet template that matches the work:
- `feature_packet.md` for general work
- `scene_packet.md` for scene or node structure changes
- `ui_packet.md` for interface behavior
- `system_packet.md` for manager/system logic
- `save_packet.md` for persistence and compatibility
- `content_packet.md` for generated narrative or event content

## Review Mode As Default
Every non-trivial task ends with a review report using `docs/templates/review_report.md`. The review pass should focus on regressions, not style:
- node path breakage
- signal drift
- contract drift
- save compatibility
- state transition errors
- data invariant breakage

## Content Generation Pipeline
Generated content is an offline artifact, not runtime authority. Draft content goes under `content/generated/`, is normalized into game-facing data structures, then reviewed before becoming canonical gameplay content.

Use `docs/templates/content_packet.md` to capture:
- generation goal
- source constraints
- normalization rules
- acceptance criteria
- review notes
