param()

$ErrorActionPreference = "Stop"
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")

Push-Location $repoRoot
try {
    git config --local commit.template .gitmessage.txt
    git config --local core.hooksPath .githooks
    Write-Host "Configured commit.template=.gitmessage.txt"
    Write-Host "Configured core.hooksPath=.githooks"
} finally {
    Pop-Location
}
