$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$indexPath = Join-Path $root 'ARCHITECTURE.md'
$areaRoot = Join-Path $root 'docs\architecture'
$headings = @('Owns', 'Outside the code', 'Invariants', 'Common changes', 'Known limitations')
$maxIndexLength = 4000
$maxAreaLength = 8000
$maxLineLength = 500
$problems = New-Object Collections.Generic.List[string]
$listed = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)

if (-not (Test-Path -LiteralPath $indexPath)) { throw 'ARCHITECTURE.md is missing' }
$index = Get-Item -LiteralPath $indexPath
$areas = @(if (Test-Path -LiteralPath $areaRoot) { Get-ChildItem -LiteralPath $areaRoot -Recurse -File -Filter '*.md' | Sort-Object FullName })

foreach ($doc in @($index) + $areas) {
    $isIndex = $doc.FullName -eq $index.FullName
    $name = $doc.FullName.Substring($root.Length + 1).Replace('\', '/')
    $text = [IO.File]::ReadAllText($doc.FullName)
    $limit = if ($isIndex) { $maxIndexLength } else { $maxAreaLength }
    if ($text.Length -gt $limit) {
        $problems.Add("${name}: $($text.Length) characters, over the $limit limit. Split the area or drop what the code already shows.")
    }
    $lines = $text -split '\r?\n'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $at = "${name}:$($i + 1)"
        if ($line.Length -gt $maxLineLength) { $problems.Add("${at}: line is $($line.Length) characters, over $maxLineLength. Split it into one bullet per fact.") }
        if (-not $isIndex) {
            if ($i -eq 0 -and $line -notmatch '^# \S') { $problems.Add("${at}: an area doc starts with '# <Area>'") }
            if ($line.StartsWith('```')) { $problems.Add("${at}: no code blocks; name the module instead") }
            if ($i -gt 0 -and $line -match '^#+\s' -and ($line -notmatch '^## (.+)$' -or $headings -notcontains $Matches[1].Trim())) {
                $problems.Add("${at}: headings must be one of: ## $($headings -join ', ## ')")
            }
        }
        foreach ($match in [regex]::Matches($line, '\]\(([^)\s]+)[^)]*\)')) {
            $target = $match.Groups[1].Value
            if ($target -match '^[a-zA-Z][a-zA-Z0-9+.-]*:' -or $target.StartsWith('#')) { continue }
            $target = [Uri]::UnescapeDataString($target.Split('#')[0])
            $resolved = if ($target.StartsWith('/')) { Join-Path $root $target.TrimStart('/') } else { Join-Path $doc.DirectoryName $target }
            if (-not (Test-Path -LiteralPath $resolved)) { $problems.Add("${at}: link target $target does not exist") }
            elseif ($isIndex) { [void]$listed.Add([IO.Path]::GetFullPath($resolved)) }
        }
        foreach ($match in [regex]::Matches($line, '`((?:src|assets|scripts|docs)/[^`]+)`')) {
            $path = $match.Groups[1].Value -replace ':\d+(-\d+)?$', ''
            if ($path -match '[*<>{}]') { continue }
            if (-not (Test-Path -LiteralPath (Join-Path $root $path))) { $problems.Add("${at}: path $path does not exist") }
        }
    }
}

foreach ($area in $areas) {
    if (-not $listed.Contains($area.FullName)) {
        $problems.Add("$($area.FullName.Substring($root.Length + 1).Replace('\', '/')): not listed in ARCHITECTURE.md")
    }
}

if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Host $_ }
    throw "Architecture docs check found $($problems.Count) problem(s)"
}
