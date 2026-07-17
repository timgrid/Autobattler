param(
    [string]$GodotPath = $env:GODOT_PATH,
    [string]$Range = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

function Resolve-QualityGateRange {
	param([string]$RequestedRange)

	if ($RequestedRange.Trim()) {
		return $RequestedRange
	}

	foreach ($candidate in @("origin/master", "master")) {
		$baseRef = & git -C $repoRoot rev-parse --verify "$candidate^{commit}" 2>$null
		if ($LASTEXITCODE -eq 0 -and $baseRef) {
			$mergeBase = & git -C $repoRoot merge-base $candidate HEAD
			if ($LASTEXITCODE -eq 0 -and $mergeBase) {
				return "$mergeBase..HEAD"
			}
		}
	}

	$parent = & git -C $repoRoot rev-parse --verify "HEAD~1" 2>$null
	if ($LASTEXITCODE -eq 0 -and $parent) {
		return "$parent..HEAD"
	}

	return "HEAD"
}

if (-not $Range) {
	$Range = Resolve-QualityGateRange
}

Write-Host "==> Validating change range: $Range"

Write-Host "==> Validating LLM workflow artifacts"
& (Join-Path $repoRoot "scripts\ci\validate_llm_workflow.ps1")
if (-not $?) {
	exit 1
}

Write-Host "==> Validating LLM path policy"
& (Join-Path $repoRoot "scripts\ci\validate_llm_policy.ps1") -Range $Range -EventName "local"
if (-not $?) {
	exit 1
}

Write-Host "==> Validating repository idioms"
& (Join-Path $repoRoot "scripts\ci\validate_idioms.ps1") -Range $Range -EventName "local"
if (-not $?) {
	exit 1
}

Write-Host "==> Validating agent coordination metadata"
& (Join-Path $repoRoot "scripts\ci\validate_agent_coordination.ps1") -Range $Range -EventName "local"
if (-not $?) {
	exit 1
}

Write-Host "==> Running smoke suites"
& (Join-Path $repoRoot "tests\smoke\run_smoke_tests.ps1") -GodotPath $GodotPath
if (-not $?) {
	exit 1
}

Write-Host "==> Quality gate PASS"
