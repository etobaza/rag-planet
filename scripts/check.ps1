$ErrorActionPreference = 'Stop'

function Invoke-Tool([string]$Failure, [scriptblock]$Command) {
    $ErrorActionPreference = 'Continue'
    & $Command 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { throw $Failure }
}

Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (-not (Test-Path -LiteralPath Packages)) {
        throw 'Project is not installed. Run ./scripts/install.ps1 first.'
    }
    $definitionsUrl = 'https://luau-lsp.pages.dev/type-definitions/globalTypes.PluginSecurity.d.luau'
    $downloadedDefinitions = '.cache\globalTypes.PluginSecurity.d.luau'
    $definitions = Get-ChildItem -Path "$env:APPDATA\*\User\globalStorage\johnnymorganz.luau-lsp\globalTypes.*.d.luau", $downloadedDefinitions -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $definitions -or $definitions.LastWriteTime -lt (Get-Date).AddDays(-7)) {
        try {
            New-Item -ItemType Directory -Force .cache | Out-Null
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri $definitionsUrl -OutFile "$downloadedDefinitions.part"
            Move-Item -Force "$downloadedDefinitions.part" $downloadedDefinitions
            $definitions = Get-Item -LiteralPath $downloadedDefinitions
        } catch {
            if (-not $definitions) { throw "Could not download Roblox type definitions from ${definitionsUrl}: $_" }
            Write-Warning "Could not refresh Roblox type definitions; using the copy from $($definitions.LastWriteTime)."
        }
    }
    Invoke-Tool 'StyLua formatting failed' { stylua src tests scripts/test.luau }
    Invoke-Tool 'Selene lint failed' { selene src tests scripts/test.luau }
    & "$PSScriptRoot/check-ui.ps1" -Definitions $definitions.FullName
    & "$PSScriptRoot/prepare-audio.ps1" -Check
    & "$PSScriptRoot/export-models.ps1" -Check
    & "$PSScriptRoot/check-architecture.ps1"
    Invoke-Tool 'Asset check failed. Run ./scripts/sync-assets.ps1 to upload new or changed assets.' { asphalt sync cloud --dry-run }
    Invoke-Tool 'Rojo sourcemap failed' { rojo sourcemap default.project.json --output sourcemap.json }
    Invoke-Tool 'Luau analysis failed' { luau-lsp analyze "--definitions=$($definitions.FullName)" --sourcemap=sourcemap.json ./src }
    Invoke-Tool 'Tests failed' { lune run scripts/test.luau }
} finally {
    Pop-Location
}
