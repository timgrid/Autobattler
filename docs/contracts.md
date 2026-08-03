# Contracts

This file records stable public contracts that LLM-driven changes should preserve or update deliberately.

## Autoload Contracts
- `GameManager`
  - Owns top-level game state transitions.
  - Public flow methods include `start_new_game()`, `load_saved_game(slot) -> bool`, `reset_campaign_state()`, and `run_full_day()`.
  - A successful load always ends in `PLANNING` with time paused and emits `EventBus.game_loaded(slot)`.
  - Changes here require state-flow review and smoke coverage.
- `TimeManager`
  - Owns day/time advancement and pause state.
  - Public methods must keep simulation flow predictable for smoke tests.
  - `advance_full_day()` stops at the first mandatory pending combat; it never advances campaign time past an unresolved player decision.
- `SaveManager`
  - Owns save/load entry points and backward-compatible defaults.
  - Save schema changes require `docs/templates/save_packet.md`.
  - Save schema `1.3` retains the `1.2` combat block and adds optional Combat v2 scenario, objective, force-policy, terrain, actor-profile, and result fields.
  - Pending and recent simulation-v1 encounters remain supported by the frozen v1 simulator and stored action semantics. A missing v2 field defaults to proportional force, contain objective, and the legacy arena/scenario mapping.
  - `combat.encounters` stores pending encounters plus a bounded recent replay history, `combat.recent_ids` preserves its order, and `combat.next_id` prevents ID reuse.
  - A missing or malformed combat block defaults to no encounters. Loading must restore combat before squad-state reconciliation.
  - When `layout_identity` differs from the current canonical layout, graph-backed routes and in-flight squads must be rebuilt from saved world positions before UI rehydration.
  - Active training is saved as an optional `training.slots` array with `guard_id`, `skill`, and `hours_remaining` fields.
  - A missing or invalid training block must not leave a guard permanently in `TRAINING`.
- `CombatManager`
  - Owns serializable encounter lifecycle, snapshot construction, pure simulation invocation, and exactly-once application of campaign consequences.
  - Public flow methods are `begin_crime_encounter()`, `begin_investigation_encounter()`, `set_plan(encounter_id, tactic, placements, force_policy := PROPORTIONAL)`, `resolve_encounter()`, `mark_presented()`, and `request_pending_presentation()`.
  - `get_risk_forecast()` samples derived deterministic seeds against a copied snapshot and returns qualitative risk bands only. It must not expose exact percentages or mutate the authoritative encounter.
  - Query methods return encounters by ID, pending encounters, and at most five recent encounters. UI must not retain manager-owned encounter objects after rebuilding presentation.
  - A pending mandatory encounter blocks `GameManager.run_full_day()` and active time advancement.
  - `serialize_all()`, `deserialize_all()`, and `reconcile_loaded_state()` are the persistence boundary. Reconciliation removes orphan encounters and restores valid pending squads to `IN_COMBAT`.
- `EventBus`
  - Emits stable gameplay and UI coordination signals.
  - Renaming or removing signals requires explicit review of listeners.
  - `game_loaded(slot)` is the UI refresh boundary after a successful `GameManager.load_saved_game()` call.
  - UI listeners rebuild presentation only; they must not initialize or mutate manager-owned campaign state during `game_loaded`.
  - `combat_encounter_requested(encounter_id)` requests presentation by ID; `combat_resolved(encounter_id, result)` announces an applied result; `combat_replay_available(encounter_id)` announces bounded replay availability.
- `DilemmaManager`
  - Owns the FIFO presentation flow for runtime dilemmas.
  - Runtime producers must call `request_dilemma(dilemma)` rather than emitting `dilemma_triggered` directly.
  - `has_pending_dilemma()` exposes only queue presence for UI ordering; it does not transfer pause ownership.
  - It pauses an active simulation once, presents queued dilemmas in order, and resumes only after the queue drains.

## UI Report Contract
- `day_report_ready(report)` carries the snapshot used for report summary fields. UI may read managers only for detailed lists, not to replace summary values from the report.

## Map-first UI Contract
- `CityMap` emits local `entity_selected(kind: StringName, entity_id: Variant)` and `selection_cleared` signals. It does not put selection state on `EventBus`.
- Map HUD exposes `select_entity(kind, id)`, `clear_selection()`, and `open_management(section, entity_id, entity_kind)`. Selection stores only kind and ID, and management handoff keeps the kind explicit so colliding guard/squad/route IDs cannot open the wrong detail.
- Guard assignment drag data contains only `kind: "guard_assignment"` and `guard_id`. During a drag, map and management drawers render transient local drop targets, then restore their preceding ID-based context on completion or cancellation.
- The squad dock always exposes a keyboard/mouse-accessible create action. During guard assignment, dropping onto `CreateSquadDropTarget` creates the squad and assigns the guard in one user action; a failed assignment must not leave an empty squad behind.
- Every guard portrait card exposes a focusable `EquipmentQuickAction` that opens the equipment subsection for that guard by ID. The card itself still opens guard context and remains the drag source for squad assignment.
- Guard-to-route drag assignment is intentionally unsupported: only a squad may be assigned to a route.
- Squad order drag data contains only `kind: "squad_order"` and `squad_id`. Starting from a deployable squad temporarily replaces the map drawer with ID-based crime, investigation, and patrol-route targets; manager APIs revalidate the order at drop time and the prior drawer context is then restored.
- `ManagementPanel` acts as the `ManagementScreen` contract: `open(section := &"garrison", entity_id := -1, entity_kind := &"")`, `close()`, and `closed`. The explicit kind prevents colliding numeric IDs from opening the wrong entity. It also owns transient recruitment candidates for both Barracks and the map dock through `get_recruitment_candidates()`, `refresh_recruitment_candidates()`, and `hire_recruitment_candidate(candidate)`.
- `CityMap.set_layer_visibility(layer_name, visible)` and `is_layer_visible(layer_name)` expose presentation-only visibility for `crimes`, `investigations`, `squads`, `routes`, and `labels`. These preferences never mutate manager data; selected or hovered entity labels remain visible for context.
- Runtime notifications are mirrored into the bounded session journal and a maximum of three non-blocking transient toasts. Toasts use `MOUSE_FILTER_IGNORE` and cannot own gameplay input.
- `RouteEditor` exposes `editing_state_changed(active)`, `control_point_count_changed(count)`, `undo_last_waypoint()`, and `finish_editing()` in addition to the legacy route signals.
- `ModalHost` owns dismissible confirmation presentation. Confirmation payloads contain action IDs or callbacks that re-resolve current manager state; confirmation UI does not retain gameplay Resources.
- `UIFlowCoordinator` distinguishes time-owning blockers from passive presentation blockers. `DilemmaPopup` uses the latter so `DilemmaManager` remains the sole owner of dilemma pause/resume behaviour.
- `CombatOverlay` is the sole runtime tactical-combat surface. It resolves encounter data by ID, exposes a 14×8 placement/replay grid, and registers as a time-owning blocker.
- A mandatory combat overlay cannot be dismissed while its encounter remains `AWAITING_ORDER`. Replay speed and skip controls affect presentation only, never simulation or campaign results.
- Combat placement carries guard IDs and cell coordinates only. `CombatManager.set_plan()` revalidates every cell before simulation and persists the last valid squad tactic, force policy, and placement.
- Tactical approach and use-of-force policy are independent choices. `ARREST_FIRST`, `PROPORTIONAL`, and `LETHAL` are always selectable; legality is not an availability gate. Campaign consequences derive from actual arrests, escapes, suspect deaths, civilian harm, and evidence outcome.
- Combat planning supports roster-to-grid drag-and-drop plus the equivalent guard selection/cell action with mouse or keyboard. Drag payloads contain only `type: "combat_guard"` and `guard_id`; manager validation remains authoritative.
- The overlay shows qualitative failure, guard, escape, and civilian-risk bands. Replay renders stored movement, attack/miss/damage, morale, healing, surrender/restraint, objective, downed/death, and escape actions without recalculation.
- Level-up presentation queues guard IDs only. Deferring with `Esc` restores unspent skill points and allows the guard card to reopen distribution later.
- `game_loaded` is presentation rehydration only: map UI closes management, drawer, and modal state, clears temporary selections, and does not mutate manager-owned state.

## Manager Contracts
- Managers own mutable domain state and should expose retrieval and mutation APIs without hiding extra global state elsewhere.
- A manager change must declare:
  - methods added or removed
  - return shape changes
  - signals or events emitted
  - save/load impact if the manager owns serializable state
- `RouteManager`
  - Owns patrol-route creation and persistence.
  - Graph-backed routes must preserve `node_ids` as the authority and rebuild `path_positions` from layout data.
  - A layout migration may replace stale serialized node IDs, but must retain the route id, name, loop flag, covered districts, and a valid graph path when saved positions resolve.
- `DistrictManager`
  - Owns runtime district state plus patrol-access interpretation of the generated layout.
  - Public patrol helpers must keep district access metadata consistent:
    - `primary_entry_node_ids`
    - `secondary_entry_node_ids`
    - `patrol_hotspot_node_ids`
  - Default patrol planning must remain hierarchy-aware and route through graph nodes rather than free-map points.
- `SquadManager`
  - Owns squad assignment state, patrol progress, and graph travel state.
  - `can_move_guard_to_squad()`, `move_guard_to_squad()`, `can_move_guard_to_reserve()`, and `move_guard_to_reserve()` are the authoritative membership-transfer API for UI. They accept only healthy guards from reserve or an `IDLE` source squad, and target only an `IDLE` squad with capacity.
  - `membership_changed(guard_id, previous_squad_id, next_squad_id)` is a local manager signal for presentation refresh. It does not change save data or add an `EventBus` UI signal.
  - Public dispatch methods must leave squads in a consistent status:
    - `IDLE` when available
    - `EN_ROUTE` while travelling on the road graph
    - `ON_DUTY` only after reaching the assigned patrol/investigation/crime target
    - `IN_COMBAT` while a valid pending encounter owns the squad
  - `enter_combat()` and `finish_combat()` are the authoritative combat-status boundary. A patrol interception returns to `ON_DUTY` and `PATROL`; other completed encounters return the surviving squad to `IDLE`.
  - Layout migration must preserve a valid squad assignment and target when possible; it must not leave orphan crime or investigation squad IDs.
- `CrimeManager`
  - Owns crime lifecycle and responding squad ownership.
  - If a crime has `responding_squad_id`, status must reflect that (`IN_PROGRESS` until arrival or recall).
  - Arrival creates a combat encounter through `CombatManager`; `complete_combat()` is the only combat-result completion path.
  - Full and partial objective success close the crime as `RESOLVED`; partial success grants half reward. Failed combat marks the crime `ESCAPED`, never `RESOLVED`.
- `InvestigationManager`
  - Owns investigation phases and squad assignment.
  - Assignment must not skip the travel step; `GATHERING_CLUES` starts only after the assigned squad arrives.
  - Entering the final `OPERATION` phase creates a mandatory combat encounter. `complete_operation()` applies the operation outcome once and closes the investigation.
  - Full and partial operation success resolve the investigation; partial success grants half reward and does not unlock full-success gang/chain effects. Failure transitions to `FAILED`.

## System Contracts
- Systems should be deterministic given the same inputs and world state.
- A system change must declare:
  - required input data objects
  - changed output shape
  - side effects on manager state
  - invariants that should stay true after execution
- `PatrolSimulator`
  - Accepts only graph-backed patrol routes as authoritative movement input.
  - Must not advance non-patrol dispatches; crime response and investigation travel belong to `SquadManager`.
  - Patrol-coverage gain should stay route-aware:
    - trunk-heavy routes increase broad district coverage
    - local/hotspot/alley-heavy routes increase deeper local coverage in dangerous districts
- `CrimeGenerator`
  - `generate_daily_crimes()` remains stochastic for normal day progression.
  - `generate_initial_crimes()` must return at least one active crime whenever the initialized city has a district, so a new campaign has an actionable incident.
- `CombatSimulation`
  - Input is a complete immutable snapshot plus an integer seed; it must not read or mutate managers, autoloads, scenes, or UI.
  - Output is a `CombatResult` with a version, final actor outcomes, and compact ordered action frames sufficient for replay.
  - The same supported snapshot and seed must produce identical serialized output.
  - Actors occupy one cell on immutable 14×8 arenas. Movement must remain in bounds, avoid blocked/occupied cells, and forbid diagonal corner cutting through walls.
  - Stable actor initiative/ID ordering and deterministic pathfinding tie-breaks are part of replay compatibility.
  - A rule change that invalidates old action semantics must increment `SIMULATION_VERSION`.
  - Version 2 has four objective types (`CONTAIN`, `PROTECT`, `SECURE`, `NEUTRALIZE`) and three independent force policies. Objective status is always `FULL`, `PARTIAL`, or `FAILED`.
  - Version dispatch supports simulation versions 1 and 2. Version 1 is frozen; no v2 rule may be backported into its implementation.
  - Six handcrafted arenas (`alley`, `tavern`, `market`, `warehouse`, `courtyard`, `gang_hideout`) expose blockers, half cover, difficult terrain, objective cells, deployments, and exits. Half cover reduces ranged damage by 30%; difficult terrain increases movement cost.
  - The four tactical approaches have stable meanings: assault raises attack and lowers defence; cordon prioritizes exits and control; ambush grants an intel-scaled opening advantage; cautious raises defence and retreats earlier.
- `TrainingSystem`
  - Owns active eight-hour training slots, including the target skill and remaining hours.
  - `serialize_all()` and `deserialize_all(data)` are the persistence boundary for those slots; guard status alone is not enough to resume training.
  - A valid restored slot sets its guard to `TRAINING`; missing, malformed, or orphaned slots normalize prior `TRAINING` status to `HEALTHY`.
  - Starting a new campaign clears all active training slots.
- `GangManager`
  - A fresh campaign recreates the default gangs after clearing old serialized state.
  - Loading a saved campaign restores only the saved gang list; `game_loaded` must not create extra gangs.
- `StoryManager`
  - Story chains persist their trigger and current-step state; faction, gang, event, and story data must round-trip together through `SaveManager`.
  - A story step must set its active dilemma id for every presentation, even after the `dilemma_resolved` listener was previously connected.
  - Runtime dilemma presentation is intentionally transient: load/new game clears the popup and queue rather than restoring a stale choice.

## Personnel Contracts
- Every trait and non-empty `EquipmentData.special_ability` exposed by shipped presets must have a runtime effect and deterministic smoke coverage.
- `pious` doubles the morale gained from the existing high-standing Church blessing: +10 total instead of the standard +5.
- `EquipmentPresets.crossbow()` uses the existing `crossbow` ability id, so combat and skill resolution award `archery` XP.
- Main weapons persist a stable `combat_profile_id`: `club`, `sword`, `spear`, or `crossbow`; missing legacy values migrate once during equipment deserialization. Combat snapshot construction must not infer weapon roles from live numeric-stat signatures.
- Guard traits, hidden traits, equipment, fatigue, morale, squad schedule, and graph-travel fields remain backward-compatible during deserialization when older saves omit them.

## State-Machine Contracts
Use named states for multi-step flows. At minimum, document:
- current state identifiers
- allowed transitions
- side effects on enter
- side effects on exit

The day loop already depends on explicit game states and should remain the reference pattern for future flow-heavy features.

Combat encounter states are:

- `AWAITING_ORDER -> SIMULATED -> APPLIED -> PRESENTED`
- Auto-resolved incidents traverse the first three states in one manager call.
- `SIMULATED` is transient runtime bookkeeping; campaign consequences are applied before `APPLIED`.
- Only `AWAITING_ORDER` encounters block time and are restored as actionable after load.
- `APPLIED` and `PRESENTED` encounters are replay-only and can never apply campaign consequences again.

## Navigation Contracts
- The city road graph is the movement source of truth.
- District polygons remain authoritative for territory, UI, and balancing, not for free-form movement.
- Landmark/building interactions may use world positions for display, but travel and ETA logic must resolve through nearest graph nodes.
- At-grade non-collinear road intersections, including endpoint-on-segment contact, are shared graph nodes. Bridge segments do not gain new interior connections from visual crossings.
- `CityRoadNodeData.intersection_kind` is the topology semantic: `END`, `STRAIGHT`, `BEND`, `T_JUNCTION`, `CROSSROAD`, or `MULTIWAY`; gameplay currently reads it only for navigation simplification and debug presentation.
- Lightweight periphery geometry may add non-core gate, wall, and watchtower landmarks:
  - they are layout-level structures, not standalone manager-owned gameplay districts
  - each such landmark should still resolve to a valid `access_node_id`
  - `walled_market_town` may add wall segments near gate approaches, but this must not break route graph validity
- District access metadata sits between geometry and behavior:
  - `primary entries` represent preferred trunk ingress
  - `secondary entries` represent alternate/local ingress
  - `patrol hotspots` represent repeated local coverage points
  - runtime patrol plans may add alley/probe nodes, but they must still remain graph-valid
