param(
    [string]$GodotPath = $env:GODOT_PATH,
    [string]$TestSaveScope = ""
)

$ErrorActionPreference = "Stop"

if (-not $GodotPath) {
	$GodotPath = "D:\Programms\Max\GODOT\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe"
}

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

if (-not (Test-Path $GodotPath)) {
    throw "Godot executable not found: $GodotPath"
}

if (-not $TestSaveScope) {
	$TestSaveScope = "smoke-$([guid]::NewGuid().ToString('N'))"
}

$logDirectory = Join-Path ([System.IO.Path]::GetTempPath()) "city-guard-manager-smoke\$TestSaveScope"
New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
$testSaveRoot = Join-Path $projectRoot ".test-runs\$TestSaveScope"
New-Item -ItemType Directory -Force -Path $testSaveRoot | Out-Null

function Invoke-Godot {
    param(
        [string[]]$Arguments,
        [string]$SuiteName
    )

	$logFile = Join-Path $logDirectory "$SuiteName.log"
	& $GodotPath @Arguments "--log-file" $logFile "--" "--test-save-scope=$TestSaveScope" "--test-save-root=$testSaveRoot"
    if ($LASTEXITCODE -ne 0) {
		Write-Host "Godot log: $logFile"
        exit $LASTEXITCODE
    }
}

Write-Host "==> Main scene boot smoke"
Invoke-Godot -SuiteName "main-scene" -Arguments @("--headless", "--path", $projectRoot, "--quit-after", "1")

Write-Host "==> Save/load smoke suite"
Invoke-Godot -SuiteName "save-load" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/smoke_test.tscn")

Write-Host "==> Autoload contract suite"
Invoke-Godot -SuiteName "autoload-contract" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/autoload_contract_test.tscn")

Write-Host "==> Data invariants suite"
Invoke-Godot -SuiteName "data-invariants" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/data_invariants_test.tscn")

Write-Host "==> Full-day report suite"
Invoke-Godot -SuiteName "full-day-report" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/full_day_report_test.tscn")

Write-Host "==> Systems smoke suite"
Invoke-Godot -SuiteName "systems" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/systems_smoke_test.tscn")

Write-Host "==> City layout generator suite"
Invoke-Godot -SuiteName "city-layout-generator" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/city_layout_generator_test.tscn")

Write-Host "==> Deterministic 30-day campaign suite"
Invoke-Godot -SuiteName "campaign-30-day" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/campaign_30_day_test.tscn")
