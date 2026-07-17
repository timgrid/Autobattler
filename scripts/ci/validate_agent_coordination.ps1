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

$taskId = [regex]::Match($PullRequestBody, "(?mi)^\s*-?\s*Task ID:\s*(CGM-\d+)\s*$")
$branch = [regex]::Match($PullRequestBody, "(?mi)^\s*-?\s*Branch:\s*([^\r\n]+)\s*$")
if (-not $taskId.Success) {
    $failures += "Task ID must use the CGM-<number> format."
}
if (-not $branch.Success) {
    $failures += "Branch must be a non-empty branch name."
} elseif ($branch.Groups[1].Value.Trim() -notmatch "^(task/CGM-\d+-[a-z0-9-]+|contract/m\d+-[a-z0-9-]+|integration/m\d+)$") {
    $failures += "Branch must be a task/CGM-…, contract/m…, or integration/m… branch."
}

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Host " - $_" -ForegroundColor Red }
    Write-Error "Agent coordination validation failed."
    exit 1
}

Write-Host "==> Agent coordination PASS"
