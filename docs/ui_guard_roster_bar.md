# Guard Roster Bar

## Purpose
`GuardRosterBar` is the bottom guard strip used for fast guard awareness and selection on the city map. It follows the current direction of keeping the roster visible while the player works on routes, incidents, and district-level decisions.

The bar is a lightweight runtime UI layer, not a replacement for `ManagementPanel`. It exposes quick status and opens the existing guard detail panel when a guard card is clicked.

## Scene Integration
- Scene node: `GameWorld/GuardRosterBar`
- Script: `res://scripts/ui/guard_roster_bar.gd`
- Layer: `CanvasLayer` layer `2`, above the HUD layer and below modal-style interactions.
- Layout: anchored to the bottom center/right area, leaving the event log on the left and the management sidebar on the right unobstructed.

## Data Sources
- `GuardManager.get_alive_guards()` is the roster source.
- `GuardData` provides name, level, HP, morale, fatigue, background, status, and `squad_id`.
- `SquadManager` remains authoritative for membership. The roster only reads assignment state.

## Refresh Triggers
The bar refreshes from `EventBus` on guard lifecycle and squad activity signals:
- `guard_hired`
- `guard_fired`
- `guard_died`
- `guard_injured`
- `guard_leveled_up`
- `squad_formed`
- `squad_disbanded`
- `squad_dispatched`
- `squad_returned`

Squad member add/remove currently has no domain event, so `ManagementPanel` calls `GuardRosterBar.refresh_roster()` after successful local squad membership edits.

## Interaction Contract
- Left click on a guard card selects it in the roster.
- Selection opens `ManagementPanel.show_guard_detail_from_roster(guard_id)`.
- The management panel switches to the guard list tab if needed, then opens the existing guard detail UI.
- Roster cards show only compact operational state; detailed actions stay in `ManagementPanel`.

## Current Visual Grammar
- Portraits are placeholder cards based on guard initials and background color.
- Card border color reflects guard status.
- Three compact meters represent HP, morale, and inverse fatigue.
- Squad assignment is shown as `#<squad_id>` or `--`.

## Known V1 Limits
- No drag-and-drop assignment from the roster yet.
- No real portrait assets yet; the current implementation uses initials.
- Squad member add/remove should eventually emit a dedicated domain/UI signal instead of using a direct panel-to-roster refresh hook.
- The roster is designed for the current small guard count. Larger rosters may need grouping, filtering, or horizontal pagination.
