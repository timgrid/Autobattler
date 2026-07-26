# CGM-015 Map-first UI Shell v2 — review report

Task: Replace the permanent administration panel with a map-first shell, contextual drawer, full-screen management, and transient UI lifecycle.

Files reviewed: `scenes/main/game_world.tscn`, `scenes/ui/hud.tscn`, map-first HUD and flow scripts, map/management/route/tooltip/day-report UI, shared theme, smoke suites, and UI contracts.

Scene paths reviewed: `GameWorld/HUD`, `GameWorld/CityMap`, `GameWorld/CityMap/RouteEditor`, `GameWorld/ManagementPanel`, `GameWorld/DayReport`, `GameWorld/DilemmaPopup`, and `GameWorld/ModalHost`.

Contracts checked:

- `CityMap` selection remains local and carries only kind plus ID.
- HUD selection and level-up queues retain IDs, not gameplay resource references.
- `ManagementPanel` exposes the `ManagementScreen` open/close contract.
- Management handoff carries explicit entity kind plus ID; colliding guard/squad IDs open the correct detail.
- Map-layer visibility is presentation-only and does not mutate manager state.
- `RouteEditor` retains explicit lifecycle and waypoint APIs.
- Save schema remains `1.1`; UI state is transient.

State transitions checked:

- Map, management, route-edit, modal, dilemma, and level-up presentation ordering.
- Pause preservation for time-owning blockers and manager-owned dilemma pause.
- Load and new campaign clear temporary UI and end in paused map planning.

Save compatibility checked: existing save/load, legacy compatibility, topology migration, and UI rehydration suites pass without schema changes.

Invariant checks:

- Four responsive viewport sizes pass layout checks.
- Seven map selection types open and clear a context drawer by ID.
- Guard assignment supports create-and-assign, transfer, reserve, rejection feedback, and context restoration.
- Deployable squads can be dropped onto crimes, investigations, and patrol routes with manager-side revalidation.
- District/building/guard/squad/route cards expose their immediate context actions without retaining runtime Resources.
- All eleven management subtabs render.
- Management master-detail expands when the inspector is closed; roster search/filter/sort controls render and preserve their local state.
- Semantic crime/investigation/squad/route/label layers affect existing visuals and yield to route editing.
- Keyboard and destructive-action confirmation smoke covers `Esc`, `Space`, `M`, `Ctrl+S`, `F1`, overwrite, and load confirmation.
- Notification toasts are bounded and ignore mouse input.

Findings: no blocking defect found by the automated suite. The full smoke runner, including the deterministic 30-day campaign, passed in 93 seconds on Godot 4.6.1.

Residual risks:

- Desktop screenshot capture and visual review at the target viewport still require an interactive Godot editor session; headless tests validate geometry and state only.

Follow-up work: capture the three reference frames during desktop QA before release packaging.
