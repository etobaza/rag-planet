$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    & git config core.hooksPath .githooks
    if ($LASTEXITCODE -ne 0) { throw 'Setting the Git hooks path failed' }
    & rokit install
    if ($LASTEXITCODE -ne 0) { throw 'Rokit install failed' }
    & wally install
    if ($LASTEXITCODE -ne 0) { throw 'Wally install failed' }
    & rojo sourcemap default.project.json --output sourcemap.json
    if ($LASTEXITCODE -ne 0) { throw 'Rojo sourcemap failed' }
    & wally-package-types --sourcemap sourcemap.json Packages/
    if ($LASTEXITCODE -ne 0) { throw 'Package type export failed' }
    & wally-package-types --sourcemap sourcemap.json ServerPackages/
    if ($LASTEXITCODE -ne 0) { throw 'Server package type export failed' }
} finally {
    Pop-Location
}
