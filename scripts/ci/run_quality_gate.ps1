param(
    [string]$GodotPath = $env:GODOT_PATH
)

$ErrorActionPreference = "Stop"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

Write-Host "==> Validating LLM workflow artifacts"
& (Join-Path $repoRoot "scripts\ci\validate_llm_workflow.ps1")
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "==> Running smoke suites"
& (Join-Path $repoRoot "tests\smoke\run_smoke_tests.ps1") -GodotPath $GodotPath
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "==> Quality gate PASS"
