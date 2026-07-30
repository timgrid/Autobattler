# Feature Packet — CGM-016 Deterministic Tactical Combat

Task ID: CGM-016

Milestone: Combat integration after map-first UI and road-intersection semantics.

Lane: Core gameplay / integration.

Owner: Coordinator.

Branch: `task/CGM-016-deterministic-combat-simulation`.

Base SHA: `67b744419f2360c8ba2a1f84c118318d17e682eb`.

Depends on: graph-backed dispatch, map-first UI shell, squad membership/status contracts, save schema 1.1.

Feature: Replace the runtime one-roll combat path with deterministic snapshot simulation, tactical preparation for important encounters, compact replay, and save-safe exactly-once consequences.

Scope:

- Immutable 14×8 alley, tavern, and market arenas.
- Seeded tick simulation with stable pathfinding, LOS, attacks, healing, morale, and escape.
- Auto-resolution for theft/brawl and mandatory player preparation for robbery/final investigation operations.
- Squad tactic, manual deployment, intel visibility, replay, post-battle consequences, and recent reports.
- Save schema 1.2 pending/recent combat persistence.

Owned files: combat data/system/manager/UI, crime/investigation/squad integration, lifecycle autoload integration, combat smoke tests, and combat documentation.

Exclusive files: `project.godot`, `EventBus`, `GameManager`, `SaveManager`, `TimeManager`, `game_world.gd/.tscn`, `docs/contracts.md`, ADR 0013, shared smoke runner.

Do not change: city generator/layout schema, canonical layout resource, navigation semantics, map selection contracts, unrelated narrative/personnel content.

Contracts/signals checked: CombatManager lifecycle, CombatSimulation purity/versioning, squad `IN_COMBAT`, `combat_encounter_requested`, `combat_resolved`, `combat_replay_available`, UIFlow pause ownership.

Save impact: schema `1.1 -> 1.2`; optional `combat` block with safe empty defaults; pending combat restores before squad reconciliation.

Acceptance criteria:

- Identical supported snapshot and seed serialize to identical results.
- Important encounters require a valid tactic/deployment and block time until resolved.
- Save/load restores pending combat and cannot apply an outcome twice.
- Replay stays inside arena/collision invariants and never recalculates campaign results.
- Patrol interception resumes patrol; final investigation operation closes through combat.

Verification: Godot import/boot, combat simulation smoke, combat lifecycle smoke, campaign 30-day smoke, full smoke suite, workflow/policy/idiom/coordination validators.

Handoff commit: recorded as the branch head in the PR after the full gate.
