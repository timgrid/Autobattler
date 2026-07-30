# Save Packet — CGM-016 Deterministic Tactical Combat

Feature: Persist mandatory pending combat and bounded recent replays without duplicate campaign effects.

Save schema fields touched: version `1.2`; root `combat` dictionary with `next_id`, `encounters`, and `recent_ids`; squad `combat_tactic` and `combat_placements`.

Backward compatibility plan: all new fields are optional. Saves from schema 1.1 or older deserialize with no combat encounters, balanced tactic, and empty remembered placement.

Missing-key defaults: `combat = {}`, `next_id = 1`, empty encounters/recent IDs, balanced squad tactic, empty placement map.

Migration or normalization rules:

- Restore combat after crimes/investigations and before squad reconciliation.
- Keep only valid pending encounters and at most five valid recent encounter IDs.
- Remove a pending encounter whose source or squad ownership is missing.
- Restore a valid pending squad to `IN_COMBAT`; normalize an orphan `IN_COMBAT` squad through `SquadManager`.
- Applied/presented encounters remain replay-only and never apply effects during deserialization.

Touched files: `save_manager.gd`, `combat_manager.gd`, `combat_encounter.gd`, `combat_result.gd`, `squad_data.gd`, `squad_manager.gd`, lifecycle and legacy save smoke tests.

Acceptance criteria: pending snapshot/seed/plan/source round-trip; resolved effects remain exactly once after reload; missing combat data is safe; production and test save roots remain isolated.

Verification required: combat lifecycle smoke, save/load smoke, legacy fixture smoke, deterministic 30-day campaign, full quality gate.

Regression risks: deserialization order, orphan source IDs, duplicate reward/application, stale `IN_COMBAT` squad state, excessive replay save size.
