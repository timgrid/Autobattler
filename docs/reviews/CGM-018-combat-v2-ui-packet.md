# UI Packet — CGM-018 Combat v2

Feature: Objective-driven combat preparation and hybrid-token replay.

User goal: Understand the mission, compare qualitative risks, deploy the squad, choose approach and force, then read what happened without issuing mid-combat orders.

Scene: Existing `scenes/ui/combat_overlay.tscn` with dynamic controls owned by `scripts/ui/combat_overlay.gd`.

Visible states: objective/intel, terrain, roster/profile stats, qualitative forecast, valid deployment, replay actions, and result consequences.

Data sources: Encounter/result IDs resolved through `CombatManager`; immutable snapshot/action log; live guard name fallback only for planning labels.

User actions: drag guard token to grid or select guard and cell; keyboard guards `1–6`, arrow placement, Enter start; choose tactic/force; replay x1/x2/x4/restart/skip/close.

Empty/loading/error states: stale ID closes safely; invalid placement keeps planning actionable; unavailable forecast explains itself; mandatory unresolved combat cannot close; v1 replay uses compatible action handling.

Touched files: combat overlay, drag token/drop cell scripts, lifecycle/UI regression docs.

Acceptance criteria: no percentages in forecast; all force options available; drag and non-drag paths equivalent; terrain/objective readable; v1/v2 replay presentation cannot mutate campaign state.

Verification required: lifecycle smoke plus manual desktop 1024×576, 1280×720, and 1920×1080 review.

Regression risks: small-height crowding, synchronous forecast latency, keyboard focus conflicts, replay token overlap, stale encounter after load.
