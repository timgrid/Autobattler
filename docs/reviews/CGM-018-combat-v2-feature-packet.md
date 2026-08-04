# Feature Packet — CGM-018 Combat v2

Task ID: CGM-018

Milestone: Combat v2, eight-week implementation packet.

Lane: Core gameplay / integration.

Owner: Coordinator.

Branch: `task/CGM-018-combat-v2`.

Base SHA: `ac065ec6e9bd3ea3957c39013b9b98043214ee0c`.

Depends on: deterministic combat v1, map-first UI shell, save schema 1.2. PR #22 may merge independently before final rebase.

Feature: Deepen the existing prepare → deterministic autobattle → replay → consequences loop with force policy, scenario objectives, six handcrafted arenas, role-aware actors, qualitative risk forecast, and backward-compatible v1 combat playback.

Scope:

- Four objective types: contain, protect, secure, and neutralize.
- Independent tactical approach and use-of-force policy.
- Six immutable 14×8 arena templates with cover, difficult terrain, exits, deployment, and objective cells.
- Version-dispatched v1/v2 simulation, richer action log, objective outcomes, arrests, deaths, civilians, and evidence.
- Equipment, traits, skills, and specialization combat profiles.
- Qualitative 24-seed pre-combat forecast and deterministic batch balance lab.
- Planning and replay UI for the new contracts, including drag placement and keyboard fallback.
- Crime/investigation outcome integration and save schema 1.3 compatibility.

Owned files: combat data/system/manager/UI, crime and investigation completion, squad combat defaults, combat smoke tests, combat documentation and packets.

Exclusive files: `SaveManager`, `CombatManager`, `CombatSimulation`, `CombatOverlay`, `docs/contracts.md`, combat ADR, shared smoke runner.

Do not change: city generator/layout schema, canonical layout resource, navigation semantics, unrelated map-first selection behavior, full tactical manual control, procedural city-derived arenas, sound, or full sprite animation.

Contracts/signals checked: `CombatManager.set_plan`, simulation version dispatch, exactly-once result application, source completion, pending/recent save restoration, `combat_encounter_requested`, `combat_resolved`, and `combat_replay_available`.

Save impact: schema `1.2 -> 1.3`; all v2 fields are optional; v1 pending encounters and recent replays remain loadable through frozen simulation/action semantics.

Acceptance criteria:

- Identical supported snapshot, plan, and seed produce byte-equivalent results.
- Every scenario exposes a valid objective and handcrafted arena; movement, LOS, cover, difficult terrain, exits, and objective cells remain in bounds.
- Any force policy is always selectable; campaign consequences derive from actual arrests, escapes, deaths, civilian harm, and evidence outcome.
- Pending v1/v2 encounters and recent v1/v2 replays survive save/load without duplicate consequences.
- Forecast exposes qualitative bands only and never mutates campaign state.
- Important operations remain preparation-driven autobattles with no mid-combat orders.

Verification: changed-script validation, combat simulation/lifecycle/compatibility/balance smoke, 30-day campaign smoke, full smoke suite, workflow/policy/idiom/coordination validators, and full quality gate over merge-base..HEAD.

Handoff commit: recorded as branch head after the full gate.
