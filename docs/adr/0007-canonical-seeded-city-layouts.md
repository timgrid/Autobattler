# ADR 0007: Use canonical seeded city layouts with presets

## Status
Accepted

## Context
The project needed procedural cities to be both reproducible and editable. Pure runtime regeneration would make testing and debugging harder, while fully hand-authored map data would discard the benefits of procedural variation.

At the same time, one generator mode was not enough: the game needed recognizable city archetypes such as port-heavy, temple-civic, or market-town variants without forking the whole generator.

## Decision
Use seeded generator output as a canonical saved resource.

This means:
- city generation is deterministic by seed
- accepted layout output is saved as a canonical resource under `generated/city_layouts/`
- runtime loads the canonical layout rather than treating generation as ephemeral
- generator settings support named presets such as:
  - `compact_port_city`
  - `walled_market_town`
  - `temple_civic_city`
  - `slum_heavy_river_city`

The canonical layout remains the source of truth until explicitly regenerated and saved again.

## Alternatives Considered
- Regenerate the city every boot:
  Too unstable for debugging, save/load expectations, and test determinism.
- Store only a seed and rebuild the layout on demand:
  More compact, but weaker for accepted/manual tuning and version compatibility.
- Hand-author a single city scene:
  Stable, but it would abandon the procedural direction of the project.

## Consequences
- Generated city data becomes part of repository state and should be treated like real content.
- Generator versioning matters, because old saved layouts may become incompatible with new graph or access semantics.
- Presets can change morphology significantly without rewriting runtime systems.
- Smoke tests should keep checking deterministic generation, preset persistence, and canonical layout validity.

## Related Artifacts
- Docs: `docs/architecture_overview.md`, `docs/regression_checklist.md`
- Scripts: `scripts/systems/city_layout_generator.gd`, `scripts/utils/city_layout_repository.gd`, `scripts/tools/city_layout_generator_tool.gd`, `scripts/tools/city_layout_preview.gd`
- Tests: `tests/smoke/city_layout_generator_test.gd`, `tests/smoke/smoke_test.gd`
