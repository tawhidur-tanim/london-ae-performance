# Runs everything in sql/ in name order, then the checks. Uses your Windows login (-E).
param([string]$Server = 'localhost')
$ErrorActionPreference = 'Stop'
# The SQL files read this as $(DataFolder), inside quotes, so an apostrophe has to be doubled.
$env:DataFolder = (Join-Path $PSScriptRoot 'data').Replace("'", "''")

foreach ($folder in 'sql', 'tests') {
    foreach ($script in Get-ChildItem (Join-Path $PSScriptRoot $folder) -Filter *.sql | Sort-Object Name) {
        Write-Host "== $folder/$($script.Name)"
        sqlcmd -S $Server -E -C -I -b -W -i $script.FullName
        if ($LASTEXITCODE -ne 0) { throw "$($script.Name) failed." }
    }
}
