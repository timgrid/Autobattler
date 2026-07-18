# ADR 0011: Normalize at-grade road intersections into graph semantics

## Status
Accepted

## Context

The city generator already drew roads that could cross geometrically, but the navigation graph only joined roads when their polylines shared an authored point. A visible X or T therefore could be disconnected for patrols and dispatches. Adding graph nodes also changes generated node IDs, so existing saved routes and squad travel need an explicit compatibility rule.

## Decision

Normalize road topology after bridge classification and before graph construction.

- Every non-collinear at-grade segment intersection, including endpoint-on-segment contact, becomes one shared graph node and splits both polylines.
- A segment marked `is_bridge` never gains a new interior road-to-road connection. Existing authored endpoints remain valid ramps/joins.
- Nodes expose stable `IntersectionKind` semantics: `END`, `STRAIGHT`, `BEND`, `T_JUNCTION`, `CROSSROAD`, and `MULTIWAY`.
- The generator version is bumped with each topology-changing layout release. Saves persist a layout identity; a mismatch rebuilds routes and travel from stored world positions onto the current graph.
- F3 displays intersection labels for engineering/debug use only. This decision does not add traffic simulation, turn penalties, combat effects, or permanent player UI.

## Alternatives Considered

- Keep only explicit authored joins: simpler, but leaves visually connected roads unusable.
- Infer connectivity at query time: avoids regenerated resources, but duplicates geometry work and leaves route IDs unstable.
- Connect bridges at every visual crossing: incorrect for grade-separated roads and water crossings.

## Consequences

- `road_nodes` and `road_edges` remain the single movement source of truth and now represent at-grade crossings faithfully.
- Canonical layouts must be regenerated after topology-version updates.
- Legacy save migration may snap an in-flight squad to the nearest valid current node; assignment and target ownership are retained whenever a valid path exists.
- Generator and save smoke tests must cover X/T topology, bridge separation, and v21-to-current migration.

## Related Artifacts

- Docs: `docs/contracts.md`, `docs/architecture_overview.md`, `docs/regression_checklist.md`
- Scripts: `scripts/utils/city_road_topology.gd`, `scripts/systems/city_layout_generator.gd`, `scripts/autoloads/save_manager.gd`
- Tests: `tests/smoke/city_layout_generator_test.gd`, `tests/smoke/topology_save_migration_test.gd`
