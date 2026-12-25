# Refreshes docs/data.js for the web page. Run it after run-all.ps1.
param([string]$Server = 'localhost')
$ErrorActionPreference = 'Stop'
$json = (sqlcmd -S $Server -E -C -I -b -m 1 -y 0 -d LondonAE -Q 'EXEC report.dashboard_json') -join ''
if ($LASTEXITCODE -ne 0) { throw 'The export failed.' }
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'docs/data.js'), "const DATA = $json;`n")
Write-Host 'Wrote docs/data.js'
