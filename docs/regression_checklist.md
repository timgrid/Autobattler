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

## UI and Signals
- Signals still point to valid methods.
- Popups and overlays can still find their target nodes.
- Map markers and route visuals still build after boot.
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
- UI reload: keep a non-default ManagementPanel tab open, load a save, confirm the tab/collapse state remains, its detail modal closes, and HUD/roster/map markers match the save.
- ManagementPanel tabs: traverse all nine subtabs and open a guard detail from the roster bar; each tab must render and roster selection must return to the guard list.
- Squad dispatch: send one squad to a crime and one to an investigation; both must show `EN_ROUTE` before arrival.
	- Road topology: verify synthetic X and T crossings route through a shared node, while a bridge-over-road crossing remains disconnected.
- Patrol return: intercept a detected crime from patrol and confirm the squad returns to `ON_DUTY` patrol.
- Day report: run a full day, review the report, and continue into planning.
- Dilemma: trigger random and story dilemmas, including both in the same day tick; confirm they are shown one by one, each selected effect applies, the queue resumes an active simulation without overriding a manual pause, and load/new campaign dismisses stale popup state.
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
