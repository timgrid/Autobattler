# Repository Idioms

This file defines the coding and design idioms that LLMs should follow instead of introducing their own style.

## Goal
Preserve the repository's existing Godot and GDScript style so new patches look native to the project and do not add unnecessary architectural drift.

## GDScript Idioms
- Keep `snake_case` for files, variables, methods, and most local identifiers.
- Use `PascalCase` only for scene/class concepts and `class_name` declarations.
- Match surrounding indentation exactly. Most scripts in this repository use tabs.
- Prefer explicit types where nearby code already uses them.
- Use early returns and small helper methods instead of deeply nested control flow when the surrounding file already follows that pattern.
- Do not rewrite working code just to modernize style unless the task explicitly includes refactoring.

## Godot Idioms
- Keep scene-bound logic in the scene script or adjacent UI script instead of moving it into unrelated managers.
- Treat autoloads as coordination and persistence services, not catch-all business-logic containers.
- Prefer `Resource`-style data objects in `scripts/data/` for serializable gameplay state.
- When helper classes extend `Node`, free them or attach them to the tree intentionally; do not leave orphan nodes in tests or tools.
- Preserve stable node paths and signal wiring unless the task explicitly changes scene structure.

## Repository Idioms
- `scripts/managers/` own mutable domain state.
- `scripts/systems/` perform calculations and simulation work.
- `scripts/ui/` handle presentation and input, not hidden state ownership.
- `scripts/data/` hold serialized or resource-like state structures.
- Save/load code must remain defensive for missing keys and default values.
- Core API-facing changes should be mirrored in `docs/contracts.md` or explicitly marked as `Contract drift: none`.

## Anti-Idioms
- Do not introduce a new folder convention when an existing layer already fits.
- Do not move logic across layers just because another style would be cleaner in isolation.
- Do not replace the repository's commit, packet, or review conventions with generic ones.
- Do not add broad framework-like abstractions around simple Godot code without a real architectural need.
- Do not mix content staging, runtime data, and save schema changes in one unfocused patch.

## How LLMs Should Apply This
Before editing:
1. Read the touched file and at least one nearby file in the same layer.
2. Copy existing naming, typing, indentation, and control-flow style.
3. Check `docs/architecture_overview.md`, `docs/contracts.md`, and this file if the change touches core code.

During editing:
1. Prefer the smallest patch that matches local style.
2. Reuse existing patterns before inventing new helpers or abstractions.
3. Keep scene, system, manager, and data responsibilities aligned with the repository layers.

After editing:
1. Review the diff for style drift, layer drift, and unnecessary abstraction.
2. Treat a patch as suspicious if it looks more like a new personal style than the surrounding repository.
