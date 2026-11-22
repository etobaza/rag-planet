function Find-Blender {
    $candidates = @($env:BLENDER_PATH)
    $command = Get-Command blender -ErrorAction SilentlyContinue
    if ($command) { $candidates += $command.Source }
    $candidates += @(Get-ChildItem -Path "$env:ProgramFiles\Blender Foundation\Blender*\blender.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | ForEach-Object { $_.FullName })
    $candidates += "${env:ProgramFiles(x86)}\Steam\steamapps\common\Blender\blender.exe"
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    throw 'Blender is required for the models in blender/. Install Blender 4.2 LTS or later (winget install BlenderFoundation.Blender) or set BLENDER_PATH to blender.exe.'
}

function ConvertTo-Argument([string]$Value) {
    if ($Value -and $Value -notmatch '[\s"]') { return $Value }
    $escaped = [regex]::Replace($Value, '(\\*)"', { param($match) ($match.Groups[1].Value * 2) + '\"' })
    $escaped = [regex]::Replace($escaped, '(\\+)$', { param($match) $match.Groups[1].Value * 2 })
    '"' + $escaped + '"'
}

function Start-Blender([string]$Blender, [string[]]$Arguments) {
    $out = [IO.Path]::GetTempFileName()
    $err = [IO.Path]::GetTempFileName()
    $line = ($Arguments | ForEach-Object { ConvertTo-Argument $_ }) -join ' '
    $process = Start-Process -FilePath $Blender -ArgumentList $line -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    $null = $process.Handle
    [pscustomobject]@{ Process = $process; Out = $out; Err = $err }
}

function Wait-Blender($Run) {
    $Run.Process.WaitForExit()
    $lines = @(Get-Content -LiteralPath $Run.Out -Encoding UTF8) + @(Get-Content -LiteralPath $Run.Err -Encoding UTF8)
    Remove-Item -LiteralPath $Run.Out, $Run.Err -Force
    [pscustomobject]@{ ExitCode = $Run.Process.ExitCode; Output = $lines }
}

function Invoke-Blender([Collections.Generic.List[object]]$Runs) {
    $blender = Find-Blender
    $limit = [Math]::Max(1, [Environment]::ProcessorCount)
    $pending = New-Object Collections.Generic.Queue[object]
    $results = New-Object Collections.Generic.List[object]
    foreach ($arguments in $Runs) {
        if ($pending.Count -ge $limit) { $results.Add((Wait-Blender $pending.Dequeue())) }
        $pending.Enqueue((Start-Blender $blender $arguments))
    }
    while ($pending.Count -gt 0) { $results.Add((Wait-Blender $pending.Dequeue())) }
    , $results
}
