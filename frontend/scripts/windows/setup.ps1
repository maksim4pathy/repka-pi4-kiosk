# setup.ps1 - first run on a new device.
# Checks Python, creates .venv, installs requirements.
# Launch via setup.cmd (bypasses ExecutionPolicy without changing the system).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $root

Write-Host '== Python ==' -ForegroundColor Cyan
$pythonExe = $null
$pythonArgs = @()

if (Get-Command py -ErrorAction SilentlyContinue) {
    foreach ($v in @('-3.12', '-3.11', '-3')) {
        & py $v --version *> $null
        if ($LASTEXITCODE -eq 0) {
            $pythonExe = (Get-Command py).Source
            $pythonArgs = @($v)
            break
        }
    }
}
if (-not $pythonExe -and (Get-Command python -ErrorAction SilentlyContinue)) {
    & python --version *> $null
    if ($LASTEXITCODE -eq 0) { $pythonExe = (Get-Command python).Source }
}
if (-not $pythonExe) {
    Write-Host 'Python not found. Install Python 3.11+ and retry.' -ForegroundColor Red
    exit 1
}
Write-Host ("Python: " + (& $pythonExe @pythonArgs --version))

Write-Host '== venv ==' -ForegroundColor Cyan
$py = Join-Path $root '.venv\Scripts\python.exe'
if (-not (Test-Path $py)) {
    & $pythonExe @pythonArgs -m venv .venv
}

Write-Host '== Dependencies ==' -ForegroundColor Cyan
& $py -m pip install --upgrade pip
& $py -m pip install -r requirements.txt

Write-Host 'Done. Start with: scripts\windows\run.cmd' -ForegroundColor Green
