param([switch]$Check)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$soundsRoot = Join-Path $root 'assets\sounds'
$culture = [Globalization.CultureInfo]::InvariantCulture
$targetLufs = -20.0
$targetTruePeak = -3.0
$maxLufs = -19.0
$maxTruePeak = -2.0
$maxGainDb = 10.0
$unmeasurableLufs = -60.0
$sourceExtensions = @('.wav', '.mp3', '.flac')
$levelCachePath = Join-Path $root '.cache\audio-levels.json'

function Start-Ffmpeg([string[]]$Arguments) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = 'ffmpeg'
    $info.Arguments = ($Arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + $_.Replace('"', '\"') + '"' } else { $_ } }) -join ' '
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($info)
    @{ Process = $process; Out = $process.StandardOutput.ReadToEndAsync(); Err = $process.StandardError.ReadToEndAsync() }
}

function Wait-Ffmpeg($Job) {
    $Job.Process.WaitForExit()
    @{ ExitCode = $Job.Process.ExitCode; Out = $Job.Out.Result; Err = $Job.Err.Result }
}

function Invoke-Ffmpeg([string[]]$Arguments) {
    Wait-Ffmpeg (Start-Ffmpeg $Arguments)
}

function Read-Decibels([string]$Text, [string]$Pattern) {
    $match = [regex]::Match($Text, $Pattern)
    if (-not $match.Success) { return [double]::NaN }
    if ($match.Groups[1].Value -eq '-inf') { return [double]::NegativeInfinity }
    [double]::Parse($match.Groups[1].Value, $culture)
}

function Format-Decibels([double]$Value) {
    $Value.ToString('0.0', $culture)
}

function Get-RelativePath($File) {
    $File.FullName.Substring($root.Length + 1).Replace('\', '/')
}

function Get-LevelArguments([string]$Path, [string]$Filter) {
    $chain = (@($Filter, 'ebur128=peak=true:framelog=quiet') | Where-Object { $_ }) -join ','
    @('-nostats', '-hide_banner', '-i', $Path, '-vn', '-af', $chain, '-f', 'null', '-')
}

function Read-Level($Result, [string]$Path) {
    if ($Result.ExitCode -ne 0) { throw "ffmpeg could not read ${Path}: $($Result.Err)" }
    $summary = $Result.Err.Substring([Math]::Max(0, $Result.Err.LastIndexOf('Summary:')))
    $level = @{
        Lufs = Read-Decibels $summary 'I:\s+(-inf|-?[\d.]+) LUFS'
        TruePeak = Read-Decibels $summary 'Peak:\s+(-inf|-?[\d.]+) dBFS'
    }
    if ([double]::IsNaN($level.Lufs) -or [double]::IsNaN($level.TruePeak)) { throw "Could not measure the loudness of $Path" }
    $level
}

function Read-LevelCache {
    $cache = @{}
    if (Test-Path -LiteralPath $levelCachePath) {
        foreach ($entry in (Get-Content -LiteralPath $levelCachePath -Raw | ConvertFrom-Json).PSObject.Properties) {
            $cache[$entry.Name] = @{ Lufs = [double]::Parse($entry.Value.Lufs, $culture); TruePeak = [double]::Parse($entry.Value.TruePeak, $culture) }
        }
    }
    $cache
}

function Write-LevelCache($Cache) {
    $data = [ordered]@{}
    foreach ($hash in ($Cache.Keys | Sort-Object)) {
        $data[$hash] = [ordered]@{ Lufs = $Cache[$hash].Lufs.ToString('R', $culture); TruePeak = $Cache[$hash].TruePeak.ToString('R', $culture) }
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $levelCachePath -Parent) | Out-Null
    $data | ConvertTo-Json | Set-Content -LiteralPath $levelCachePath -Encoding utf8
}

function Measure-Sounds($Files) {
    $cached = Read-LevelCache
    $current = @{}
    $levels = @{}
    $hashes = @{}
    $pending = @(foreach ($file in $Files) {
            $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            $hashes[$file.FullName] = $hash
            if ($cached.ContainsKey($hash)) {
                $levels[$file.FullName] = $cached[$hash]
                $current[$hash] = $cached[$hash]
            } else {
                $file
            }
        })
    $batchSize = [Math]::Min(8, [Environment]::ProcessorCount)
    for ($start = 0; $start -lt $pending.Count; $start += $batchSize) {
        $batch = @($pending[$start..([Math]::Min($start + $batchSize, $pending.Count) - 1)])
        $jobs = @($batch | ForEach-Object { @{ File = $_; Job = Start-Ffmpeg (Get-LevelArguments $_.FullName '') } })
        foreach ($entry in $jobs) {
            $level = Read-Level (Wait-Ffmpeg $entry.Job) $entry.File.FullName
            $levels[$entry.File.FullName] = $level
            $current[$hashes[$entry.File.FullName]] = $level
        }
    }
    if ($pending.Count -gt 0 -or $current.Count -ne $cached.Count) { Write-LevelCache $current }
    $levels
}

function Get-Problems($File, $Levels) {
    if ($File.Extension -ne '.ogg') { return 'not prepared' }
    $level = $Levels[$File.FullName]
    if ($level.Lufs -gt $unmeasurableLufs -and $level.Lufs -gt $maxLufs) {
        'integrated loudness {0} LUFS is above {1}' -f (Format-Decibels $level.Lufs), (Format-Decibels $maxLufs)
    }
    if ($level.TruePeak -gt $maxTruePeak) {
        'true peak {0} dBTP is above {1}' -f (Format-Decibels $level.TruePeak), (Format-Decibels $maxTruePeak)
    }
}

function Get-ToneFilter([string]$Path) {
    $rms = 'astats=measure_overall=RMS_level:measure_perchannel=none'
    $full = Start-Ffmpeg @('-nostats', '-hide_banner', '-i', $Path, '-vn', '-af', $rms, '-f', 'null', '-')
    $high = Start-Ffmpeg @('-nostats', '-hide_banner', '-i', $Path, '-vn', '-af', "highpass=f=4000:poles=2,highpass=f=4000:poles=2,$rms", '-f', 'null', '-')
    $spectrum = Start-Ffmpeg @('-nostats', '-hide_banner', '-t', '20', '-i', $Path, '-vn', '-af', 'aformat=channel_layouts=mono,aspectralstats=measure=centroid:win_size=2048,ametadata=mode=print:file=-', '-f', 'null', '-')
    $rmsPattern = 'RMS level dB:\s*(-inf|-?[\d.]+)'
    $highFrequency = (Read-Decibels (Wait-Ffmpeg $high).Err $rmsPattern) - (Read-Decibels (Wait-Ffmpeg $full).Err $rmsPattern)
    $centroids = @([regex]::Matches((Wait-Ffmpeg $spectrum).Out, 'aspectralstats\.1\.centroid=(-?[\d.]+)') | ForEach-Object { [double]::Parse($_.Groups[1].Value, $culture) })
    $centroid = if ($centroids.Count -gt 0) { ($centroids | Measure-Object -Average).Average } else { 0 }
    if ($highFrequency -ge -9 -or $centroid -ge 4000) { return @{ Name = 'strong'; Filter = 'highshelf=f=4000:g=-8,lowpass=f=10000:poles=2' } }
    if ($centroid -ge 3000) { return @{ Name = 'mild'; Filter = 'highshelf=f=5000:g=-4,lowpass=f=12000:poles=2' } }
    @{ Name = 'none'; Filter = '' }
}

function Convert-Sound($File) {
    $tone = Get-ToneFilter $File.FullName
    $before = Read-Level (Invoke-Ffmpeg (Get-LevelArguments $File.FullName $tone.Filter)) $File.FullName
    $gain = $targetTruePeak - $before.TruePeak
    if ($before.Lufs -gt $unmeasurableLufs) { $gain = [Math]::Min($gain, $targetLufs - $before.Lufs) }
    $gain = [Math]::Min($gain, $maxGainDb)
    $destination = [IO.Path]::ChangeExtension($File.FullName, '.ogg')
    $temporary = "$destination.tmp"
    try {
        for ($attempt = 1; ; $attempt++) {
            $chain = (@($tone.Filter, ('volume={0}dB' -f $gain.ToString('0.00', $culture)), 'aresample=44100') | Where-Object { $_ }) -join ','
            $encoded = Invoke-Ffmpeg @('-nostats', '-hide_banner', '-y', '-i', $File.FullName, '-vn', '-af', $chain, '-c:a', 'libvorbis', '-q:a', '5', '-f', 'ogg', $temporary)
            if ($encoded.ExitCode -ne 0) { throw "ffmpeg could not encode $($File.FullName): $($encoded.Err)" }
            $after = Read-Level (Invoke-Ffmpeg (Get-LevelArguments $temporary '')) $temporary
            $excess = $after.TruePeak - $maxTruePeak
            if ($after.Lufs -gt $unmeasurableLufs) { $excess = [Math]::Max($excess, $after.Lufs - $maxLufs) }
            if ($excess -le 0) { break }
            if ($attempt -eq 3) { throw "Could not bring $(Get-RelativePath $File) within the loudness limits" }
            $gain -= $excess + 0.5
        }
        Move-Item -LiteralPath $temporary -Destination $destination -Force
    } finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
    if ($File.FullName -ne $destination) { Remove-Item -LiteralPath $File.FullName -Force }
    [pscustomobject]@{
        Sound = (Get-RelativePath $File)
        Tone = $tone.Name
        GainDb = Format-Decibels $gain
        Lufs = if ($after.Lufs -gt $unmeasurableLufs) { Format-Decibels $after.Lufs } else { 'short' }
        TruePeak = Format-Decibels $after.TruePeak
    }
}

$sounds = @(if (Test-Path -LiteralPath $soundsRoot) {
        Get-ChildItem -LiteralPath $soundsRoot -Recurse -File |
            Where-Object { $sourceExtensions -contains $_.Extension -or $_.Extension -eq '.ogg' } |
            Sort-Object FullName
    })
if ($sounds.Count -eq 0) { return }
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    throw 'ffmpeg is required for the sounds in assets/sounds. Install ffmpeg 5 or later, for example with: winget install Gyan.FFmpeg'
}

$levels = Measure-Sounds @($sounds | Where-Object { $_.Extension -eq '.ogg' })
$unsafe = @($sounds | Where-Object { @(Get-Problems $_ $levels).Count -gt 0 })

if ($Check) {
    foreach ($sound in $unsafe) {
        Write-Host ('{0}: {1}' -f (Get-RelativePath $sound), (@(Get-Problems $sound $levels) -join '; '))
    }
    if ($unsafe.Count -gt 0) { throw "$($unsafe.Count) sound(s) are not safe to upload. Run ./scripts/prepare-audio.ps1." }
    return
}

$prepared = @(foreach ($sound in $unsafe) { Convert-Sound $sound })
if ($prepared.Count -gt 0) { $prepared | Format-Table -AutoSize | Out-String -Width 200 | Write-Host }
Write-Host "Prepared $($prepared.Count) sound(s); $($sounds.Count - $prepared.Count) already safe."
