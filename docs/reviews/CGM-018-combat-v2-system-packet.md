# System Packet — CGM-018 Combat v2

Feature: Versioned objective and force-policy autobattle.

System or manager: `CombatSimulation`, frozen `CombatSimulationV1`, `CombatBalanceLab`, and `CombatManager` orchestration.

Inputs: Immutable encounter snapshot, simulation version, tactic, force policy, placements, and integer seed.

Outputs: `CombatResult` with objective status, actor outcomes, arrests/deaths/escapes, civilian/evidence/target outcomes, and ordered action frames.

State mutated: Pure systems mutate copied local actor dictionaries only. `CombatManager` applies guard/source/economy/reputation/squad consequences exactly once.

Signals emitted: Existing `combat_encounter_requested`, `combat_resolved`, and `combat_replay_available`; no signal contract additions.

Data objects touched: `CombatEncounter`, `CombatResult`, `CombatArenaData`, scenario resources, guard/equipment/squad snapshots.

Invariants: v1 frozen; v2 deterministic; no manager reads from simulation; 14×8 bounds/collision/LOS; explicit objective status; all force policies selectable; forecast copy-only.

Touched files: combat data/system/manager, crime/investigation completion, combat smoke tests, contracts/ADR.

Acceptance criteria: deterministic v1/v2 results, six valid arenas, four objectives, policy outcome differences, exactly-once consequences, deterministic batch metrics.

Verification required: combat simulation, compatibility, balance, lifecycle, 30-day campaign, and full quality gate.

Regression risks: pathfinding cost drift, v1 replay reinterpretation, surrender/restraint occupancy, objective termination, duplicate campaign effects.
