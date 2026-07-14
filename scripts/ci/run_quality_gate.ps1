param(
    [string]$GodotPath = $env:GODOT_PATH,
    [string]$Range = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

if (-not $Range) {
	$baseRef = git -C $repoRoot rev-parse --verify origin/master 2>$null
	if (-not $baseRef) {
		$baseRef = git -C $repoRoot rev-parse --verify master 2>$null
	}
	$mergeBase = git -C $repoRoot merge-base $baseRef HEAD
	$Range = "$mergeBase..HEAD"
}

Write-Host "==> Validating LLM workflow artifacts"
& (Join-Path $repoRoot "scripts\ci\validate_llm_workflow.ps1")
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "==> Validating LLM path policy"
& (Join-Path $repoRoot "scripts\ci\validate_llm_policy.ps1") -Range $Range -EventName "local"
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "==> Validating repository idioms"
& (Join-Path $repoRoot "scripts\ci\validate_idioms.ps1") -Range $Range -EventName "local"
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "==> Running smoke suites"
& (Join-Path $repoRoot "tests\smoke\run_smoke_tests.ps1") -GodotPath $GodotPath
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "==> Quality gate PASS"
