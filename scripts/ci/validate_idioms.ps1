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

function Add-Failure {
    param(
        [string]$Message,
        [ref]$Failures
    )

    $Failures.Value += $Message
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

$gdFiles = @($changedFiles | Where-Object { $_ -like "*.gd" })
$sceneFiles = @($changedFiles | Where-Object { $_ -like "*.tscn" })
$uiChanges = Test-AnyMatch -Files $changedFiles -Patterns @('^scripts/ui/', '^scenes/ui/', '^scenes/main/')
$codeOrSceneChanges = ($gdFiles.Count -gt 0) -or ($sceneFiles.Count -gt 0)

Write-Host "==> Idiom scope"
Write-Host "Range: $Range"
Write-Host "Event: $EventName"
foreach ($file in $changedFiles) {
    Write-Host " - $file"
}

$failures = @()

foreach ($file in $gdFiles) {
    $leaf = Split-Path $file -Leaf
    if ($leaf -notmatch '^[a-z0-9_]+\.gd$') {
        Add-Failure -Message "$file should use a snake_case filename." -Failures ([ref]$failures)
    }

    $content = Get-Content $file -Raw
    $lines = Get-Content $file

    $hasTabIndent = $false
    $hasSpaceIndent = $false
    foreach ($line in $lines) {
        if ($line -match "^[\t]+[^\s]") {
            $hasTabIndent = $true
        }
        if ($line -match "^ +[^\s]") {
            $hasSpaceIndent = $true
        }
    }

    if ($hasTabIndent -and $hasSpaceIndent) {
        Add-Failure -Message "$file mixes tab-indented and space-indented code lines." -Failures ([ref]$failures)
    }

    if ($file -match '^scripts/ui/') {
        $patterns = @(
            @{ Regex = '\bFileAccess\b'; Reason = "UI scripts should not handle file IO directly." },
            @{ Regex = '\bDirAccess\b'; Reason = "UI scripts should not handle directory IO directly." },
            @{ Regex = 'user://'; Reason = "UI scripts should not hardcode save paths." },
            @{ Regex = '\bserialize_all\s*\('; Reason = "UI scripts should not call serialization internals." },
            @{ Regex = '\bdeserialize_all\s*\('; Reason = "UI scripts should not call deserialization internals." }
        )
        foreach ($pattern in $patterns) {
            if ($content -match $pattern.Regex) {
                Add-Failure -Message "$file violates UI idiom: $($pattern.Reason)" -Failures ([ref]$failures)
            }
        }
    }

    if ($file -match '^scripts/data/') {
        if ($content -match '\b(?:EventBus|GameManager|TimeManager|SaveManager|GuardManager|RouteManager|CrimeManager|DistrictManager|FactionManager|BuildingManager|InvestigationManager|EconomyManager|ReputationManager|SquadManager)\.') {
            Add-Failure -Message "$file violates data-layer idiom: data objects should not call managers or autoload singletons directly." -Failures ([ref]$failures)
        }
    }

    if ($file -match '^scripts/systems/') {
        $patterns = @(
            @{ Regex = '\$[A-Za-z_]'; Reason = "systems should not use scene-node shorthand access." },
            @{ Regex = '\bget_node\s*\('; Reason = "systems should not fetch scene nodes directly." },
            @{ Regex = '\bfind_child\s*\('; Reason = "systems should not search scene trees directly." }
        )
        foreach ($pattern in $patterns) {
            if ($content -match $pattern.Regex) {
                Add-Failure -Message "$file violates system idiom: $($pattern.Reason)" -Failures ([ref]$failures)
            }
        }
    }

    if ($file -match '^scripts/managers/') {
        if ($content -match 'preload\("res://scenes/' -or $content -match 'load\("res://scenes/') {
            Add-Failure -Message "$file violates manager idiom: managers should not load scenes directly." -Failures ([ref]$failures)
        }
    }
}

if ($EventName -eq "pull_request" -and $codeOrSceneChanges) {
    $idiomDrift = Get-BodyFieldValue -Body $PullRequestBody -FieldName "Idiom drift:"
    if (-not $idiomDrift) {
        Add-Failure -Message "Idiom drift must be filled for PRs that change code or scenes." -Failures ([ref]$failures)
    } else {
        $normalized = $idiomDrift.ToLowerInvariant()
        if (@("none", "noted") -notcontains $normalized) {
            Add-Failure -Message "Idiom drift must be one of: none, noted." -Failures ([ref]$failures)
        }

        if ($uiChanges -and $normalized -eq "none" -and $PullRequestBody -notmatch '(?mi)^\s*-?\s*Scenes touched:\s*\S') {
            Add-Failure -Message "UI or scene changes marked as idiom-clean should still name the touched scenes." -Failures ([ref]$failures)
        }
    }
}

if ($failures.Count -gt 0) {
    Write-Host "Idiom validation failures:" -ForegroundColor Red
    foreach ($failure in $failures) {
        Write-Host " - $failure" -ForegroundColor Red
    }
    Write-Error "Idiom validation failed."
    exit 1
}

Write-Host "==> Idiom validation PASS"
