# ADR 0010: Persist active training as explicit session state

## Status

Accepted

## Context

`GuardData.status == TRAINING` marks a guard as unavailable, but does not contain the target skill or remaining training hours. Saving only the guard data therefore cannot resume an interrupted eight-hour session and can leave a loaded guard permanently unavailable.

## Decision

`TrainingSystem` owns serialization of active sessions as an optional `training.slots` array. Each slot stores `guard_id`, `skill`, and `hours_remaining`, avoiding JSON dictionary-key conversion for guard IDs.

On load, a valid slot is authoritative for the guard's `TRAINING` status. Before slots are restored, existing `TRAINING` statuses are normalized to `HEALTHY`; this makes old saves with no `training` block and malformed or orphaned slots recover safely. A fresh campaign clears training through the same deserialization boundary.

## Alternatives Considered

- Infer a session from `GuardData.status`:
  The target skill and remaining time are unavailable, so the session cannot be reconstructed deterministically.
- Put session fields directly on every `GuardData` instance:
  This duplicates system-owned transient state across unrelated guards and makes normalization less explicit.

## Consequences

- The additive `training` save field remains optional for backward compatibility.
- Save/load smoke coverage must verify an active session, completion after restore, legacy missing-data recovery, and a new-campaign reset.
- `TrainingSystem` has a documented persistence API alongside its hourly simulation API.

## Related Artifacts

- Contracts: `docs/contracts.md`
- Implementation: `scripts/systems/training_system.gd`, `scripts/autoloads/save_manager.gd`
- Tests: `tests/smoke/smoke_test.gd`
