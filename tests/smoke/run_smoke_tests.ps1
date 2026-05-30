param(
    [string]$GodotPath = $env:GODOT_PATH
)

$ErrorActionPreference = "Stop"

if (-not $GodotPath) {
    $GodotPath = "D:\Programms\Max\GODOT\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64.exe"
}

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

if (-not (Test-Path $GodotPath)) {
    throw "Godot executable not found: $GodotPath"
}

function Invoke-Godot {
    param(
        [string[]]$Arguments
    )

    $process = Start-Process -FilePath $GodotPath -ArgumentList $Arguments -NoNewWindow -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        exit $process.ExitCode
    }
}

Write-Host "==> Main scene boot smoke"
Invoke-Godot @("--headless", "--path", $projectRoot, "--quit-after", "1")

Write-Host "==> Save/load smoke suite"
Invoke-Godot @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/smoke_test.tscn")

Write-Host "==> Autoload contract suite"
Invoke-Godot @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/autoload_contract_test.tscn")

Write-Host "==> Data invariants suite"
Invoke-Godot @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/data_invariants_test.tscn")

Write-Host "==> Full-day report suite"
Invoke-Godot @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/full_day_report_test.tscn")

Write-Host "==> Systems smoke suite"
Invoke-Godot @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/systems_smoke_test.tscn")

Write-Host "==> City layout generator suite"
Invoke-Godot @("--headless", "--path", $projectRoot, "--scene", "res://tests/smoke/city_layout_generator_test.tscn")
