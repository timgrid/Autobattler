# Commit Message Pattern

This repository uses `Conventional Commits` as the default LLM-friendly
format:

```text
<type>[optional scope]: <description>
```

## Allowed Types
- `feat`
- `fix`
- `refactor`
- `docs`
- `test`
- `chore`
- `perf`

## Examples
- `feat(ui): add patrol briefing panel`
- `fix(save): restore investigation decisions safely`
- `test(ci): cover full-day report flow`
- `chore(workflow): fix godot executable detection`

## Rules
- Use imperative mood.
- Start the description in lowercase.
- Do not end the subject with a period.
- Keep the subject concise.

## Optional Body
When useful, add short sections:
- `Why`
- `What`
- `Verification`
- `Risks`

## Local Enforcement
Run:

```powershell
.\scripts\git\install_git_conventions.ps1
```

This configures:
- `commit.template = .gitmessage.txt`
- `core.hooksPath = .githooks`

The `commit-msg` hook rejects subjects that do not match the expected
pattern.

## CI Enforcement
New commit subjects are also validated in GitHub Actions by:

```powershell
.\scripts\git\validate_commit_messages.ps1
```

The CI check validates only the commits introduced by the current `push`
or `pull_request`, so older non-conforming history does not block the
repository from adopting the new format.
