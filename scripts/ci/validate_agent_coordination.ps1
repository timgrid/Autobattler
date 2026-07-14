param(
    [string]$Range = "",
    [string]$EventName = "local",
    [string]$PullRequestBody = ""
)

$ErrorActionPreference = "Stop"

if (-not $Range) {
    $Range = "HEAD~1..HEAD"
}

$changedFiles = @(git diff --name-only --diff-filter=ACMR $Range)
if (-not $changedFiles -or $changedFiles.Count -eq 0) {
    Write-Host "No changed files found for range $Range"
    exit 0
}

if ($EventName -ne "pull_request") {
    Write-Host "Agent coordination metadata is enforced for pull requests only."
    exit 0
}

if (-not $PullRequestBody.Trim()) {
    Write-Error "Pull request body is required for agent coordination validation."
    exit 1
}

$requiredFields = @(
    "Task ID:", "Milestone:", "Lane:", "Owner:", "Branch:", "Base SHA:",
    "Depends on:", "Owned files:", "Exclusive files:", "Do not change:",
    "Contracts/signals checked:", "Save impact:", "Acceptance criteria:",
    "Verification:", "Handoff commit:"
)
$failures = @()
foreach ($field in $requiredFields) {
    if ($PullRequestBody -notmatch "(?mi)^\s*-?\s*$([regex]::Escape($field))\s*\S") {
        $failures += "Missing coordination field '$field' in PR body."
    }
}

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Host " - $_" -ForegroundColor Red }
    Write-Error "Agent coordination validation failed."
    exit 1
}

Write-Host "==> Agent coordination PASS"
