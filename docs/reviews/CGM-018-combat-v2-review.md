# Review Report — CGM-018 Combat v2

```text
Task: CGM-018 objective and force-policy combat v2.
Files reviewed: combat data, scenario/arena factories, v1/v2 simulation dispatcher, balance lab/CLI, CombatManager, crime/investigation/economy/reputation integration, save schema, CombatOverlay drag controls, smoke suites, ADR/contracts/architecture/GDD/regression docs, and all CGM-018 packets.
Scene paths reviewed: res://scenes/ui/combat_overlay.tscn; res://scenes/tools/combat_balance_cli.tscn; res://tests/smoke/combat_simulation_test.tscn; res://tests/smoke/combat_lifecycle_test.tscn; res://tests/smoke/combat_compatibility_test.tscn; res://tests/smoke/combat_balance_test.tscn.
Contracts checked: simulation-version dispatch; set_plan tactic/placement/force inputs; qualitative copy-only forecast; objective result semantics; exactly-once campaign application; crime/investigation completion; existing combat signals; recent replay behavior.
State transitions checked: AWAITING_ORDER -> SIMULATED -> APPLIED -> PRESENTED; crime ACTIVE/DETECTED -> IN_PROGRESS -> RESOLVED/ESCAPED; squad EN_ROUTE -> IN_COMBAT -> IDLE or resumed PATROL; investigation OPERATION -> RESOLVED/FAILED.
Save compatibility checked: schema 1.3 missing-key defaults; pending/recent v1 round-trip; pending/recent v2 round-trip; stored replay reuse without recalculation; enum additions appended; legacy equipment profile inference.
Invariant checks: deterministic snapshot+seed results; six valid 14x8 arenas; four objective types; in-bounds movement/LOS/collision; all force policies selectable; no manager access from pure systems; forecast does not mutate encounter state; responsive combat surface at 1024x576, 1280x720, and 1920x1080.
Findings: fixed physical-vs-logical viewport comparison in responsive smoke; added a compact combat layout; updated patrol intercept smoke for the new RESOLVED/ESCAPED terminal contract; renamed the pure balance metric from misleading guard_deaths to guards_downed. No blocking code findings remain in author review.
Residual risks: balance values still require manual playtesting and release-scale seed batches; desktop/web visual readability and drag feel need human review; independent GitHub approval remains required before core merge. Godot MCP editor transport was unavailable, so parser/runtime verification used Godot 4.6.1 console smoke instead.
Follow-up work: run the optional 1000-seed-per-scenario balance report for tuning, capture desktop/web UI evidence, and obtain independent reviewer approval after rebasing on merged prerequisites.
```
