# Repository Guidelines

## Project Structure & Module Organization
`project.godot` is the entry point for the Godot 4.6 project. Runtime scenes live in `scenes/` (`scenes/main/game_world.tscn`, `scenes/ui/`, `scenes/map/`). Gameplay code is in `scripts/`, split by responsibility: `autoloads/` for global singletons, `managers/` for domain controllers, `systems/` for simulation logic, `ui/` for scene scripts, `data/` for resource-style classes, and `utils/` for shared constants. Art assets live in `assets/`, design notes and audits in `docs/`, and the editor plugin in `addons/godot_mcp/`.
Architecture decision records live in `docs/adr/`; use them for long-lived "why this exists" decisions, not just implementation notes.

## Build, Test, and Development Commands
Open the project in Godot 4.6.1 and use the editor for normal iteration.

- `Godot_v4.6.1-stable_win64.exe --path D:\Programms\Max\GODOT\Autobattler`
  Opens the project with the pinned engine version.
- `Godot_v4.6.1-stable_win64.exe --path D:\Programms\Max\GODOT\Autobattler --editor`
  Opens directly into the editor.
- `Godot_v4.6.1-stable_win64.exe --path D:\Programms\Max\GODOT\Autobattler --headless --quit`
  Fast import/syntax smoke check in CI-style workflows.
- `.\tests\smoke\run_smoke_tests.ps1`
  Runs the headless boot check and the save/load smoke suite in `tests/smoke/`.

If Godot MCP is available, use `validate_script`, `read_scene`, and `get_errors` before submitting changes.

## Coding Style & Naming Conventions
Use UTF-8 source files and keep GDScript idiomatic. Follow the existing layout: `snake_case` for files, variables, and functions; `PascalCase` for scene/class concepts; one primary responsibility per script. Match surrounding indentation exactly, since the repo does not enforce it via `.editorconfig`; most GDScript files use tabs. Prefer explicit types where the codebase already does so, and avoid renaming autoload singletons without updating `project.godot`.
LLMs and contributors should also follow [docs/idioms.md](D:/Programms/Max/GODOT/Autobattler/docs/idioms.md:1) to avoid introducing a new personal style or cross-layer abstractions that do not fit the repository.

## Testing Guidelines
The repository now includes a minimal automated smoke suite under `tests/smoke/`. Run it before merging gameplay, save/load, or scene-structure changes. After editing gameplay code, validate changed scripts, review the Godot output for warnings, and run the main scene plus `.\tests\smoke\run_smoke_tests.ps1`. Name future test scenes/scripts after the feature they cover, for example `combat_resolver_test.gd`.
Also run `.\scripts\ci\validate_llm_workflow.ps1` when changing workflow docs, templates, PR process, or generated-content rules. Run `.\scripts\ci\validate_llm_policy.ps1` to classify changed paths and confirm the right packet/review policy before opening a PR. Run `.\scripts\ci\validate_idioms.ps1` to catch idiom drift, anti-patterns, and forbidden cross-layer access in changed files.

## Commit & Pull Request Guidelines
Use `Conventional Commits` for new history: `<type>[optional scope]: <description>`. Allowed types are `feat`, `fix`, `refactor`, `docs`, `test`, `chore`, and `perf`. Keep the subject imperative, lowercase, and without trailing punctuation, for example `fix(save): restore investigation decisions safely`. When useful, add short `Why`, `What`, `Verification`, and `Risks` sections in the body. Run `.\scripts\git\install_git_conventions.ps1` to enable the local commit template and hook validator. The repository also enforces commit-subject validation for new commits in GitHub Actions through `scripts/git/validate_commit_messages.ps1`. PRs should include: what changed, impacted scenes/scripts, manual test steps, and screenshots or GIFs for UI work. Link related design docs or issues when the change affects core systems.
Choose the task template that matches the work in `docs/templates/`, and include a review report for non-trivial changes. Scene work should use a scene packet, UI work should use a UI packet, save work should use a save packet, and generated content should go through `content/generated/` plus a content packet.
If core API-facing files change, either update `docs/contracts.md` or state `Contract drift: none` in the PR notes.

## Configuration Tips
Do not commit `.godot/` cache contents. Keep `addons/godot_mcp/` enabled in `project.godot` if your workflow depends on MCP-driven scene or script edits.
