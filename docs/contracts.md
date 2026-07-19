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
- `SaveManager`
  - Owns save/load entry points and backward-compatible defaults.
  - Save schema changes require `docs/templates/save_packet.md`.
  - Save schema `1.1` persists `layout_identity`; when it differs from the current canonical layout, graph-backed routes and in-flight squads must be rebuilt from saved world positions before UI rehydration.
  - Active training is saved as an optional `training.slots` array with `guard_id`, `skill`, and `hours_remaining` fields.
  - A missing or invalid training block must not leave a guard permanently in `TRAINING`.
- `EventBus`
  - Emits stable gameplay and UI coordination signals.
  - Renaming or removing signals requires explicit review of listeners.
  - `game_loaded(slot)` is the UI refresh boundary after a successful `GameManager.load_saved_game()` call.
  - UI listeners rebuild presentation only; they must not initialize or mutate manager-owned campaign state during `game_loaded`.
- `DilemmaManager`
  - Owns the FIFO presentation flow for runtime dilemmas.
  - Runtime producers must call `request_dilemma(dilemma)` rather than emitting `dilemma_triggered` directly.
  - It pauses an active simulation once, presents queued dilemmas in order, and resumes only after the queue drains.

## UI Report Contract
- `day_report_ready(report)` carries the snapshot used for report summary fields. UI may read managers only for detailed lists, not to replace summary values from the report.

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
  - Public dispatch methods must leave squads in a consistent status:
    - `IDLE` when available
    - `EN_ROUTE` while travelling on the road graph
    - `ON_DUTY` only after reaching the assigned patrol/investigation/crime target
  - Layout migration must preserve a valid squad assignment and target when possible; it must not leave orphan crime or investigation squad IDs.
- `CrimeManager`
  - Owns crime lifecycle and responding squad ownership.
  - If a crime has `responding_squad_id`, status must reflect that (`IN_PROGRESS` until arrival or recall).
- `InvestigationManager`
  - Owns investigation phases and squad assignment.
  - Assignment must not skip the travel step; `GATHERING_CLUES` starts only after the assigned squad arrives.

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
- Guard traits, hidden traits, equipment, fatigue, morale, squad schedule, and graph-travel fields remain backward-compatible during deserialization when older saves omit them.

## State-Machine Contracts
Use named states for multi-step flows. At minimum, document:
- current state identifiers
- allowed transitions
- side effects on enter
- side effects on exit

The day loop already depends on explicit game states and should remain the reference pattern for future flow-heavy features.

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
