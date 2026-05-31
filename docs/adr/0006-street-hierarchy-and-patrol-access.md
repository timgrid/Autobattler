# ADR 0006: Add street hierarchy and district patrol access metadata

## Status
Accepted

## Context
Once patrols moved onto the road graph, all roads were still treated too uniformly. A valid path existed, but the game could not distinguish trunk circulation from local coverage. That made patrol plans flat and districts feel too similar despite different crime rates and identities.

The generator also needed a stable way to express how patrols should enter and cover a district without hardcoding per-scene logic.

## Decision
Add two layers on top of the road graph:

1. Street hierarchy
- `arterial`
- `street`
- `alley`
- optional `trail`

2. District patrol-access metadata
- `primary_entry_node_ids`
- `secondary_entry_node_ids`
- `patrol_hotspot_node_ids`

Runtime patrol planning must use this metadata to build hierarchy-aware patrol plans:
- safe civic districts stay more trunk-oriented
- dangerous districts get deeper local coverage
- alley probes are inserted selectively rather than uniformly

Patrol coverage gain is also route-aware, so a district covered through trunk roads is not treated the same as one receiving deeper hotspot and alley attention.

## Alternatives Considered
- Keep a flat graph with weighted shortest paths only:
  Useful for travel, but not expressive enough for district-specific patrol behavior.
- Hardcode preferred nodes per district in gameplay code:
  Fast initially, but fragile and detached from procedural generation.
- Use only district type without generated access metadata:
  Too coarse; it ignores the actual topology of the generated layout.

## Consequences
- The generator is now responsible for more than shapes; it also produces patrol semantics.
- Runtime district state must preserve access metadata through load/setup.
- Default patrol planning and tuning can evolve without rewriting the graph foundation.
- Debug overlays and smoke invariants become important for verifying that access data matches the generated geometry.

## Related Artifacts
- Docs: `docs/architecture_overview.md`, `docs/contracts.md`, `docs/regression_checklist.md`
- Scripts: `scripts/systems/city_layout_generator.gd`, `scripts/managers/district_manager.gd`, `scripts/systems/patrol_simulator.gd`, `scripts/ui/game_world.gd`, `scripts/ui/city_map.gd`
- Tests: `tests/smoke/city_layout_generator_test.gd`, `tests/smoke/data_invariants_test.gd`, `tests/smoke/smoke_test.gd`
