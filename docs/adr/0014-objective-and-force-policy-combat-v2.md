# ADR 0014: Objective and Force-Policy Combat v2

## Status
Accepted

## Context
Combat v1 established a deterministic prepare → autobattle → replay → consequences loop, but most encounters still reduced to elimination and escape. Tactical approach was the only player order, equipment roles were partly inferred from numeric item stats, and campaign outcomes could not distinguish arrests, suspect deaths, civilian harm, evidence, or a dangerous target.

The management loop needs more consequential operations without becoming a manually controlled tactics game. Existing schema-1.2 saves may contain an unresolved v1 snapshot or a stored v1 replay, so new rules cannot silently reinterpret them.

## Decision
Combat v2 keeps preparation followed by uninterrupted deterministic autobattle. The player independently chooses:

1. tactical approach: assault, cordon, ambush, or cautious;
2. use-of-force policy: arrest-first, proportional, or lethal.

All force policies are always selectable. The game does not model a legality permission flag; campaign consequences derive from what actually happened: arrests, escapes, suspect deaths, civilian injury/death, evidence outcome, and dangerous-target outcome.

Every v2 encounter references handcrafted scenario content with one of four objectives:

- contain and arrest suspects;
- protect and rescue civilians;
- secure evidence or a point;
- neutralize a dangerous target.

Six immutable 14×8 templates provide blockers, half cover, difficult terrain, deployment zones, exits, and objective cells. They are authored independently from the generated city map. Main weapons carry stable combat profile IDs; traits, skills, specializations, morale, fatigue, and equipment effects are copied into the immutable actor snapshot.

`CombatSimulation` dispatches by `snapshot.simulation_version`. The previous implementation is frozen as simulation v1. New encounters use v2 and its expanded action log. Both versions remain pure: snapshot and seed are their only authoritative inputs.

The planning overlay samples 24 derived seeds against copied snapshots and exposes qualitative risk bands only. Exact percentages are intentionally hidden. Forecast state is cacheable presentation support and never campaign state.

Save schema 1.3 adds optional scenario, objective, force-policy, terrain, actor-profile, and result fields. Missing fields use compatibility defaults. Valid pending and recent v1 encounters remain loadable and replayable; applied encounters never recalculate or reapply effects.

## Consequences
- Important fights gain distinct operational goals and readable moral/tactical trade-offs without mid-combat orders.
- Full success grants full reward; partial success closes the source with half reward; failed crimes become `ESCAPED` and failed investigations become `FAILED`.
- Arrest-first raises morale pressure and restraint priority while reducing physical damage. Lethal force ends threats faster but records deaths and their consequences. Proportional force is nonlethal against ordinary suspects and lethal against dangerous targets.
- Balance work can run deterministic seed batches through `CombatBalanceLab` without initializing campaign managers.
- Any future incompatible simulation or action-log change must add another version implementation rather than changing v1 or v2 replay meaning in place.

## Alternatives Considered
- Add mid-combat commands: rejected because it would interrupt the campaign loop and multiply AI/input/save scope.
- Gate lethal force behind a legality flag: rejected for this version; actual outcomes are the clearer management consequence.
- Generate tactical arenas from the city road map: rejected for this cycle because handcrafted templates are more predictable for balance, readability, and deterministic tests.
- Replace the combat layer with the Mars2050 system: rejected; only its useful patterns—role vocabulary, centralized action semantics, typed statuses, detailed replay events, and batch balance tooling—are adapted.

## Related Artifacts
- ADR: `docs/adr/0013-deterministic-tactical-combat.md`
- Contracts: `docs/contracts.md`
- Systems: `scripts/systems/combat_simulation.gd`, `scripts/systems/combat_simulation_v1.gd`, `scripts/systems/combat_balance_lab.gd`
- Data: `scripts/data/combat_scenario_data.gd`, `scripts/data/combat_arena_data.gd`
- Tests: `tests/smoke/combat_simulation_test.gd`, `tests/smoke/combat_compatibility_test.gd`, `tests/smoke/combat_balance_test.gd`
