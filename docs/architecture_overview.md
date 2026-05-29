# Architecture Overview

## Runtime Entry
`project.godot` boots `scenes/main/game_world.tscn`. The `GameWorld` scene script creates the main simulation systems, while global managers are provided through autoloads.

## Core Layers
- `scripts/autoloads/`: global services such as `GameManager`, `TimeManager`, `SaveManager`, and `EventBus`.
- `scripts/managers/`: mutable game state for guards, routes, crimes, factions, districts, buildings, stories, and related domains.
- `scripts/systems/`: deterministic gameplay logic such as combat, crime generation, patrol simulation, fatigue, morale, and training.
- `scripts/ui/`: scene scripts for `GameWorld`, `HUD`, `CityMap`, route editing, reports, and popups.
- `scripts/data/`: serializable data containers used by managers and systems.

## Data Flow
The typical flow is:
1. UI triggers an action or emits through `EventBus`.
2. A manager updates owned state.
3. A system performs calculations on data objects.
4. UI refreshes from manager state or emitted events.

Keep managers authoritative. Systems should not become hidden state stores.

## Persistence
`SaveManager` serializes the main manager state into JSON under `user://saves/`. Save changes should preserve compatibility for missing keys and default values.

## Testing Boundary
Smoke tests should assert invariants at the manager/autoload boundary: game boot, default districts, generated guards, patrol routes, crimes, and save/load roundtrips.

## Decision Memory
Use `docs/adr/` for architectural decisions that explain why the system is shaped this way. Overview docs describe the structure; ADRs explain the intent and tradeoffs behind major choices.
