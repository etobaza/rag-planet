param([Parameter(Mandatory = $true)][string]$Path)

$ErrorActionPreference = 'Stop'
$folder = (Resolve-Path -LiteralPath $Path).Path
Get-ChildItem -LiteralPath $folder -Recurse -File -Force | Remove-Item -Force
$folders = @(Get-ChildItem -LiteralPath $folder -Recurse -Directory -Force | Sort-Object { $_.FullName.Length } -Descending)
foreach ($child in $folders + (Get-Item -LiteralPath $folder)) {
    Start-Sleep -Seconds 1
    Remove-Item -LiteralPath $child.FullName -Force
}
