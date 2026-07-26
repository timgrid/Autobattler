# UI Packet — CGM-015 Map-first UI Shell v2

Feature: Map-first UI Shell v2.

User goal: Keep the city map central, show urgent work and compact contextual actions without a permanent administration sidebar, and move detailed management into a dedicated full-screen screen.

Scene: `scenes/main/game_world.tscn`, `scenes/ui/hud.tscn`.

Visible states: map shell; compact rail; selected entity drawer; guards/squads dock; route edit toolbar; full-screen management; save/load dialog; confirmation modal; dilemma; level-up; day report.

Data sources: manager APIs plus local `CityMap` selection signals. HUD stores only entity kind/ID and guard IDs for deferred level-up presentation.

User actions: map selection and clear; semantic layer toggles; guard-to-squad and squad-to-order drag; direct district/building/equipment context actions; dock selection and recruitment; roster search/filter/sort; management sections; create/edit/undo/finish a route; pause/speed; save/load; `Esc`, `Space`, `M`, `Ctrl+S`, and `F1`.

Empty/loading/error states: urgent rail reports no events; dynamic lists render actionable empty-state text; unavailable dispatch options remain visible with reasons; all notification type `error` values are normalized to `danger` in the bounded session journal and non-blocking toast stack.

Touched files: map-first HUD scene/script, flow/modal components, CityMap, management lifecycle/controllers, route editor, tooltip/day report/dilemma presentation, theme/icons, contracts/ADR/checklists, and smoke suites.

Acceptance criteria: responsive shell at 1024×576 through 1920×1080; all seven entity selections and direct context actions; semantic map layers; both drag workflows; adaptive management master-detail and roster tools; 11 management subtabs; irreversible-action confirmation; transient UI cleanup after load/new campaign; keyboard/help workflow; manager/save compatibility.

Verification required: full `tests/smoke/run_smoke_tests.ps1`, UI layout/selection/keyboard/rehydration suites, idiom validation, policy classification, and interactive desktop screenshots for release QA.

Regression risks: headless tests cannot inspect final pixel output, so capture and review the three documented 1280×720 reference states in a desktop Godot session before release.
