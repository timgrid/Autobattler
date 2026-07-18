# Review Report: CGM-014 road intersection semantics

```text
Task:
  CGM-014 road intersection semantics
  Base: 8325177
  Reviewed head: 2a7f61d

Files reviewed:
  scripts/utils/city_road_topology.gd
  scripts/systems/city_layout_generator.gd
  scripts/data/city_road_node_data.gd
  scripts/utils/city_navigation.gd
  scripts/utils/city_layout_repository.gd
  scripts/autoloads/save_manager.gd
  scripts/managers/district_manager.gd
  scripts/managers/route_manager.gd
  scripts/managers/squad_manager.gd
  scripts/managers/investigation_manager.gd
  scripts/ui/city_map.gd
  generated/city_layouts/default_city_layout.tres
  tests/smoke/city_layout_generator_test.gd
  tests/smoke/topology_save_migration_test.gd
  tests/fixtures/saves/legacy_v21_graph_topology.json

Scene paths reviewed:
  CityMap/Districts/DebugOverlay (runtime-created debug markers only)
  No authored scene tree or autoload registration changed.

Contracts checked:
  Navigation graph remains the movement source of truth.
  At-grade non-collinear X and endpoint-on-segment T contacts become shared graph nodes.
  Bridge-marked segments gain no new interior connections.
  Layout identity mismatch rebuilds graph-backed route and squad travel state before UI rehydration.
  IntersectionKind is gameplay-neutral except for route simplification and F3 diagnostics.

State transitions checked:
  EN_ROUTE crime and investigation squads are re-snapped to the current graph and retain a valid target when possible.
  Invalid migrated travel releases incident ownership and restores a resumable patrol, otherwise normalizes the squad to IDLE.
  Orphan crime and investigation squad IDs are cleared after reconciliation.

Save compatibility checked:
  v21 fixture uses stale graph IDs and lacks the new layout identity.
  Migration reconstructs route and travel graph IDs from saved positions, preserves route metadata and incident ownership,
  then remains stable after save/reload at schema v1.1.
  Existing same-layout saves retain their serialized graph state when valid.

Invariant checks:
  Synthetic X and T crossings have shared nodes and expected degree semantics.
  Bridge-over-road crossings remain disconnected.
  Normalization avoids duplicate points and zero-length graph edges.
  Canonical layout is regenerated at generator version 22.

Findings:
  No blocking or high-severity findings.

Residual risks:
  A migration rebuilds an in-flight path from the nearest current node and resets travel progress; it cannot preserve an
  obsolete node-by-node route after a topology release.
  The current bridge flag applies to a whole authored road record. Per-segment elevation is deferred until the layout
  format can express it.
  F3 labels reuse the existing marker overlay and may visually stack with other debug labels at a dense node.

Follow-up work:
  Consider per-segment elevation metadata if mixed bridge/ground roads are introduced.
  Consider a player-facing junction interaction only after traffic, turn costs, or other gameplay needs exist.

Verification:
  .\scripts\ci\run_quality_gate.ps1 -Range 8325177..2a7f61d
  Result: PASS (workflow, policy, idioms, smoke suites, generator, topology migration,
  UI load rehydration, and deterministic 30-day campaign).
```
