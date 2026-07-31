# ADR 0013: Deterministic Tactical Combat

## Status
Accepted

## Context
The original runtime combat path reduced an encounter to a single power comparison. It could not explain individual actions, preserve a pending player decision, replay a result, or prove that loading a save would not apply rewards and casualties twice.

City Guard Manager needs combat to remain fast enough for a management game while giving important incidents meaningful player input. The system must also be deterministic enough for the 30-day smoke campaign and stable save/load regression coverage.

## Decision
Runtime combat uses a four-stage boundary:

1. `CombatManager` captures an immutable encounter snapshot from manager-owned campaign data.
2. `CombatSimulation` resolves that snapshot on a fixed 14×8 arena using only the snapshot and its seed.
3. The simulation returns a compact, versioned action log plus a `CombatResult`.
4. `CombatManager` applies campaign consequences exactly once and retains a bounded replay history.

The simulation has no manager or UI side effects. Actor ordering, pathfinding tie-breaks, random choices, and post-battle death rolls are seeded and stable.

Theft and brawl incidents auto-resolve after arrival. Robberies and final investigation operations create a mandatory `AWAITING_ORDER` encounter. Mandatory encounters pause day advancement until the player chooses a squad tactic and valid deployment. Intel controls how much enemy information the overlay reveals, but never changes the authoritative snapshot.

Guard actors occupy one cell. Arenas are immutable 14×8 layouts selected by incident type. A squad remembers its last valid tactic and deployment as convenience data; every encounter revalidates those values against its arena.

Save schema 1.2 stores pending encounters and at most five recent applied encounters. Loading restores pending combat before squad reconciliation. Applying a result moves the encounter out of `AWAITING_ORDER`, so reloading or reopening a replay cannot repeat rewards, injuries, deaths, source completion, or equipment wear.

## Alternatives Considered
- Keep the one-roll power comparison: cheap, but opaque, non-replayable, and unable to support player deployment.
- Port the Mars2050 combat architecture wholesale: richer, but its broader entity/component and rendering structure is disproportionate for this management game.
- Build fully player-controlled tactical turns: offers maximum control, but would interrupt the campaign loop too often and greatly expand AI, input, content, and save scope.

## Consequences
- Important fights gain readable tactical input without turning every incident into a separate tactical game.
- The action log supports deterministic replay and automated invariant checks.
- Runtime combat has one authoritative orchestration path through `CombatManager`; the legacy resolver may remain only for compatibility tests until separately retired.
- Any simulation-rule change must either preserve replay compatibility or increment `CombatSimulation.SIMULATION_VERSION`.
- Combat snapshot, result, state transitions, and save defaults must remain covered by smoke tests.

## Related Artifacts
- Docs: `docs/contracts.md`, `docs/regression_checklist.md`
- Scripts: `scripts/managers/combat_manager.gd`, `scripts/systems/combat_simulation.gd`, `scripts/data/combat_encounter.gd`
- Tests: `tests/smoke/combat_simulation_test.gd`, `tests/smoke/combat_lifecycle_test.gd`
