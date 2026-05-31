# ADR 0008: Use road-graph patrol, dispatch, and pursuit flow

## Status
Accepted

## Context
After moving city navigation onto a road graph, there was still a separate question: how should squads behave at runtime once a patrol, investigation, or crime response starts?

Without an explicit decision, patrols risked becoming a mix of graph-based and instant-resolution behaviors:
- patrols could move on roads, but crimes might still resolve immediately
- dispatch could exist for some systems but not others
- pursuit and return-to-patrol behavior could drift across managers

The project needed one consistent runtime flow for patrol duty, crime response, investigation travel, and short intercept pursuits.

## Decision
Adopt a unified road-graph runtime flow for squad movement.

This means:
- patrol routes are graph-backed and are the source of truth for patrol movement
- investigation assignment starts with explicit travel and only enters on-site work after arrival
- manual crime response starts with explicit travel and resolves only on arrival
- patrol-detected crimes use a short pursuit path on the same road graph
- patrol squads resume their patrol assignment after a successful intercept flow when appropriate

Squad runtime status must reflect movement explicitly:
- `IDLE` when available
- `EN_ROUTE` while travelling or pursuing on the graph
- `ON_DUTY` only when actively patrolling or working on-site

## Alternatives Considered
- Keep instant crime resolution after detection:
  Simpler, but inconsistent with the rest of the logistics model.
- Use graph travel only for long dispatch and keep patrol intercepts instant:
  Better than fully instant flow, but still creates a split mental model.
- Model fully continuous tactical chase simulation:
  Richer, but too heavy for the current management-sim scope.

## Consequences
- Runtime squad flow is now consistent across patrol, investigation, crime response, and pursuit.
- Managers must preserve travel state and assignment intent when a squad leaves and returns to patrol.
- UI should expose `EN_ROUTE` and not imply that a squad is simultaneously patrolling and resolving an incident.
- Smoke tests should keep checking investigation dispatch, crime dispatch, pursuit, and return-to-patrol behavior.

## Related Artifacts
- Docs: `docs/architecture_overview.md`, `docs/contracts.md`, `docs/regression_checklist.md`
- Scripts: `scripts/managers/squad_manager.gd`, `scripts/managers/crime_manager.gd`, `scripts/managers/investigation_manager.gd`, `scripts/ui/game_world.gd`
- Tests: `tests/smoke/systems_smoke_test.gd`, `tests/smoke/smoke_test.gd`
