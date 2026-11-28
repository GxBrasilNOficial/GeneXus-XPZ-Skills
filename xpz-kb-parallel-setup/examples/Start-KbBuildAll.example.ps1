#requires -Version 7.4

<#
.SYNOPSIS
Wrapper local sanitizado para o build completo (BuildAll) de uma pasta paralela de KB.

.DESCRIPTION
Repassa ao motor compartilhado Invoke-GeneXusKbBuildAll.ps1 sempre com -ParallelKbRoot.
A pasta da rodada (buildall.msbuild, logs do MSBuild e probe) vai para
<ParallelKbRoot>\Temp\xpz-msbuild-build\. Sem -WorkingDirectory e -LogPath, a rodada usa
<ParallelKbRoot>\Temp\xpz-build-<data-hora>-<id>\ e build-all.log nessa pasta.

Escopo deliberadamente mínimo: cobre o caminho comum de build. Para -FailIfReorg,
-DoNotExecuteReorg, -ForceRebuild, watcher (-StartWatcher) ou o modo desacoplado, chame o
motor diretamente, sempre com -ParallelKbRoot.

Se a raiz paralela não existir, estiver sob Program Files (x86) ou apontar para arquivo, o
motor bloqueia com exit 46 e causeId parallel-kb-root-invalid, sem criar pasta.

.PARAMETER KbPath
Caminho da KB nativa a ser buildada.

.PARAMETER ParallelKbRoot
Raiz desta pasta paralela (a que contém ObjetosDaKbEmXml). Obrigatória; precisa existir.

.PARAMETER WorkingDirectory
Opcional. Diretório de execução do build. Padrão: <ParallelKbRoot>\Temp\xpz-build-<data-hora>-<id>.

.PARAMETER LogPath
Opcional. Arquivo de resultado JSON. Padrão: <WorkingDirectory>\build-all.log.

.PARAMETER EnvironmentName
Opcional. Environment de deploy, obrigatório quando kb_environment_count > 1.

.PARAMETER KbMetadataPath
Opcional. Metadado alternativo. Sem ele, o motor lê kb-source-metadata.md da pasta paralela.

.PARAMETER SharedSkillsRoot
Raiz local do repositório GeneXus-XPZ-Skills. Ajuste ao caminho da máquina.

.EXAMPLE
pwsh -NoProfile -File .\Start-KbBuildAll.ps1 -KbPath 'C:\KBs\MinhaKB' -ParallelKbRoot 'C:\Dev\Prod\MinhaKB' -EnvironmentName 'NETPostgreSQL'
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$KbPath,

    [Parameter(Mandatory = $true)]
    [string]$ParallelKbRoot,

    [string]$WorkingDirectory,

    [string]$LogPath,

    [string]$EnvironmentName,

    [string]$KbMetadataPath,

    [string]$SharedSkillsRoot = 'C:\CAMINHO\PARA\GeneXus-XPZ-Skills'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$enginePath = Join-Path $SharedSkillsRoot 'scripts\Invoke-GeneXusKbBuildAll.ps1'
if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
    throw "Motor de build nao encontrado: $enginePath. Ajuste -SharedSkillsRoot ao caminho local do GeneXus-XPZ-Skills."
}

if ([string]::IsNullOrWhiteSpace($WorkingDirectory)) {
    $runId = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + ([guid]::NewGuid().ToString('N').Substring(0, 8))
    $WorkingDirectory = Join-Path $ParallelKbRoot ('Temp\xpz-build-' + $runId)
}

if ([string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath = Join-Path $WorkingDirectory 'build-all.log'
}

$engineArgs = @(
    '-NoProfile', '-File', $enginePath,
    '-KbPath', $KbPath,
    '-ParallelKbRoot', $ParallelKbRoot,
    '-WorkingDirectory', $WorkingDirectory,
    '-LogPath', $LogPath
)
if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) {
    $engineArgs += @('-EnvironmentName', $EnvironmentName)
}
if (-not [string]::IsNullOrWhiteSpace($KbMetadataPath)) {
    $engineArgs += @('-KbMetadataPath', $KbMetadataPath)
}

& pwsh @engineArgs
exit $LASTEXITCODE
