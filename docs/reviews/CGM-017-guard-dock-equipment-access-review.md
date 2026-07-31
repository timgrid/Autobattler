# CGM-017 Guard Dock Equipment Access — review report

Task: Restore a discoverable equipment path from guard portraits in the map-first bottom dock.

Files reviewed: `scripts/ui/map_first_hud.gd`, `tests/smoke/map_first_selection_test.gd`, `docs/contracts.md`, and `docs/regression_checklist.md`.

Scene paths reviewed: `GameWorld/HUD/BottomDock` and `GameWorld/ManagementPanel` in `scenes/main/game_world.tscn` and `scenes/ui/hud.tscn`.

Contracts checked:

- Guard selection remains kind plus ID and opens the context drawer from the card body.
- Equipment handoff uses the explicit `equipment`, guard ID, and `guard` tuple.
- The portrait card remains the source of guard-assignment drag data.
- No runtime `GuardData` reference is retained by HUD state or drag payloads.

State transitions checked:

- Map guard dock to guard context.
- Map guard dock to management equipment detail.
- Management close returns to the preceding map flow and restores pause ownership.

Save compatibility checked: no serialized fields or save schema changed; the full save/load and compatibility smoke suites pass.

Invariant checks:

- A real generated `GuardCard_<id>` contains a focusable `EquipmentQuickAction`.
- Pressing the card body still selects the correct guard by ID and renders equipment slots in context.
- Pressing `EquipmentQuickAction` opens management category 1, subtab 1, with the detail overlay visible.
- Existing guard/squad drag, dock creation, recruitment, responsive layout, and 30-day campaign smoke suites remain green.

Findings: the initial test cast `ManagementPanel` to `Control`, but the scene node is a `CanvasLayer`; correcting the test type removed the false null result. No runtime blocker remains in the automated suite.

Residual risks: headless smoke validates hierarchy and state, not the final pixel balance or native pointer hit target; confirm the 44×16 quick action at the target desktop resolution during visual QA.

Follow-up work: if user testing finds the abbreviated label too small, replace it with the repository's equipment icon while preserving the same named action and ID-based contract.
