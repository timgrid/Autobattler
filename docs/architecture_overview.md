# Architecture Overview

## Runtime Entry
`project.godot` boots `scenes/main/game_world.tscn`. The `GameWorld` scene script creates the main simulation systems, while global managers are provided through autoloads.

## Core Layers
- `scripts/autoloads/`: global services such as `GameManager`, `TimeManager`, `SaveManager`, and `EventBus`.
- `scripts/managers/`: mutable game state for guards, routes, crimes, factions, districts, buildings, stories, and related domains.
- `scripts/systems/`: deterministic gameplay logic such as combat, crime generation, patrol simulation, fatigue, morale, and training.
- `scripts/ui/`: scene scripts for `GameWorld`, `HUD`, `CityMap`, route editing, reports, and popups.
- `scripts/data/`: serializable data containers used by managers and systems.

## City Navigation Model
- District identity stays polygon-based, but movement is road-graph-based.
- `CityLayoutData` owns both render geometry (`road_paths`, district boundaries, building footprints) and navigation geometry (`road_nodes`, `road_edges`).
  - road polylines are normalized at every at-grade X/T crossing before the graph is built
  - bridge segments remain grade-separated even when their render geometry crosses another road
  - each graph node records `END`, `STRAIGHT`, `BEND`, `T_JUNCTION`, `CROSSROAD`, or `MULTIWAY` semantics
- The generator also exposes a lightweight periphery shell around the core city:
  - approach roads extend to the map edge
  - periphery polygons provide visual outskirts without becoming full gameplay districts
  - outer morphology may include more expressive fringe pockets such as farmland edges, tract approaches, port sprawl, and preset-driven slum spill
  - gatehouses, watchtowers, and wall segments can be attached as layout landmarks for road-facing choke points
- Core districts also expose access metadata on top of the graph:
  - `primary_entry_node_ids` for trunk ingress
  - `secondary_entry_node_ids` for alternate/local ingress
  - `patrol_hotspot_node_ids` for repeated local coverage
- `PatrolRoute` is graph-backed:
  - canonical authority is `node_ids`
  - cached render/movement path is `path_positions`
  - free-form waypoint movement is no longer the source of truth for patrols
- `SquadData` supports both patrol duty and graph travel:
  - `ON_DUTY` for active patrol or on-site investigation work
  - `EN_ROUTE` for movement along the road graph toward crimes or investigations
- Crime and investigation targets keep world positions, but dispatch logic snaps them to the nearest road nodes before travel.

## Data Flow
The typical flow is:
1. UI triggers an action or emits through `EventBus`.
2. A manager updates owned state.
3. A system performs calculations on data objects.
4. UI refreshes from manager state or emitted events.

Keep managers authoritative. Systems should not become hidden state stores.

## Runtime UI Surfaces
- `MapFirstHUD` owns the top status bar, semantic map-layer controls, urgent-event rail, scrollable contextual drawer, last-event journal, transient toast stack, save/load/help modal, and bottom dock. Its persistent shell lives in `scenes/ui/hud.tscn`; code creates only dynamic lists and drawer content. Guard dock cards reserve a portrait slot and open a shared recruitment window; recruitment candidates remain owned by `ManagementPanel` and are not saved as HUD state. The HUD stores only selected kind/ID and rebuilds presentation from manager state.
- `ManagementPanel` is now a hidden full-screen `ManagementScreen`: garrison, barracks, city, and intelligence replace the permanent right-side panel. Its master list expands into unused space and reserves the inspector column only while an entity detail is visible; the roster keeps local search/filter/sort presentation state.
- `UIFlowCoordinator` is local presentation flow for `MAP`, `MANAGEMENT`, and `ROUTE_EDIT`; time-owning and passive blockers preserve pre-modal pause state without owning campaign state. Dilemmas register as passive blockers because `DilemmaManager` owns their pause/resume policy.
- `ModalHost` is the shared blocking confirmation surface for save/load and irreversible management actions. It is transient and closes on load or a new campaign.
- `CityMap` owns district, building, road, marker, route, and navigation overlays, applies presentation-only semantic layer visibility, and emits local selection signals.

## Routing and Dispatch
- `RouteManager` builds patrol routes from control nodes by stitching shortest paths on the road graph.
- `DistrictManager` derives patrol-preference profiles from district type, danger, and wealth:
  - safe civic districts stay more trunk-oriented
  - dangerous districts bias deeper local coverage
  - alley probes are inserted selectively instead of uniformly
- `SquadManager` owns travel-state progression for dispatched squads.
- `CrimeManager` and `InvestigationManager` own domain transitions when a squad arrives:
  - investigation: `OPENED -> GATHERING_CLUES` on arrival
  - crime response: `DETECTED/ACTIVE -> IN_PROGRESS -> RESOLVED`
- `PatrolSimulator` only advances squads whose assignment is patrol duty; dispatched investigations and crime responses use explicit graph travel instead.
- Patrol coverage is no longer flat per district:
  - arterial/street/alley mix on a route affects how much coverage a district receives per hour
  - `SLUMS` and other hot districts can receive deeper local coverage than `PALACE` or `TEMPLE`

## Tactical Combat Flow
- Crime response and final investigation operations enter combat only after the squad reaches the target through the road graph.
- `CombatScenarioData` maps campaign incidents to one of four objectives and six handcrafted 14×8 arenas. Arena data owns blockers, half cover, difficult terrain, objective cells, deployment zones, and exits; it does not own campaign state.
- `CombatManager` snapshots the participating guards, stable weapon/role profiles, traits, opponent roles, scenario, arena, intel, tactical approach, force policy, and deployment. Managers remain authoritative before and after this boundary.
- `CombatSimulation` dispatches by snapshot version. The frozen v1 path preserves old pending fights and replays; v2 is a pure seeded tick simulation with contain, protect, secure, and neutralize objectives plus surrender/restraint, civilian, evidence, and dangerous-target outcomes.
- Theft and brawl incidents auto-resolve. Robbery, kidnapping, smuggling, dangerous raids, and final investigation operations stop the day loop in `AWAITING_ORDER` until the player confirms deployment, approach, and use-of-force policy.
- `CombatOverlay` renders objective/intel, qualitative deterministic risk bands, drag or keyboard deployment, and stored replay from encounter IDs. Replay speed/restart/skip are presentation state and cannot alter the calculated result.
- `CombatManager` applies injuries, rare lethal guard outcomes, fatigue, equipment wear, XP, source completion, public consequences, and squad return exactly once, then retains at most five encounters for replay. Full, partial, and failed objectives drive source status and reward multiplier.

## Debug and Tuning
- `scenes/tools/combat_balance_cli.tscn` runs deterministic balance batches without campaign managers. Pass `--combat-balance-samples=1000` after Godot's `--` separator for the manual per-scenario release report; the mandatory smoke gate uses a smaller deterministic batch.
- `CityMap` exposes a runtime navigation overlay toggle on `F3`.
- `city_layout_preview.gd` renders the same access metadata in the editor tool.
- Periphery and gate/wall landmarks should remain aligned with arterial approaches; they are visual morphology first, but they must still resolve to valid road access nodes.
- The overlay uses:
  - `P` for primary entries
  - `S` for secondary entries
  - `H` for patrol hotspots
  - `A` for alley/probe nodes pulled into the effective patrol plan
  - `E`, `B`, `T`, `X`, and `M` for end, bend, T-junction, crossroad, and multiway graph semantics

## Persistence
`SaveManager` serializes the main manager state and active system state into JSON under `user://saves/`. Save schema 1.3 retains the canonical layout identity and combat block, adding optional v2 scenario/objective/force-policy/terrain/profile/result fields. Pending v1 and v2 snapshots, plans, state, and bounded replay history round-trip; loading restores combat before squad reconciliation so a valid pending squad returns to `IN_COMBAT`. Missing v2 fields use compatibility defaults, missing combat defaults to an empty manager, and already applied encounters remain replay-only.

If a legacy or mismatched layout identity is loaded, routes and in-flight squad travel are rebuilt from saved world positions on the current graph before presentation rehydrates. `TrainingSystem` persists active sessions as `training.slots`; a guard's `TRAINING` status alone cannot resume a session because the skill and remaining hours are separate state. Missing or invalid training data normalizes that status to `HEALTHY`. Smoke suites pass an explicit test-only save root under `.test-runs/`; production saves never use that path. Save changes should preserve compatibility for missing keys and default values.

Personnel data is part of that persistence boundary: traits, hidden traits, equipment, fatigue, morale, squad schedules, and graph-travel fields restore defensively. The shipped `pious` trait doubles the high-standing Church blessing, and the crossbow uses the `crossbow` ability id so it trains archery. A fresh campaign resets old serializable state before recreating default factions, buildings, and gangs; loading a save never performs that bootstrap.

Narrative state is split deliberately: factions, gangs, global events, and story-chain progress serialize with the campaign, while the currently displayed dilemma and its FIFO queue are transient UI state. A load or new campaign dismisses the popup and leaves the simulation in paused planning.

## Testing Boundary
Smoke tests should assert invariants at the manager/autoload boundary: game boot, default districts, generated guards, patrol routes, crimes, combat lifecycle, and save/load roundtrips. Pure combat tests additionally compare serialized v1/v2 results for identical snapshot/seed inputs, validate all arena semantics and objectives, replay every action frame against arena bounds/collision invariants, and run deterministic multi-seed balance batches.

## Decision Memory
Use `docs/adr/` for architectural decisions that explain why the system is shaped this way. Overview docs describe the structure; ADRs explain the intent and tradeoffs behind major choices.
