param([Parameter(Mandatory = $true)][string]$Definitions)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$problems = New-Object Collections.Generic.List[string]
$longOpen = [regex]'\G\[(=*)\['
$identifier = [regex]'\G[A-Za-z_][A-Za-z0-9_]*'
$createCall = [regex]'\bcreate\(\s*"(\w+)"\s*\)\(\s*\{'
$changedCall = [regex]'\bchanged\(\s*"(\w+)"'
$propsType = [regex]'export type Props = \{'
$relativeRequire = [regex]'local (\w+) = require\((script(?:\.\w+)+)\)'

$parents = @{}
$ownMembers = @{}
$declaring = $null
foreach ($line in [IO.File]::ReadAllLines($Definitions)) {
    if ($line -match '^declare extern type (\w+)(?: extends (\w+))? with$') {
        $declaring = $Matches[1]
        $parents[$declaring] = $Matches[2]
        $ownMembers[$declaring] = New-Object 'Collections.Generic.HashSet[string]'
    } elseif ($line -eq 'end') {
        $declaring = $null
    } elseif ($declaring -and $line -match '^\t(\w+): ') {
        [void]$ownMembers[$declaring].Add($Matches[1])
    }
}

$memberCache = @{}
function Get-Members([string]$className) {
    if (-not $memberCache.ContainsKey($className)) {
        $members = New-Object 'Collections.Generic.HashSet[string]'
        $isInstance = $false
        $current = $className
        while ($current -and $ownMembers.ContainsKey($current)) {
            $members.UnionWith($ownMembers[$current])
            if ($current -eq 'Instance') { $isInstance = $true }
            $current = $parents[$current]
        }
        if ($isInstance) { $memberCache[$className] = $members } else { $memberCache[$className] = $null }
    }
    $cached = $memberCache[$className]
    if ($null -eq $cached) { return $null }
    return , $cached
}

function Skip-Literal([string]$text, [int]$at) {
    $start = $at
    if ($text[$at] -eq '-') {
        if ($at + 1 -ge $text.Length -or $text[$at + 1] -ne '-') { return $at }
        $start = $at + 2
    }
    if ($text[$start] -eq '[') {
        $long = $longOpen.Match($text, $start)
        if ($long.Success) {
            $close = $text.IndexOf("]$($long.Groups[1].Value)]", $long.Index + $long.Length)
            return $(if ($close -lt 0) { $text.Length } else { $close + $long.Groups[1].Length + 2 })
        }
    }
    if ($start -ne $at) {
        $newline = $text.IndexOf("`n", $start)
        return $(if ($newline -lt 0) { $text.Length } else { $newline })
    }
    $quote = $text[$at]
    if ($quote -eq '"' -or $quote -eq "'" -or $quote -eq '`') {
        $next = $at + 1
        while ($next -lt $text.Length -and $text[$next] -ne $quote) {
            if ($text[$next] -eq '\') { $next++ }
            $next++
        }
        return $next + 1
    }
    return $at
}

function Read-Fields([string]$text, [int]$open, [string]$separator) {
    $fields = New-Object Collections.Generic.List[object]
    $depth = 0
    $expectKey = $false
    $at = $open
    while ($at -lt $text.Length) {
        $char = $text[$at]
        if ($char -eq '-' -or $char -eq '[' -or $char -eq '"' -or $char -eq "'" -or $char -eq '`') {
            $skipped = Skip-Literal $text $at
            if ($skipped -ne $at) {
                $expectKey = $false
                $at = $skipped
                continue
            }
        }
        if ($char -eq '{' -or $char -eq '(' -or $char -eq '[') {
            $depth++
            $expectKey = $depth -eq 1
        } elseif ($char -eq '}' -or $char -eq ')' -or $char -eq ']') {
            $depth--
            $expectKey = $false
            if ($depth -eq 0) { break }
        } elseif ($depth -eq 1 -and ($char -eq ',' -or $char -eq ';')) {
            $expectKey = $true
        } elseif ($expectKey -and -not [char]::IsWhiteSpace($char)) {
            $expectKey = $false
            $name = $identifier.Match($text, $at)
            if ($name.Success) {
                $after = $name.Index + $name.Length
                while ($after -lt $text.Length -and [char]::IsWhiteSpace($text[$after])) { $after++ }
                $isField = $after -lt $text.Length -and $text[$after] -eq $separator
                if ($isField -and $separator -eq '=' -and $after + 1 -lt $text.Length -and $text[$after + 1] -eq '=') {
                    $isField = $false
                }
                if ($isField) { $fields.Add(@($name.Value, $at)) }
                $at = $after
                continue
            }
        }
        $at++
    }
    return @{ Fields = $fields; End = $at }
}

function Get-ModulePath([string]$file) {
    $relative = $file.Substring($root.Length + 1).Replace('\', '/')
    $withoutExtension = $relative -replace '\.luau?$', ''
    return $withoutExtension -replace '/init$', ''
}

function Get-Line([string]$text, [int]$at) {
    return $text.Substring(0, $at).Split("`n").Count
}

$files = @(Get-ChildItem -LiteralPath (Join-Path $root 'src') -Recurse -File -Include '*.luau', '*.lua' |
        Where-Object { $_.FullName -notlike (Join-Path $root 'src\shared\Assets\*') } |
        Sort-Object FullName)
$sources = @{}
$propsByModule = @{}
foreach ($file in $files) {
    $text = [IO.File]::ReadAllText($file.FullName)
    $sources[$file.FullName] = $text
    $declaration = $propsType.Match($text)
    if ($declaration.Success) {
        $fields = New-Object 'Collections.Generic.HashSet[string]'
        foreach ($field in (Read-Fields $text ($declaration.Index + $declaration.Length - 1) ':').Fields) {
            [void]$fields.Add($field[0])
        }
        $propsByModule[(Get-ModulePath $file.FullName)] = $fields
    }
}

foreach ($file in $files) {
    $text = $sources[$file.FullName]
    $name = $file.FullName.Substring($root.Length + 1).Replace('\', '/')
    $regions = New-Object Collections.Generic.List[object]

    foreach ($match in $createCall.Matches($text)) {
        $className = $match.Groups[1].Value
        $open = $match.Index + $match.Length - 1
        $members = Get-Members $className
        $table = Read-Fields $text $open '='
        $regions.Add(@($open, $table.End, $className, $members))
        if ($null -eq $members) {
            $problems.Add("${name}:$(Get-Line $text $match.Index): create(`"$className`") is not a Roblox Instance class")
            continue
        }
        foreach ($field in $table.Fields) {
            if (-not $members.Contains($field[0])) {
                $problems.Add("${name}:$(Get-Line $text $field[1]): $className has no property or event '$($field[0])'")
            } elseif ($field[0] -eq 'TextScaled') {
                $problems.Add("${name}:$(Get-Line $text $field[1]): TextScaled re-fits and re-wraps text whenever a size changes; use a Theme.TextSize (see docs/agents/ui.md)")
            }
        }
    }

    foreach ($match in $changedCall.Matches($text)) {
        $owner = $null
        foreach ($region in $regions) {
            if ($region[0] -lt $match.Index -and $match.Index -lt $region[1] -and ($null -eq $owner -or $region[0] -gt $owner[0])) {
                $owner = $region
            }
        }
        if ($owner -and $owner[3] -and -not $owner[3].Contains($match.Groups[1].Value)) {
            $problems.Add("${name}:$(Get-Line $text $match.Index): $($owner[2]) has no property '$($match.Groups[1].Value)' to watch with changed")
        }
    }

    $modulePath = Get-ModulePath $file.FullName
    foreach ($import in $relativeRequire.Matches($text)) {
        $target = $modulePath
        foreach ($segment in ($import.Groups[2].Value -split '\.' | Select-Object -Skip 1)) {
            $target = if ($segment -eq 'Parent') { $target.Substring(0, $target.LastIndexOf('/')) } else { "$target/$segment" }
        }
        $fields = $propsByModule[$target]
        if ($null -eq $fields) { continue }
        $local = $import.Groups[1].Value
        foreach ($call in [regex]::Matches($text, "(?<![\w.:])$local\(\s*\{")) {
            foreach ($field in (Read-Fields $text ($call.Index + $call.Length - 1) '=').Fields) {
                if (-not $fields.Contains($field[0])) {
                    $problems.Add("${name}:$(Get-Line $text $field[1]): $local has no prop '$($field[0])' (see its Props type in $target)")
                }
            }
        }
    }
}

if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Host $_ }
    throw "UI check found $($problems.Count) problem(s)"
}
