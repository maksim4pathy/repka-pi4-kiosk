# run.ps1 - start the dev server (venv must exist).
# Launch via run.cmd (bypasses ExecutionPolicy without changing the system).
param(
    [int]$Port = 8000,
    [switch]$NoBrowser
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $root

$py = Join-Path $root '.venv\Scripts\python.exe'
if (-not (Test-Path $py)) {
    Write-Host 'No .venv. Run scripts\windows\setup.cmd first.' -ForegroundColor Red
    exit 1
}

$url = "http://127.0.0.1:$Port/"

if (-not $NoBrowser) {
    Start-Job -ScriptBlock {
        param($u)
        Start-Sleep 2
        Start-Process $u
    } -ArgumentList $url | Out-Null
}

Write-Host "Kiosk:   $url" -ForegroundColor Cyan
Write-Host "Teacher: http://127.0.0.1:$Port/teachers" -ForegroundColor DarkCyan
Write-Host "Stop:    Ctrl+C" -ForegroundColor DarkGray

& $py -m uvicorn app:app --host 127.0.0.1 --port $Port --reload
