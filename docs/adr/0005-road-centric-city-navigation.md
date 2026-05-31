# ADR 0005: Adopt road-centric city navigation

## Status
Accepted

## Context
The project moved from a mostly decorative city map to a gameplay-relevant city simulation. Free waypoint travel let squads patrol, investigate, and respond by cutting through buildings and district interiors, which broke the logistics fantasy and made the generated road network meaningless.

The city generator already produced district geometry and visible roads, but movement logic still treated routes as abstract point sequences rather than street-constrained paths.

## Decision
Adopt road-centric navigation as the movement source of truth.

This means:
- `CityLayoutData` must expose a road graph through `road_nodes` and `road_edges`
- patrol routes must be graph-backed through `node_ids`
- squad dispatch, investigation travel, crime response, and patrol pursuit must move along the road graph
- district polygons remain authoritative for identity, balancing, and UI, but not for free-form movement

World positions may still be used for display and target selection, but runtime travel and ETA logic must resolve through the nearest valid road nodes.

## Alternatives Considered
- Keep free waypoint movement:
  Simpler, but it made guards ignore the generated city structure.
- Make districts fully authoritative for movement:
  Easier for area-based simulation, but too weak for believable patrol and response logistics.
- Rebuild the city generator around pure road growth first:
  Attractive long term, but too large a rewrite for the current project stage.

## Consequences
- The road graph is now part of the core architecture, not just render geometry.
- Route creation, dispatch logic, and patrol simulation must stay graph-valid.
- New movement-related features should default to road-based travel unless there is a strong reason not to.
- Smoke tests must keep checking graph validity, route validity, and dispatch behavior.

## Related Artifacts
- Docs: `docs/architecture_overview.md`, `docs/contracts.md`, `docs/regression_checklist.md`
- Scripts: `scripts/systems/city_layout_generator.gd`, `scripts/utils/city_navigation.gd`, `scripts/managers/squad_manager.gd`, `scripts/managers/crime_manager.gd`, `scripts/managers/investigation_manager.gd`
- Tests: `tests/smoke/city_layout_generator_test.gd`, `tests/smoke/systems_smoke_test.gd`, `tests/smoke/smoke_test.gd`
