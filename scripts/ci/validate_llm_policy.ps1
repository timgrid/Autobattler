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

function Test-AnyMatch {
    param(
        [string[]]$Files,
        [string[]]$Patterns
    )

    foreach ($file in $Files) {
        foreach ($pattern in $Patterns) {
            if ($file -match $pattern) {
                return $true
            }
        }
    }

    return $false
}

function Get-BodyFieldValue {
    param(
        [string]$Body,
        [string]$FieldName
    )

    if (-not $Body) {
        return ""
    }

    $escaped = [regex]::Escape($FieldName)
    $match = [regex]::Match($Body, "(?mi)^(?:-\s*)?$escaped\s*(.*)$")
    if (-not $match.Success) {
        return ""
    }

    return $match.Groups[1].Value.Trim()
}

function Require-FieldValue {
    param(
        [string]$Body,
        [string]$FieldName,
        [string]$Reason,
        [ref]$Failures
    )

    $value = Get-BodyFieldValue -Body $Body -FieldName $FieldName
    if (-not $value) {
        $Failures.Value += "$FieldName must be filled: $Reason"
    }
}

$isSceneChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scenes/',
    '^scripts/ui/',
    '^scripts/.+\.tscn$'
)
$isUiChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/ui/',
    '^scenes/ui/',
    '^scenes/main/'
)
$isSystemChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/managers/',
    '^scripts/systems/'
)
$isAutoloadChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/autoloads/'
)
$isSaveChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/autoloads/save_manager\.gd$',
    '^scripts/data/',
    '^project\.godot$'
)
$isContentChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^content/generated/'
)
$isFlowChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/autoloads/game_manager\.gd$',
    '^scripts/autoloads/time_manager\.gd$',
    '^scripts/ui/day_report\.gd$',
    '^scripts/ui/game_world\.gd$',
    '^scenes/main/'
)
$isCoreChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/autoloads/',
    '^scripts/managers/economy_manager\.gd$',
    '^scripts/managers/reputation_manager\.gd$',
    '^scripts/systems/combat_resolver\.gd$',
    '^scripts/autoloads/save_manager\.gd$'
)
$isAdrRelevantChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^scripts/autoloads/',
    '^scripts/managers/',
    '^scripts/systems/',
    '^scripts/ci/',
    '^\.github/workflows/',
    '^docs/llm_',
    '^docs/contracts\.md$',
    '^docs/architecture_overview\.md$',
    '^docs/templates/save_packet\.md$',
    '^project\.godot$'
)
$hasContractsDocChange = $changedFiles -contains "docs/contracts.md"
$hasAdrChange = Test-AnyMatch -Files $changedFiles -Patterns @(
    '^docs/adr/'
)

Write-Host "==> LLM policy scope"
Write-Host "Range: $Range"
Write-Host "Event: $EventName"
Write-Host "Changed files:"
foreach ($file in $changedFiles) {
    Write-Host " - $file"
}

if ($EventName -ne "pull_request") {
    Write-Host "Skipping PR-body policy enforcement for event '$EventName'."
    exit 0
}

if (-not $PullRequestBody.Trim()) {
    Write-Error "Pull request body is required for LLM policy validation."
    exit 1
}

$failures = @()
$packetTypeValue = Get-BodyFieldValue -Body $PullRequestBody -FieldName "Packet type:"
if (-not $packetTypeValue) {
    $failures += "Packet type must be filled for pull requests."
}

$packetTypes = @()
if ($packetTypeValue) {
    $packetTypes = @(
        $packetTypeValue.ToLowerInvariant().Split(",") |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ }
    )
}

function Require-PacketType {
    param(
        [string[]]$AllowedTypes,
        [string]$Reason,
        [ref]$FailuresRef
    )

    foreach ($allowed in $AllowedTypes) {
        if ($packetTypes -contains $allowed) {
            return
        }
    }

    $FailuresRef.Value += "Packet type must include one of [$($AllowedTypes -join ', ')]: $Reason"
}

if ($isSceneChange) {
    Require-PacketType -AllowedTypes @("scene", "ui", "mixed") -Reason "scene-bound changes require a scene-aware packet." -FailuresRef ([ref]$failures)
    Require-FieldValue -Body $PullRequestBody -FieldName "Scene paths reviewed:" -Reason "scene work must list reviewed scene paths." -Failures ([ref]$failures)
}

if ($isUiChange) {
    Require-PacketType -AllowedTypes @("ui", "scene", "mixed") -Reason "UI changes require a UI-aware packet." -FailuresRef ([ref]$failures)
    Require-FieldValue -Body $PullRequestBody -FieldName "Scenes touched:" -Reason "UI work must list touched scenes." -Failures ([ref]$failures)
}

if ($isSystemChange -or $isAutoloadChange) {
    Require-PacketType -AllowedTypes @("system", "feature", "save", "mixed") -Reason "manager/system changes require a system-aware packet." -FailuresRef ([ref]$failures)
    Require-FieldValue -Body $PullRequestBody -FieldName "Contracts checked:" -Reason "manager/system work must record contract review." -Failures ([ref]$failures)
}

if ($isSaveChange) {
    Require-PacketType -AllowedTypes @("save", "system", "mixed") -Reason "save-affecting changes require a save-aware packet." -FailuresRef ([ref]$failures)
    Require-FieldValue -Body $PullRequestBody -FieldName "Save compatibility checked:" -Reason "save-affecting work must record compatibility review." -Failures ([ref]$failures)
}

if ($isFlowChange) {
    Require-FieldValue -Body $PullRequestBody -FieldName "State transitions checked:" -Reason "flow changes must record state-machine review." -Failures ([ref]$failures)
}

if ($isContentChange) {
    Require-PacketType -AllowedTypes @("content", "mixed") -Reason "generated content changes require a content packet." -FailuresRef ([ref]$failures)
    Require-FieldValue -Body $PullRequestBody -FieldName "Generated content note:" -Reason "generated content changes must describe normalization or review." -Failures ([ref]$failures)
}

if ($isCoreChange) {
    Require-FieldValue -Body $PullRequestBody -FieldName "Generated scaffolding vs manual core note:" -Reason "core logic changes must explain human review ownership." -Failures ([ref]$failures)

    $contractDriftValue = Get-BodyFieldValue -Body $PullRequestBody -FieldName "Contract drift:"
    if (-not $hasContractsDocChange -and $contractDriftValue.ToLowerInvariant() -ne "none") {
        $failures += "Core API-facing changes must either update docs/contracts.md or set 'Contract drift: none' in the PR body."
    }
}

if ($isAdrRelevantChange) {
    $adrImpactValue = Get-BodyFieldValue -Body $PullRequestBody -FieldName "ADR impact:"
    if (-not $adrImpactValue) {
        $failures += "ADR impact must be filled for architecture- or workflow-relevant changes."
    } else {
        $adrImpactNormalized = $adrImpactValue.ToLowerInvariant()
        $allowsNoAdr = @("none", "update existing", "new adr")
        if ($allowsNoAdr -notcontains $adrImpactNormalized) {
            $failures += "ADR impact must be one of: none, update existing, new adr."
        }

        if (-not $hasAdrChange -and $adrImpactNormalized -eq "new adr") {
            $failures += "ADR impact is 'new adr' but no file under docs/adr/ was changed."
        }

        if ($hasAdrChange -and $adrImpactNormalized -eq "none") {
            $failures += "ADR impact cannot be 'none' when docs/adr/ changed."
        }

        if ($isCoreChange -and -not $hasAdrChange -and $adrImpactNormalized -ne "update existing" -and $adrImpactNormalized -ne "none") {
            $failures += "Core or workflow changes should usually update or add an ADR unless explicitly marked as none."
        }
    }
}

if ($failures.Count -gt 0) {
    Write-Host "LLM policy validation failures:" -ForegroundColor Red
    foreach ($failure in $failures) {
        Write-Host " - $failure" -ForegroundColor Red
    }
    Write-Error "LLM policy validation failed."
    exit 1
}

Write-Host "==> LLM policy PASS"
