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
- Default districts are still created on a fresh boot.
- Crime generation still creates active crimes for a new game.
- Investigation assignment starts with squad travel instead of immediate on-site work.
- Manual crime response starts with squad travel instead of immediate combat resolution.

## Persistence
- Save succeeds after a fresh boot.
- Load restores day, guard count, route count, and crime count.
- New serialized fields have safe defaults when absent.
- Squad travel fields (`current_node_id`, travel path/progress, target ids) restore safely when absent.

## UI and Signals
- Signals still point to valid methods.
- Popups and overlays can still find their target nodes.
- Map markers and route visuals still build after boot.
- `EN_ROUTE` squads render on the map without falling back to off-road positions.
- Crime and investigation overlays do not offer duplicate dispatch while a squad is already assigned.

## Verification Command
Run:

```powershell
.\tests\smoke\run_smoke_tests.ps1
```

If Godot MCP is connected, also check `get_errors` before merging.
