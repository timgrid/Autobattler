# UI Packet — CGM-016 Tactical Combat Overlay

Feature: Tactical preparation and deterministic replay for important combat.

User goal: Inspect available intelligence, position guards, choose a squad tactic, then understand the simulated outcome without manually issuing every attack.

Scene: `scenes/ui/combat_overlay.tscn`, instanced by `scenes/main/game_world.tscn`.

Visible states: mandatory deployment; low/medium/high intel; ready/error feedback; replay running/paused-by-end; result summary; recent replay.

Data sources: encounter IDs resolved through `CombatManager`; immutable arena/snapshot/action-log data. The overlay owns presentation cursor/speed only.

User actions: select a guard token; place/swap it on valid cells; choose assault/balanced/cautious tactic; start; replay at x1/x2/x4; restart; skip to result; close a resolved/recent replay.

Empty/loading/error states: missing/stale encounter closes safely; invalid plan stays actionable with feedback; unresolved mandatory combat cannot close; absent portrait art falls back to initial-based tokens.

Touched files: combat overlay scene/script, game world instance, EventBus combat signals, map-first HUD blocker/urgent rail/squad report integration.

Acceptance criteria:

- Grid always has 112 bounded cells and reflects immutable arena blockers.
- Placement carries IDs/cells only and is manager-revalidated.
- Intel changes information visibility, not authoritative combat state.
- UIFlow preserves the prior pause state and blocks day controls during mandatory combat.
- Replay controls cannot mutate or apply campaign consequences.

Verification required: combat lifecycle smoke, scene boot, UIFlow regression, manual desktop placement/replay check at 1280×720.

Regression risks: modal precedence, unresolved overlay dismissal, small-viewport readability, stale encounter ID after load/new campaign.
