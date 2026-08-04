# Regression Checklist

Use this list after every non-trivial LLM patch.

## Boot and Scene Safety
- Main scene loads without parse errors.
- Edited scenes still reference valid scripts.
- Node paths used by UI scripts still exist.

## Autoload and API Safety
- `project.godot` autoload names did not drift.
- Public methods called across managers/systems still exist.
- No new `class_name` conflict warnings were introduced.

## Gameplay Invariants
- Guard count is never negative.
- Each patrol route has at least 2 graph nodes.
- Each patrol route rebuilds a usable `path_positions` polyline from the current city layout.
- Each core district exposes:
  - at least 1 `primary_entry_node_id`
  - at least 1 `secondary_entry_node_id`
  - at least 2 `patrol_hotspot_node_ids`
- Default districts are still created on a fresh boot.
- Crime generation still creates active crimes for a new game.
- Investigation assignment starts with squad travel instead of immediate on-site work.
- Manual crime response starts with squad travel instead of immediate combat resolution.
- Theft and brawl encounters auto-resolve only after arrival; robbery, kidnapping, smuggling, dangerous raids, and final investigation operations stop in `AWAITING_ORDER`.
- The same supported v1 or v2 combat snapshot and seed produce byte-equivalent serialized results and action frames.
- Combat movement remains inside the 14×8 arena, avoids blocked/occupied cells, never cuts diagonally through a blocked corner, pays extra difficult-terrain cost, and applies 30% ranged-damage reduction in half cover.
- Every shipped alley, tavern, market, warehouse, courtyard, and gang-hideout arena provides valid deployment, exits, objective cells, and non-overlapping terrain semantics.
- Contain, protect, secure, and neutralize scenarios always produce explicit full/partial/failed objective status and no orphan objective actor IDs.
- Arrest-first produces no suspect deaths from guard attacks; proportional reserves lethal force for dangerous targets; lethal policy remains selectable and records actual deaths.
- Resolving combat leaves no orphan responding squad ID and returns a patrol interception to `ON_DUTY`/`PATROL`.
- Default patrol plans still use arterial trunk movement and include hotspot coverage.
- Dangerous districts still produce patrol plans at least as deep as safe civic districts.
- Walled/periphery presets still generate gate/wall landmarks near outer approaches with valid access nodes.

## Persistence
- Save succeeds after a fresh boot.
- Load restores day, guard count, route count, and crime count.
- Loading through the HUD returns to `PLANNING`, pauses time, and refreshes HUD, map, roster, management panel, and day-report state.
- After load, CityMap only rebuilds visuals: district, faction, building, route, crime, and investigation counts must not change after two frames.
- New serialized fields have safe defaults when absent.
- Squad travel fields (`current_node_id`, travel path/progress, target ids) restore safely when absent.
- Save/load with a mandatory pending encounter restores its snapshot, seed, tactic, force policy, objective/scenario, placements, source ownership, and squad `IN_COMBAT` state.
- Resolving and reloading an applied encounter cannot repeat XP, rewards, injuries, deaths, equipment wear, reputation changes, or source completion.
- Legacy saves without `combat` load with an empty encounter list and no squad stuck in `IN_COMBAT`; valid pending and recent simulation-v1 encounters load and replay through the frozen v1 path.

## UI and Signals
- Signals still point to valid methods.
- Guard assignment drag: start from a healthy reserve guard or an `IDLE` squad member; the right drawer must list all squads, reject full/on-duty/current targets, accept an idle squad with capacity, and offer reserve only for an idle source squad. Cancel must restore the prior drawer selection; map and management buttons remain usable without drag-and-drop.
- Drag lifecycle safety: complete and cancel guard/squad drags from both map dock and ManagementScreen; the Godot log must contain no `Object is locked` or `Attempted to free a locked object` errors while source cards are rebuilt.
- Empty squad assignment: the `Отряды` dock must always expose `Создать отряд`; dropping a guard onto the create target must create one squad and assign that guard without leaving an orphan squad on failure.
- Guard assignment safety: moving a commander out of an idle squad clears only that squad's commander ID; failed transfers never remove the source membership; no guard can be dropped directly onto a route.
- Squad order drag: a deployable idle squad can be dropped onto an unassigned crime, investigation, or patrol route; unavailable squads cannot start the drag, stale targets reject with feedback, and cancellation restores the previous map drawer.
- Popups and overlays can still find their target nodes.
- Combat overlay: low/medium/high intel reveals only the contracted enemy detail; objective and terrain semantics remain readable; deployment accepts valid guard cells via drag, click, or keyboard; approach and force policy are independent; collisions and blocked cells are rejected.
- Combat forecast: valid plans show qualitative failure/guard/escape/civilian bands only, repeated requests are deterministic/cached, and neither forecast nor presentation mutates the encounter snapshot.
- Mandatory combat owns pause state and cannot close unresolved. Replay x1/x2/x4, restart, and skip alter presentation only; the displayed result and campaign state stay unchanged.
- Reopening one of the five recent combats replays its stored action log without recalculating or reapplying the encounter.
- Map markers and route visuals still build after boot.
- Context drawer: select crime, investigation, district, building, squad, route, and guard through map, rail, or dock; each card must resolve current data by ID and close cleanly.
- Context actions: guard equipment opens the selected guard's equipment view; district threats open their crime/investigation card; an affordable building upgrade requires confirmation; squad and route cards expose valid assignment/recall actions with disabled-state explanations.
- Map layers: independently toggle crime, investigation, squad, patrol-route, and zoom-dependent label layers; existing and newly created markers must follow the toggle, while selected/hovered context remains readable. Route editing temporarily replaces the layer toolbar.
- Guard dock: verify every guard card has a portrait slot and readable name/status/HP; clicking the card opens guard context, its explicit `ЭКИП.` action opens that guard's equipment detail, and `+ Нанять` opens available recruits, refreshes the list, and adds the hired recruit to the same dock without reopening management.
- Management roster: search by name, filter reserve/assigned/attention states, and sort by name/level/readiness without losing keyboard focus. The list uses the full width until a detail inspector opens.
- Feedback and keyboard: notifications appear both in the bounded journal and in a maximum-three toast stack without blocking input; `F1` lists `Esc`, `Space`, `M`, `Ctrl+S`, map movement, and zoom controls.
- `EN_ROUTE` squads render on the map without falling back to off-road positions.
- Crime and investigation overlays do not offer duplicate dispatch while a squad is already assigned.
- Runtime debug overlay still toggles without breaking map interaction.
	- F3 shows `E`/`B`/`T`/`X`/`M` only for graph semantic nodes; ordinary straight-through nodes remain unmarked.
- Generator preview still renders district access markers after regeneration.
- Periphery visuals and gate/wall landmarks still render without collapsing hover or route overlays.
- Save/load: save a planning state, load it from the HUD, and confirm no duplicate guards, routes, or crimes appear.
- Training save/load: save with an active training session, load it, confirm the skill and remaining hours resume, then confirm a new campaign clears the session.
- Legacy save fixture: run the static `legacy_v1_missing_optional_fields.json` suite; confirm missing training/story/trait/equipment/schedule/travel fields use safe defaults, then re-save and reload it.
	- Topology save fixture: run `legacy_v21_graph_topology.json`; confirm routes and EN_ROUTE crime/investigation squads migrate to current graph IDs, preserve target ownership, and stay stable after re-save/reload.
- UI reload: load and start a new campaign with an open map drawer, management screen, RouteEditor, tooltip, day report, or confirmation; confirm each returns to paused map planning with transient UI closed and HUD/map markers matching the campaign state.
- Map readability: at distant zoom, confirm district, landmark, and squad captions are hidden unless hovered or selected; selected crime and investigation markers retain a non-colour visual emphasis.
- ManagementScreen tabs: traverse all eleven subsections and open a guard detail from the dock; each section must render and selection must return to the guard list.
- Squad dispatch: send one squad to a crime and one to an investigation; both must show `EN_ROUTE` before arrival.
	- Road topology: verify synthetic X and T crossings route through a shared node, while a bridge-over-road crossing remains disconnected.
- Patrol return: intercept a detected crime from patrol and confirm the squad returns to `ON_DUTY` patrol.
- Day report: run a full day, review the report, and continue into planning.
- Day report layout: confirm the Continue button remains visible below the scrolling report body and `Esc` continues into planning.
- Confirmations: cancel and accept guard firing, squad disbanding, route deletion, occupied save-slot overwrite, and load; campaign state must change only after acceptance.
- Dilemma: trigger random and story dilemmas, including both in the same day tick; confirm they are shown one by one, block map actions without taking pause ownership from `DilemmaManager`, each selected effect applies, the queue resumes an active simulation without overriding a manual pause, and load/new campaign dismisses stale popup state.
- Story reset: advance a story step, start a new campaign, and confirm no prior chain or completed-story state carries over.
- Roster selection: select a guard from the roster bar, open its detail view, and switch tabs without a stale selection.
- Personnel systems: verify day/night squad schedules, patrol fatigue and rest, a full eight-hour training cycle, and squad morale equipment bonus.
- Personnel effects: verify all shipped traits and equipment abilities, including the doubled pious Church blessing and crossbow archery XP.
- Narrative persistence: resolve a story choice that affects gold, faction standing, reputation, morale, and gang intel; save/load it with an active event and a pending next story step.
- Release candidate: follow `docs/release/rc1_30_day_playthrough.md` on desktop; do not substitute the automated 30-day suite for its manual evidence.

## Verification Command
Run:

```powershell
.\tests\smoke\run_smoke_tests.ps1
```

If Godot MCP is connected, also check `get_errors` before merging.
