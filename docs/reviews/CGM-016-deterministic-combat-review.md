# CGM-016 Deterministic Tactical Combat — review report

Task: Integrate deterministic 14×8 tactical combat with mandatory preparation, replay, and save-safe lifecycle.

Files reviewed: combat data/system/manager/UI; crime, investigation, squad, game/time/save lifecycle integration; game-world scene; HUD; smoke suites; ADR/contracts/architecture/GDD/checklists.

Scene paths reviewed: `GameWorld/CombatOverlay`, `GameWorld/HUD`, and the runtime main scene root.

Contracts checked:

- Combat simulation receives snapshot+seed only and has no manager/UI side effects.
- Encounter presentation and replay resolve by ID.
- Mandatory combat blocks time and cannot be dismissed unresolved.
- Crime/investigation source completion and campaign consequences have one manager-owned application path.
- Save schema 1.2 remains backward-compatible when combat fields are absent.

State transitions checked: `AWAITING_ORDER -> SIMULATED -> APPLIED -> PRESENTED`; squad travel/duty to `IN_COMBAT`, then idle or patrol resume; investigation `OPERATION` to completion.

Save compatibility checked: pending encounter, plan, snapshot, seed, source ownership, recent replay order, and no-repeat application are covered by lifecycle smoke. Legacy fields default safely.

Invariant checks: deterministic serialized result; 14×8 bounds; blocked/occupied movement; diagonal wall-corner prevention; stable replay frames; no orphan responding squad; non-negative campaign effects.

Findings: implementation review is complete; final full-suite and quality-gate evidence is recorded in the PR handoff.

Residual risks:

- Headless tests validate structure and interaction state, not final pixel readability or animation feel.
- Simulation version 1 has no cross-version replay migration; incompatible future action semantics must increment the version.
- The legacy `CombatResolver` remains for compatibility/personnel tests and should be retired only in a separate packet.

Follow-up work: interactive desktop review of all three arenas, low/medium/high intel states, placement, and x1/x2/x4 replay timing before release packaging.
