# Save Packet — CGM-018 Combat v2

Feature: Persist Combat v2 while retaining actionable and replay-only Combat v1 data.

Save schema fields touched: version `1.3`; encounter `scenario_id`, `force_policy`, `objective_type`; v2 snapshot scenario/terrain/profile fields; v2 result objective/civilian/evidence/target/death/reputation fields; squad `combat_force_policy`; equipment `combat_profile_id`; crime status adds trailing `ESCAPED` enum value.

Backward compatibility plan: simulation v1 is frozen and version-dispatched. Existing schema-1.2 combat dictionaries remain structurally valid. Applied v1 encounters return their stored result/action log and never resimulate.

Missing-key defaults: proportional force, contain objective, `theft_arrest` scenario identity, empty v2 result counts, squad proportional policy, and one-time legacy weapon profile inference.

Migration or normalization rules: only versions 1 and 2 restore; all six current arena IDs are valid; malformed snapshots, unsupported versions, orphan sources/squads, or transient `SIMULATED` state are discarded; recent history stays bounded to five.

Touched files: `save_manager.gd`, combat encounter/result/manager, equipment/squad/crime data, compatibility/lifecycle tests.

Acceptance criteria: pending and recent v1/v2 round-trip, missing v2 keys remain safe, source/squad reconciliation stays ordered, and effects never duplicate after load.

Verification required: combat compatibility/lifecycle, legacy fixtures, save/load smoke, 30-day campaign, full quality gate.

Regression risks: enum numeric drift, v1 pending rejection, old equipment misclassification, duplicate rewards/reputation/equipment wear.
