#requires -Version 7.4

<#
.SYNOPSIS
    Self-test mínimo para Test-XpzPackageCollision.ps1.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptPath = Join-Path $PSScriptRoot 'Test-XpzPackageCollision.ps1'
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-package-collision-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
[void](New-Item -ItemType Directory -Path $tempRoot -Force)

function Invoke-CollisionScript {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)

    $output = & pwsh -NoProfile -File $scriptPath @Arguments 2>&1
    return [pscustomobject]@{
        ExitCode = $LASTEXITCODE
        Json = (($output | Out-String) | ConvertFrom-Json)
    }
}

try {
    $frontPrefix = 'GtaP3_c34f_20260528'
    $free = Invoke-CollisionScript -Arguments @('-FrontPrefix', $frontPrefix, '-NN', '01', '-OutputDir', $tempRoot)
    if ($free.ExitCode -ne 0 -or $free.Json.status -ne 'ok' -or $free.Json.reason -ne 'COLLISION_OK') {
        throw "Rodada livre deveria retornar ok/exit 0; obtido status=$($free.Json.status) reason=$($free.Json.reason) exit=$($free.ExitCode)"
    }

    [System.IO.File]::WriteAllText((Join-Path $tempRoot "$frontPrefix`_01.import_file.xml"), '<ExportFile />')
    [System.IO.File]::WriteAllText((Join-Path $tempRoot "$frontPrefix`_02.import_file.xml"), '<ExportFile />')

    $collision = Invoke-CollisionScript -Arguments @('-FrontPrefix', $frontPrefix, '-NN', '01', '-OutputDir', $tempRoot)
    if ($collision.ExitCode -ne 20 -or $collision.Json.status -ne 'bloqueado' -or $collision.Json.reason -ne 'PACKAGE_ROUND_COLLISION') {
        throw "Colisao deveria retornar bloqueado/exit 20; obtido status=$($collision.Json.status) reason=$($collision.Json.reason) exit=$($collision.ExitCode)"
    }
    if ($collision.Json.nextFreeNN -ne '03' -or $collision.Json.nextFreeRound -ne 3) {
        throw "Colisao deveria sugerir proximo NN 03; obtido nextFreeNN=$($collision.Json.nextFreeNN) nextFreeRound=$($collision.Json.nextFreeRound)"
    }

    $pathAlias = Invoke-CollisionScript -Arguments @('-Path', (Join-Path $tempRoot "$frontPrefix`_03.import_file.xml"))
    if ($pathAlias.ExitCode -ne 0 -or $pathAlias.Json.status -ne 'ok' -or $pathAlias.Json.requestedNN -ne '03') {
        throw "Alias -Path deveria aceitar pacote livre _03; obtido status=$($pathAlias.Json.status) nn=$($pathAlias.Json.requestedNN) exit=$($pathAlias.ExitCode)"
    }

    # Caminho relativo resolve pela localização do PowerShell. A pasta de mesmo
    # nome no CWD do processo está vazia e daria COLLISION_OK indevido.
    $relativePsDir = Join-Path $tempRoot 'ps'
    $relativeCwdDir = Join-Path $tempRoot 'cwd'
    [void](New-Item -ItemType Directory -Path (Join-Path $relativePsDir 'pac'), (Join-Path $relativeCwdDir 'pac') -Force)
    $relativePackage = "pac/$frontPrefix`_01.import_file.xml"
    [System.IO.File]::WriteAllText((Join-Path $relativePsDir $relativePackage), '<ExportFile />')
    $originalProcessCwd = [System.IO.Directory]::GetCurrentDirectory()
    Push-Location -LiteralPath $relativePsDir
    try {
        [System.IO.Directory]::SetCurrentDirectory($relativeCwdDir)
        $relative = (& $scriptPath -PackagePath $relativePackage | Out-String) | ConvertFrom-Json
        $relativeExitCode = $LASTEXITCODE
    } finally {
        [System.IO.Directory]::SetCurrentDirectory($originalProcessCwd)
        Pop-Location
    }
    if ($relativeExitCode -ne 20 -or $relative.reason -ne 'PACKAGE_ROUND_COLLISION') {
        throw "Caminho relativo deveria detectar a colisao na localizacao do PowerShell; obtido status=$($relative.status) reason=$($relative.reason) exit=$relativeExitCode"
    }

    Write-Output 'OK: Test-XpzPackageCollisionSelfTest.ps1'
    exit 0
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
