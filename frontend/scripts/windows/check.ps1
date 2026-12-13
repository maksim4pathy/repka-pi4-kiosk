# check.ps1 - verify the server answers and assets are served.
# Launch via check.cmd (bypasses ExecutionPolicy without changing the system).
param([int]$Port = 8000)
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $root
$ErrorActionPreference = 'SilentlyContinue'
$base = "http://127.0.0.1:$Port"
$urls = @('/', '/teachers', '/static/css/tokens.css', '/static/css/base.css',
          '/static/css/kiosk.css', '/static/css/teachers.css',
          '/static/js/config.js', '/static/js/api.js',
          '/static/fonts/oranienbaum.woff2', '/static/img/crest_blue.png')
$ok = $true
foreach ($u in $urls) {
    try {
        $r = Invoke-WebRequest -Uri ($base + $u) -TimeoutSec 10 -UseBasicParsing
        $status = $r.StatusCode
    } catch { $status = 'FAIL' }
    if ($status -ne 200) { $script:ok = $false }
    $color = if ($status -eq 200) { 'Green' } else { 'Red' }
    Write-Host ("{0,-45} {1}" -f $u, $status) -ForegroundColor $color
}
if ($ok) { Write-Host 'All OK.' -ForegroundColor Green } else { Write-Host 'Errors found.' -ForegroundColor Red; exit 1 }
