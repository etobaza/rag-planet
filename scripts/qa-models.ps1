param(
    [string[]]$Name = @(),
    [string[]]$Path = @(),
    [switch]$Sheet,
    [string[]]$Collection = @(),
    [switch]$MaterialSheet
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'blender.ps1')
$Name = @($Name | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Path = @($Path | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Collection = @($Collection | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$sheetSuffix = if ($Collection.Count) { '_focused' } else { '' }
$root = Split-Path $PSScriptRoot -Parent
$sourcesRoot = Join-Path $root 'blender'

$targets = New-Object Collections.Generic.List[object]
foreach ($file in $Path) {
    $full = (Resolve-Path -LiteralPath $file).Path
    $label = [IO.Path]::GetFileNameWithoutExtension($full)
    $targets.Add([pscustomobject]@{ Label = $label; File = $full; Sheet = Join-Path (Split-Path $full -Parent) "${label}${sheetSuffix}_qa" })
}
if ($Path.Count -eq 0) {
    $folders = @(if (Test-Path -LiteralPath $sourcesRoot) { Get-ChildItem -LiteralPath $sourcesRoot -Directory })
    foreach ($asset in $Name) {
        if (-not ($folders | Where-Object Name -eq $asset)) { throw "blender/$asset does not exist" }
    }
    foreach ($folder in $folders) {
        if ($Name.Count -gt 0 -and $Name -notcontains $folder.Name) { continue }
        $blend = Join-Path $folder.FullName "Source\$($folder.Name).blend"
        if (-not (Test-Path -LiteralPath $blend)) { continue }
        $targets.Add([pscustomobject]@{ Label = $folder.Name; File = $blend; Sheet = Join-Path $folder.FullName "QA\$($folder.Name)$sheetSuffix" })
    }
}
if ($targets.Count -eq 0) {
    Write-Host 'No Blender masters to check.'
    return
}

$runs = New-Object Collections.Generic.List[object]
$owners = New-Object Collections.Generic.List[object]
foreach ($target in $targets) {
    $extension = [IO.Path]::GetExtension($target.File)
    if ($extension -notin '.blend', '.glb') { throw "Expected a .blend or .glb file: $($target.File)" }
    $parts = 1
    $start = @('--background', '--factory-startup')
    if ($extension -eq '.blend') {
        $start += $target.File
        if (-not $Collection.Count) {
            $parts = [Math]::Min([Environment]::ProcessorCount, [Math]::Max(1, [Math]::Ceiling((Get-Item -LiteralPath $target.File).Length / 6MB)))
        }
    }
    for ($part = 0; $part -lt $parts; $part++) {
        $arguments = $start + @('--python-exit-code', '2', '--python', (Join-Path $PSScriptRoot 'qa-models.py'), '--', '--label', $target.Label, '--part', "$part/$parts")
        if ($extension -eq '.glb') { $arguments += @('--glb', $target.File) }
        foreach ($name in $Collection) { $arguments += @('--collection', $name) }
        if (($Sheet -or $MaterialSheet) -and $part -eq 0) {
            New-Item -ItemType Directory -Force -Path (Split-Path $target.Sheet -Parent) | Out-Null
            if ($Sheet) { $arguments += @('--sheet', "$($target.Sheet).png") }
            if ($MaterialSheet) { $arguments += @('--material-sheet', "$($target.Sheet)_materials.png") }
        }
        $runs.Add([string[]]$arguments)
        $owners.Add($target)
    }
}

$defects = 0
$failures = New-Object Collections.Generic.List[string]
$results = Invoke-Blender $runs
for ($i = 0; $i -lt $runs.Count; $i++) {
    $result = $results[$i]
    $label = $owners[$i].Label
    $result.Output | Where-Object { $_ -match '^\[(defect|note|qa|sheet|input|error)\]' } | ForEach-Object { Write-Host $_ }
    $count = @($result.Output | Where-Object { $_ -match '^\[defects\] ' } | ForEach-Object { [int]($_ -replace '^.*: ', '') })
    if ($count.Count -eq 0 -or $result.ExitCode -eq 2) {
        $failures.Add($label)
        $result.Output | Where-Object { $_ -notmatch '^\[error\]' -and $_ -match 'Error|Traceback|^\s+File ' } | ForEach-Object { Write-Host "  $_" }
        continue
    }
    $defects += $count[0]
}

if ($failures.Count -gt 0) { throw "Model QA could not run for: $($failures -join ', ')" }
if ($defects -gt 0) { throw "Model QA found $defects defect(s). Fix the source and rerun, or mark a deliberate case with the qa_allow custom property (see docs/agents/procedural-models.md)." }
Write-Host "Model QA passed for $($targets.Count) model(s)."
