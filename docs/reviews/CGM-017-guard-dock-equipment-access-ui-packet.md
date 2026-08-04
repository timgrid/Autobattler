# UI Packet — CGM-017 Guard Dock Equipment Access

Feature: Direct equipment access from guard portrait cards in the map-first bottom dock.

User goal: Open the selected guard's equipment without leaving the map to search for the same guard in management.

Scene: `scenes/main/game_world.tscn`, `scenes/ui/hud.tscn`.

Visible states: guard dock card at rest, selected guard context drawer, and full-screen management equipment detail.

Data sources: `GuardManager` resolves the guard by ID; `ManagementPanel.open(&"equipment", guard_id, &"guard")` resolves the current equipment view.

User actions: click a guard card to open context; click the focusable `ЭКИП.` quick action to open that guard's equipment; drag the remaining card surface to assign the guard to a squad.

Empty/loading/error states: stale guard IDs are ignored before opening management; no loading state is required for local manager data.

Touched files: `scripts/ui/map_first_hud.gd`, `tests/smoke/map_first_selection_test.gd`, `docs/contracts.md`, and `docs/regression_checklist.md`.

Acceptance criteria: every live guard card exposes the equipment action; the action opens category `Казармы`, subtab `Экипировка`, and the chosen guard's detail; ordinary card selection and assignment drag remain available.

Verification required: map-first selection smoke, full smoke runner, idiom validation, LLM policy validation, and desktop pointer/keyboard visual QA.

Regression risks: the compact card is wider by 20 pixels, so unusually small viewports may show fewer cards before horizontal scrolling; the existing dock scroll controls remain the overflow path.
