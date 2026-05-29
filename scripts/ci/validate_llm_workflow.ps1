param()

$ErrorActionPreference = "Stop"

$requiredFiles = @(
    "docs/llm_workflow.md",
    "docs/llm_playbook.md",
    "docs/contracts.md",
    "docs/idioms.md",
    "docs/llm_pattern_matrix.md",
    "docs/adr/README.md",
    "docs/adr/0000-template.md",
    "docs/regression_checklist.md",
    "docs/templates/feature_packet.md",
    "docs/templates/scene_packet.md",
    "docs/templates/ui_packet.md",
    "docs/templates/system_packet.md",
    "docs/templates/save_packet.md",
    "docs/templates/content_packet.md",
    "docs/templates/review_report.md",
    ".github/pull_request_template.md",
    "scripts/git/validate_commit_messages.ps1",
    "scripts/ci/validate_idioms.ps1",
    "content/generated/README.md"
)

$missing = @()
foreach ($file in $requiredFiles) {
    if (-not (Test-Path $file)) {
        $missing += $file
    }
}

if ($missing.Count -gt 0) {
    Write-Error ("Missing LLM workflow artifacts:`n - " + ($missing -join "`n - "))
}

$prTemplate = Get-Content ".github/pull_request_template.md" -Raw
$requiredMarkers = @(
    "## Feature Packet",
    "## Review Report",
    "## Verification"
)

$missingMarkers = @()
foreach ($marker in $requiredMarkers) {
    if (-not $prTemplate.Contains($marker)) {
        $missingMarkers += $marker
    }
}

if ($missingMarkers.Count -gt 0) {
    Write-Error ("PR template is missing required sections:`n - " + ($missingMarkers -join "`n - "))
}

Write-Host "==> LLM workflow artifacts PASS"
