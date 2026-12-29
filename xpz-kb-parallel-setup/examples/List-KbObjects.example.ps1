#requires -Version 7.4

<#
.SYNOPSIS
Wrapper local sanitizado para listagem temporal somente leitura da KB (Invoke-GeneXusKbListObjects.ps1).

.DESCRIPTION
Repassa ao motor compartilhado Invoke-GeneXusKbListObjects.ps1 sempre com -ParallelKbRoot,
gerando logs e resultados em <ParallelKbRoot>\Temp\xpz-kb-list-<data-hora>-<id>\ por padrao.
Nao modifica a KB nem o acervo. O codigo de saida do motor e devolvido sem alteracao.

Forma de chamada (processo dedicado):
  pwsh -NoProfile -NonInteractive -File <wrapper> -KbPath "<caminho-da-kb>" -ParallelKbRoot "<raiz-paralela>" ...
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$KbPath,

    [Parameter(Mandatory = $true)]
    [string]$ParallelKbRoot,

    [string]$WorkingDirectory,

    [string]$LogPath,

    [string]$OutputJsonPath,

    [string]$SharedSkillsRoot = 'C:\Dev\Knowledge\GeneXus-XPZ-Skills',

    [string]$GeneXusDir,

    [string]$MsBuildPath,

    [string]$CscPath,

    [string]$VersionName,

    [string]$EnvironmentName,

    [string]$LastUpdateInicio,

    [string]$LastUpdateFim,

    [string]$TimestampInicio,

    [string]$TimestampFim,

    [string]$Type,

    [string]$Module,

    [string]$Pattern,

    [string]$CatalogOverridePath,

    [switch]$VerboseLog
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$enginePath = Join-Path $SharedSkillsRoot 'scripts\Invoke-GeneXusKbListObjects.ps1'
if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
    throw "Motor Invoke-GeneXusKbListObjects.ps1 nao encontrado em: $enginePath"
}

$resolvedParallel = [System.IO.Path]::GetFullPath($ParallelKbRoot)
$runId = '{0}-{1}' -f ([DateTime]::Now.ToString('yyyyMMddTHHmmss')), ([Guid]::NewGuid().ToString('N').Substring(0, 8))
$effectiveWorkingDir = if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
    $WorkingDirectory
} else {
    Join-Path $resolvedParallel "Temp\xpz-kb-list-$runId"
}
$effectiveLogPath = if (-not [string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath
} else {
    Join-Path $effectiveWorkingDir 'list-objects.json'
}

$forwardArgs = @{
    KbPath           = $KbPath
    ParallelKbRoot   = $resolvedParallel
    WorkingDirectory = $effectiveWorkingDir
    LogPath          = $effectiveLogPath
}

if (-not [string]::IsNullOrWhiteSpace($OutputJsonPath)) { $forwardArgs.OutputJsonPath = $OutputJsonPath }
if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) { $forwardArgs.GeneXusDir = $GeneXusDir }
if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) { $forwardArgs.MsBuildPath = $MsBuildPath }
if (-not [string]::IsNullOrWhiteSpace($CscPath)) { $forwardArgs.CscPath = $CscPath }
if (-not [string]::IsNullOrWhiteSpace($VersionName)) { $forwardArgs.VersionName = $VersionName }
if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) { $forwardArgs.EnvironmentName = $EnvironmentName }
if (-not [string]::IsNullOrWhiteSpace($LastUpdateInicio)) { $forwardArgs.LastUpdateInicio = $LastUpdateInicio }
if (-not [string]::IsNullOrWhiteSpace($LastUpdateFim)) { $forwardArgs.LastUpdateFim = $LastUpdateFim }
if (-not [string]::IsNullOrWhiteSpace($TimestampInicio)) { $forwardArgs.TimestampInicio = $TimestampInicio }
if (-not [string]::IsNullOrWhiteSpace($TimestampFim)) { $forwardArgs.TimestampFim = $TimestampFim }
if (-not [string]::IsNullOrWhiteSpace($Type)) { $forwardArgs.Type = $Type }
if (-not [string]::IsNullOrWhiteSpace($Module)) { $forwardArgs.Module = $Module }
if (-not [string]::IsNullOrWhiteSpace($Pattern)) { $forwardArgs.Pattern = $Pattern }
if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $forwardArgs.CatalogOverridePath = $CatalogOverridePath }
if ($VerboseLog.IsPresent) { $forwardArgs.VerboseLog = $true }

& pwsh -NoProfile -File $enginePath @forwardArgs
exit $LASTEXITCODE
