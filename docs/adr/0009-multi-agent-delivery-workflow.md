# ADR 0009: Multi-agent delivery workflow

## Status

Accepted

## Context

Parallel work on shared Godot state, scenes, and save data can create silent integration regressions.

## Decision

Use one Issue, packet, task branch, worktree, and owner per change. `master` is the only permanent branch and accepts squash merges only. Core autoloads, save/load, `game_world`, contracts, CI, and canonical city layouts are coordinator-owned. Pull requests must include the coordination packet and pass the Agent Coordination, policy, idiom, and smoke checks.

## Consequences

Authors can work independently when their owned files do not overlap. Changes to shared contracts or save schema require explicit review and a save-aware packet. The quality gate runs checks for the whole branch range and smoke suites use isolated save scopes and logs. Test-only saves use a unique absolute root at `<project>/.test-runs/<run-id>/<suite>/saves/`, which is ignored by Git; production saves continue to use `user://saves/`.
