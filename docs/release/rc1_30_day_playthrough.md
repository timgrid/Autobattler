# RC1 Desktop 30-Day Playthrough

## Status

Pending manual desktop execution. The automated `campaign_30_day_test` is required evidence, but it does not replace this record.

## Run Metadata

| Field | Record |
|---|---|
| Commit SHA | |
| Tester | |
| Date | |
| OS | Windows desktop |
| Godot | 4.6.1 |
| Seed | 300315 |
| Save slot | |

## Required Flow

1. Start a new campaign and confirm planning is paused.
2. Across days 1–15, use a patrol, a manual crime response, an investigation dispatch, roster selection, ManagementPanel tabs, day reports, and at least one random or story dilemma.
3. On day 15 save a planning state that contains a route, an active crime, an active investigation, and at least one squad travelling on the graph.
4. Deliberately change runtime state, load that save from the HUD, and confirm day/hour, counts, graph route, travel identifiers, UI state, and paused planning return without duplicates.
5. Continue through day 30. Verify patrol interception returns the squad to patrol and each day report can continue to planning.

## Daily Record

Mark each day `PASS`, `FAIL`, or `N/A`; link any defect issue and give it a severity.

| Day | Planning / patrol | Crime or investigation | UI / report / dilemma | Result / issue |
|---:|---|---|---|---|
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |
| 4 | | | | |
| 5 | | | | |
| 6 | | | | |
| 7 | | | | |
| 8 | | | | |
| 9 | | | | |
| 10 | | | | |
| 11 | | | | |
| 12 | | | | |
| 13 | | | | |
| 14 | | | | |
| 15 | Save checkpoint | Load-and-restore check | HUD/map/panel refresh | |
| 16 | | | | |
| 17 | | | | |
| 18 | | | | |
| 19 | | | | |
| 20 | | | | |
| 21 | | | | |
| 22 | | | | |
| 23 | | | | |
| 24 | | | | |
| 25 | | | | |
| 26 | | | | |
| 27 | | | | |
| 28 | | | | |
| 29 | | | | |
| 30 | Final invariants | Final day report | Return to planning | |

## Acceptance

- No blocker or high-severity defect remains open.
- Day-15 load restores the campaign without duplicate bootstrap or stale dilemma UI.
- Every mandatory flow above is recorded as `PASS`.
- Attach screenshots or recordings for UI defects and link each resulting GitHub issue.
