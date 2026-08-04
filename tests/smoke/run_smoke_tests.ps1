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

function Test-GodotLogForFatalErrors {
    param([string]$LogFile)

    if (-not (Test-Path -LiteralPath $LogFile)) {
        throw "Godot did not produce its log file: $LogFile"
    }

    # Godot can return zero after logging a parse/load/runtime failure. Keep this
    # deliberately focused on fatal diagnostics so normal engine warnings remain visible.
    $fatalPattern = "(?mi)(^SCRIPT ERROR:|^ERROR: (Parse Error|Failed to load|Failed to instantiate|FATAL|Unhandled)|\bParse Error:|\bUnhandled exception)"
    $fatalLines = Select-String -LiteralPath $LogFile -Pattern $fatalPattern
    if ($fatalLines) {
        $fatalLines | ForEach-Object { Write-Host $_.Line -ForegroundColor Red }
        throw "Fatal Godot diagnostics found in $LogFile"
    }
}

function Invoke-Godot {
    param(
        [string[]]$Arguments,
        [string]$SuiteName
    )

	$suiteScope = "$TestSaveScope-$SuiteName-$([guid]::NewGuid().ToString('N'))"
	$suiteSaveRoot = Join-Path $projectRoot ".test-runs\$TestSaveScope\$SuiteName-$([guid]::NewGuid().ToString('N'))"
	New-Item -ItemType Directory -Force -Path $suiteSaveRoot | Out-Null
	$suiteSaveRoot = (Resolve-Path -LiteralPath $suiteSaveRoot).Path
	$logFile = Join-Path $logDirectory "$SuiteName-$suiteScope.log"
	& $GodotPath @Arguments "--log-file" $logFile "--" "--test-save-scope=$suiteScope" "--test-save-root=$suiteSaveRoot"
	$godotExitCode = $LASTEXITCODE

	try {
		Test-GodotLogForFatalErrors -LogFile $logFile
	} catch {
		Write-Host "Godot log: $logFile"
		throw
	}

    if ($godotExitCode -ne 0) {
		Write-Host "Godot log: $logFile"
        exit $godotExitCode
    }
}

Write-Host "==> Main scene boot smoke"
Invoke-Godot -SuiteName "main-scene" -Arguments @("--headless", "--path", $projectRoot, "--quit-after", "1")

Write-Host "==> Save/load smoke suite"
Invoke-Godot -SuiteName "save-load" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/smoke_test.tscn")

Write-Host "==> Legacy save compatibility suite"
Invoke-Godot -SuiteName "legacy-save-compatibility" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/legacy_save_compatibility_test.tscn")

Write-Host "==> Topology save migration suite"
Invoke-Godot -SuiteName "topology-save-migration" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/topology_save_migration_test.tscn")

Write-Host "==> UI load rehydration suite"
Invoke-Godot -SuiteName "ui-load-rehydration" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/ui_load_rehydration_test.tscn")

Write-Host "==> Management panel tabs suite"
Invoke-Godot -SuiteName "management-panel-tabs" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/management_panel_tabs_test.tscn")

Write-Host "==> Map-first selection suite"
Invoke-Godot -SuiteName "map-first-selection" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/map_first_selection_test.tscn")

Write-Host "==> Map-first layout suite"
Invoke-Godot -SuiteName "map-first-layout" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/map_first_layout_test.tscn")

Write-Host "==> Map-first keyboard suite"
Invoke-Godot -SuiteName "map-first-keyboard" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/map_first_keyboard_test.tscn")

Write-Host "==> Autoload contract suite"
Invoke-Godot -SuiteName "autoload-contract" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/autoload_contract_test.tscn")

Write-Host "==> Data invariants suite"
Invoke-Godot -SuiteName "data-invariants" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/data_invariants_test.tscn")

Write-Host "==> Full-day report suite"
Invoke-Godot -SuiteName "full-day-report" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/full_day_report_test.tscn")

Write-Host "==> Systems smoke suite"
Invoke-Godot -SuiteName "systems" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/systems_smoke_test.tscn")

Write-Host "==> Deterministic combat simulation suite"
Invoke-Godot -SuiteName "combat-simulation" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/combat_simulation_test.tscn")

Write-Host "==> Combat lifecycle and save suite"
Invoke-Godot -SuiteName "combat-lifecycle" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/combat_lifecycle_test.tscn")

Write-Host "==> Combat v1/v2 compatibility suite"
Invoke-Godot -SuiteName "combat-compatibility" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/combat_compatibility_test.tscn")

Write-Host "==> Combat deterministic balance suite"
Invoke-Godot -SuiteName "combat-balance" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/combat_balance_test.tscn")

Write-Host "==> Personnel systems suite"
Invoke-Godot -SuiteName "personnel-systems" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/personnel_systems_test.tscn")

if (Test-Path (Join-Path $projectRoot "tests\smoke\dilemma_popup_test.tscn")) {
	Write-Host "==> Dilemma popup suite"
	Invoke-Godot -SuiteName "dilemma-popup" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/dilemma_popup_test.tscn")
}

Write-Host "==> City layout generator suite"
Invoke-Godot -SuiteName "city-layout-generator" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/city_layout_generator_test.tscn")

Write-Host "==> Deterministic 30-day campaign suite"
Invoke-Godot -SuiteName "campaign-30-day" -Arguments @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/campaign_30_day_test.tscn")
