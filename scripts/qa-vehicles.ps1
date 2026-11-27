param([string[]]$Kind = @())

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'blender.ps1')
$root = Split-Path $PSScriptRoot -Parent
$assets = Join-Path $root 'blender\Vehicles'
$destination = Join-Path $assets 'QA\Closeups'
$kinds = @($Kind | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
& (Join-Path $PSScriptRoot 'qa-models.ps1') Vehicles -Sheet
$blender = Find-Blender
$master = Join-Path $assets 'Source\Vehicles.blend'
$review = Join-Path $assets 'Tools\qa_assemblies.py'
& $blender -b $master --factory-startup --python-exit-code 1 -P $review -- $destination @kinds
if ($LASTEXITCODE -ne 0) { throw 'Vehicle assembly QA failed.' }
