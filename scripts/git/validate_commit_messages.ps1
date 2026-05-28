param(
    [string]$Range = ""
)

$ErrorActionPreference = "Stop"

$pattern = '^(feat|fix|refactor|docs|test|chore|perf)(\([a-z0-9._/-]+\))?: [a-z0-9].*[^.]$'

if (-not $Range) {
    $Range = "HEAD~10..HEAD"
}

$subjects = git log --format=%s $Range
if (-not $subjects) {
    Write-Host "No commit subjects found for range $Range"
    exit 0
}

$failed = $false

foreach ($subject in $subjects) {
    if ($subject -notmatch $pattern) {
        Write-Host "Invalid commit subject: $subject" -ForegroundColor Red
        $failed = $true
    }
}

if ($failed) {
    Write-Error "Commit message validation failed for range $Range"
    exit 1
}

Write-Host "Commit message validation passed for range $Range"
