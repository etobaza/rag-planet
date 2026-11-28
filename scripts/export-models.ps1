param([switch]$Check, [string[]]$Publish = @(), [string[]]$Stage = @(), [string[]]$Collections = @())

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'blender.ps1')
$Publish = @($Publish | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Stage = @($Stage | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Collections = @($Collections | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$root = Split-Path $PSScriptRoot -Parent
$sourcesRoot = Join-Path $root 'blender'
$modelsRoot = Join-Path $root 'assets\models'
$lockPath = Join-Path $sourcesRoot 'models.lock.json'
$publishedFolder = 'assets/models'
$culture = [Globalization.CultureInfo]::InvariantCulture

function Get-Hash([string]$Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-FullPath([string]$Relative) {
    Join-Path $root $Relative.Replace('/', '\')
}

function Get-ExportPath([string]$Name, [string]$Relative) {
    foreach ($folder in @($publishedFolder, "blender/$Name/Exports")) {
        if ($Relative.StartsWith("$folder/")) { return $Relative.Substring($folder.Length + 1) }
    }
    $Relative.Substring($Relative.LastIndexOf('/') + 1)
}

function Read-Lock {
    $lock = @{}
    if (-not (Test-Path -LiteralPath $lockPath)) { return $lock }
    foreach ($asset in (Get-Content -Raw -LiteralPath $lockPath | ConvertFrom-Json).PSObject.Properties) {
        $exports = @{}
        foreach ($export in $asset.Value.exports.PSObject.Properties) { $exports[$export.Name] = $export.Value }
        $lock[$asset.Name] = @{ blend = $asset.Value.blend; exports = $exports }
    }
    $lock
}

function Get-SortedKeys($Table) {
    $keys = [string[]]@($Table.Keys)
    [Array]::Sort($keys, [StringComparer]::Ordinal)
    return ,$keys
}

function Quote([string]$Value) {
    '"' + $Value.Replace('\', '\\').Replace('"', '\"') + '"'
}

function Write-Lock($Lock) {
    if ($Lock.Count -eq 0) {
        if (Test-Path -LiteralPath $lockPath) { Remove-Item -LiteralPath $lockPath -Force }
        return
    }
    $lines = New-Object Collections.Generic.List[string]
    $lines.Add('{')
    $names = Get-SortedKeys $Lock
    for ($i = 0; $i -lt $names.Count; $i++) {
        $entry = $Lock[$names[$i]]
        $files = Get-SortedKeys $entry.exports
        $lines.Add("  $(Quote $names[$i]): {")
        $lines.Add("    `"blend`": $(Quote $entry.blend),")
        $lines.Add('    "exports": {')
        for ($j = 0; $j -lt $files.Count; $j++) {
            $lines.Add("      $(Quote $files[$j]): $(Quote $entry.exports[$files[$j]])$(if ($j -lt $files.Count - 1) { ',' })")
        }
        $lines.Add('    }')
        $lines.Add("  }$(if ($i -lt $names.Count - 1) { ',' })")
    }
    $lines.Add('}')
    [IO.File]::WriteAllText($lockPath, (($lines -join "`n") + "`n"))
}

function Test-Published($Entry) {
    $null -ne $Entry -and @($Entry.exports.Keys | Where-Object { $_.StartsWith("$publishedFolder/") }).Count -gt 0
}

function Get-ExportFolder([string]$Name) {
    if ($Publish -contains $Name) { return $publishedFolder }
    if ($Stage -contains $Name -or -not $lock[$Name]) { return "blender/$Name/Exports" }
    $stored = @($lock[$Name].exports.Keys | Where-Object { $_.StartsWith("blender/$Name/Exports/") })
    if ($stored.Count -eq 0 -and (Test-Published $lock[$Name])) { return $publishedFolder }
    "blender/$Name/Exports"
}

function Get-Orphans($Lock) {
    $known = @{}
    foreach ($entry in $Lock.Values) { foreach ($file in $entry.exports.Keys) { $known[$file] = $true } }
    $files = @(if (Test-Path -LiteralPath $modelsRoot) { Get-ChildItem -LiteralPath $modelsRoot -Recurse -File -Filter '*.fbx' })
    @($files | ForEach-Object { $_.FullName.Substring($root.Length + 1).Replace('\', '/') } | Where-Object { -not $known.ContainsKey($_) })
}

function Get-OrphanProblem([string]$Orphan) {
    "${Orphan}: has no Blender source; models come from blender/<Name>/Source/<Name>.blend, so delete this file or add its source"
}

if (($Check -and ($Publish.Count -gt 0 -or $Stage.Count -gt 0)) -or @($Stage | Where-Object { $Publish -contains $_ }).Count -gt 0) {
    throw '-Check, -Stage and -Publish cannot be combined for the same model'
}

$sources = @{}
$problems = New-Object Collections.Generic.List[string]
if (Test-Path -LiteralPath $sourcesRoot) {
    foreach ($folder in Get-ChildItem -LiteralPath $sourcesRoot -Directory) {
        $blend = Join-Path $folder.FullName "Source\$($folder.Name).blend"
        if (Test-Path -LiteralPath $blend) { $sources[$folder.Name] = $blend }
        else { $problems.Add("blender/$($folder.Name): has no Source/$($folder.Name).blend; one asset per folder, named alike") }
    }
}
foreach ($name in @($Publish + $Stage)) {
    if (-not $sources.ContainsKey($name)) { throw "Cannot export ${name}: blender/${name}/Source/${name}.blend does not exist" }
}
if ($sources.Count -eq 0 -and $problems.Count -eq 0 -and -not (Test-Path -LiteralPath $modelsRoot) -and -not (Test-Path -LiteralPath $lockPath)) { return }

$lock = Read-Lock
$partial = $Collections.Count -gt 0
if ($partial -and ($Check -or $Stage.Count -gt 0 -or $Publish.Count -ne 1 -or -not (Test-Published $lock[$Publish[0]]))) {
    throw '-Collections requires one previously published split asset named by -Publish'
}
foreach ($name in @($lock.Keys)) {
    if (-not $sources.ContainsKey($name)) { $lock.Remove($name) }
}
$hashes = @{}
$stale = New-Object Collections.Generic.List[string]
$moves = New-Object Collections.Generic.List[string]
foreach ($name in ($sources.Keys | Sort-Object)) {
    $hashes[$name] = Get-Hash $sources[$name]
    $entry = $lock[$name]
    if (-not $entry -or $entry.blend -ne $hashes[$name] -or $entry.exports.Count -eq 0) {
        $stale.Add($name)
        $problems.Add("${name}: the source changed since its last export")
        continue
    }
    if ($Stage -contains $name -and -not @($entry.exports.Keys | Where-Object { $_.StartsWith("blender/$name/Exports/") }).Count) {
        $stale.Add($name)
        continue
    }
    $current = $true
    foreach ($file in $entry.exports.Keys) {
        $path = Get-FullPath $file
        if (-not (Test-Path -LiteralPath $path)) {
            $current = $false
            $problems.Add("${file}: missing")
        } elseif ((Get-Hash $path) -ne $entry.exports[$file]) {
            $current = $false
            $problems.Add("${file}: differs from the exporter's output; the exporter owns this file")
        }
    }
    if (-not $current) { $stale.Add($name) }
    elseif ($Publish -contains $name -and @($entry.exports.Keys | Where-Object { $_.StartsWith("blender/$name/Exports/") }).Count -gt 0) { $moves.Add($name) }
}
foreach ($orphan in Get-Orphans $lock) { $problems.Add((Get-OrphanProblem $orphan)) }

if ($Check) {
    if ($problems.Count -gt 0) {
        $problems | ForEach-Object { Write-Host $_ }
        throw "Model exports are not current: $($problems.Count) problem(s). Run ./scripts/export-models.ps1, then fix what it reports."
    }
    return
}

$stale = @($stale | Select-Object -Unique)
$failures = @()
$exitCode = 0
if ($stale.Count -gt 0) {
    $groups = [Math]::Min($stale.Count, [Math]::Max(1, [Environment]::ProcessorCount))
    $runs = New-Object Collections.Generic.List[object]
    for ($group = 0; $group -lt $groups; $group++) {
        $jobs = for ($i = $group; $i -lt $stale.Count; $i += $groups) { $sources[$stale[$i]]; Get-FullPath (Get-ExportFolder $stale[$i]) }
        $selected = @(if ($partial) { '--collections'; $Publish[0]; ($Collections -join ',') })
        $runs.Add([string[]](@('--background', '--factory-startup', '--python-use-system-env', '--python-exit-code', '1', '--python', (Join-Path $PSScriptRoot 'export-models.py'), '--') + $selected + @($jobs)))
    }
    $environment = @{ PYTHONHASHSEED = '0'; PYTHONNOUSERSITE = '1'; PYTHONPATH = $null; PYTHONHOME = $null; PYTHONSTARTUP = $null }
    $saved = @{}
    foreach ($name in $environment.Keys) {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, $environment[$name])
    }
    try {
        $completed = Invoke-Blender $runs
        $output = @($completed | ForEach-Object { $_.Output })
        $exitCode = ($completed | Measure-Object -Property ExitCode -Maximum).Maximum
    } finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    }
    $results = @($output | Where-Object { $_ -like 'RESULT *' } | ForEach-Object { $_.Substring(7) | ConvertFrom-Json })
    $failures = @($output | Where-Object { $_ -like 'ERROR *' } | ForEach-Object { $_.Substring(6) | ConvertFrom-Json })
    $rows = foreach ($result in $results) {
        $folder = Get-ExportFolder $result.asset
        $files = @{}
        foreach ($export in $result.exports) {
            $key = "$folder/$($export.file)"
            $files[$key] = Get-Hash (Get-FullPath $key)
            [pscustomobject]@{
                Asset = $result.asset
                Export = $key
                Meshes = $export.meshes
                Triangles = $export.triangles
                SizeStuds = [string]::Format($culture, '{0} x {1} x {2}', [object[]]$result.size_studs)
                Status = if ($export.changed) { 'exported' } else { 'unchanged' }
            }
        }
        if ($lock[$result.asset]) {
            foreach ($old in $lock[$result.asset].exports.Keys) {
                if ($partial -and $result.asset -eq $Publish[0] -and -not $files.ContainsKey($old)) {
                    $files[$old] = $lock[$result.asset].exports[$old]
                    continue
                }
                if ($folder -ne $publishedFolder -and $old.StartsWith("$publishedFolder/")) {
                    $files[$old] = $lock[$result.asset].exports[$old]
                    continue
                }
                if (-not $files.ContainsKey($old) -and (Test-Path -LiteralPath (Get-FullPath $old))) {
                    Remove-Item -LiteralPath (Get-FullPath $old) -Force
                    Write-Host "Removed $old"
                }
            }
        }
        $lock[$result.asset] = @{ blend = $hashes[$result.asset]; exports = $files }
    }
    if ($rows) { $rows | Format-Table -AutoSize | Out-String -Width 200 | Write-Host }
    if ($exitCode -ne 0 -and $results.Count -eq 0 -and $failures.Count -eq 0) { $output | Write-Host }
    foreach ($failure in $failures) {
        Write-Host "$($failure.asset):"
        $failure.problems | ForEach-Object { Write-Host "  $_" }
    }
}
foreach ($name in $moves) {
    $folder = Get-ExportFolder $name
    $files = @{}
    foreach ($old in $lock[$name].exports.Keys) {
        if ($old.StartsWith("$publishedFolder/")) { continue }
        $key = "$folder/$(Get-ExportPath $name $old)"
        New-Item -ItemType Directory -Force -Path (Split-Path (Get-FullPath $key) -Parent) | Out-Null
        Move-Item -LiteralPath (Get-FullPath $old) -Destination (Get-FullPath $key) -Force
        $files[$key] = $lock[$name].exports[$old]
    }
    foreach ($old in $lock[$name].exports.Keys) {
        if ($old.StartsWith("$publishedFolder/") -and -not $files.ContainsKey($old)) {
            Remove-Item -LiteralPath (Get-FullPath $old) -Force
        }
    }
    $lock[$name].exports = $files
}
Write-Lock $lock
foreach ($name in $Publish) {
    if (Test-Published $lock[$name]) { Write-Host "Published $name to $publishedFolder. Upload it with ./scripts/sync-assets.ps1." }
}
$remaining = @($problems | Where-Object { $_ -like 'blender/*: has no Source*' })
foreach ($orphan in Get-Orphans $lock) { $remaining += Get-OrphanProblem $orphan }
$remaining | ForEach-Object { Write-Host $_ }
if ($failures.Count -gt 0 -or $exitCode -ne 0) { throw "Model export failed for $([Math]::Max($failures.Count, 1)) asset(s)" }
if ($remaining.Count -gt 0) { throw "Model exports are not current: $($remaining.Count) problem(s)" }
if ($stale.Count -eq 0 -and $moves.Count -eq 0) { Write-Host "All $($sources.Count) model(s) are current." }
