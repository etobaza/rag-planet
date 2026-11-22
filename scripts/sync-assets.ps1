$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    & "$PSScriptRoot/prepare-audio.ps1" -Check
    & "$PSScriptRoot/export-models.ps1" -Check
    & asphalt sync
    if ($LASTEXITCODE -ne 0) { throw 'Asphalt sync failed' }
} finally {
    Pop-Location
}
