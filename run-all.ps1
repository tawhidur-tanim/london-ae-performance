# Builds the database and runs the checks. Uses your Windows login.
param([string]$Server = 'localhost')
$ErrorActionPreference = 'Stop'
$data = Join-Path $PSScriptRoot 'data'

foreach ($folder in 'sql', 'tests') {
    foreach ($script in Get-ChildItem (Join-Path $PSScriptRoot $folder) -Filter *.sql | Sort-Object Name) {
        Write-Host "== $folder/$($script.Name)"
        sqlcmd -S $Server -E -C -I -b -W -v DataFolder="$data" -i $script.FullName
        if ($LASTEXITCODE -ne 0) { throw "$($script.Name) failed." }
    }
}
