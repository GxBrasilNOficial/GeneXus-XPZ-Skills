#requires -Version 7.4

<#
.SYNOPSIS
Wrapper local sanitizado para sincronizacao incremental automatica da KB (Invoke-GeneXusIncrementalSync.ps1).

.DESCRIPTION
Repassa ao motor compartilhado Invoke-GeneXusIncrementalSync.ps1 sempre com -ParallelKbRoot,
gerando logs e artefatos intermediarios em <ParallelKbRoot>\Temp\xpz-inc-sync-<data-hora>-<id>\ por padrao.
O codigo de saida do motor (ver scripts/msbuild-exit-codes.catalog.json) e devolvido sem alteracao.

Politica. O wrapper nao decide nada: sync-state.json, trava persistente pendingRenames[] (exit 47),
conferencia de GUID antes de Publish-XpzForSync, sync com -CaseSensitiveContentCompare (-ceq) e
re-verificacao de janela estavel pertencem ao motor. Pacotes gerados seguem
<KbName>_IncSync_<YYYYMMDDTHHmmss±HHmm>_a_<YYYYMMDDTHHmmss±HHmm>.xpz.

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

    [string]$SharedSkillsRoot = 'C:\Dev\Knowledge\GeneXus-XPZ-Skills',

    [string]$GeneXusDir,

    [string]$MsBuildPath,

    [string]$CscPath,

    [string]$VersionName,

    [string]$EnvironmentName,

    [string]$CatalogOverridePath,

    [string]$PhysicalKbId,

    [string]$BootstrapFromTimestampUtc,

    [switch]$BootstrapExportAll,

    [string]$ApprovedOlderOverwritePath,

    [string]$ApprovedSdtItemGuidChurnPath,

    [switch]$AllowTimestampRegression,

    [switch]$ResumePendingAttempt,

    [switch]$DiscardPendingAttempt,

    [switch]$FullScan,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$enginePath = Join-Path $SharedSkillsRoot 'scripts\Invoke-GeneXusIncrementalSync.ps1'
if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
    throw "Motor Invoke-GeneXusIncrementalSync.ps1 nao encontrado em: $enginePath"
}

$resolvedParallel = [System.IO.Path]::GetFullPath($ParallelKbRoot)
$runId = '{0}-{1}' -f ([DateTime]::Now.ToString('yyyyMMddTHHmmss')), ([Guid]::NewGuid().ToString('N').Substring(0, 8))
$effectiveWorkingDir = if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
    $WorkingDirectory
} else {
    Join-Path $resolvedParallel "Temp\xpz-inc-sync-$runId"
}
$effectiveLogPath = if (-not [string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath
} else {
    Join-Path $effectiveWorkingDir 'incremental-sync.json'
}

$forwardArgs = @{
    KbPath           = $KbPath
    ParallelKbRoot   = $resolvedParallel
    WorkingDirectory = $effectiveWorkingDir
    LogPath          = $effectiveLogPath
}

if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) { $forwardArgs.GeneXusDir = $GeneXusDir }
if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) { $forwardArgs.MsBuildPath = $MsBuildPath }
if (-not [string]::IsNullOrWhiteSpace($CscPath)) { $forwardArgs.CscPath = $CscPath }
if (-not [string]::IsNullOrWhiteSpace($VersionName)) { $forwardArgs.VersionName = $VersionName }
if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) { $forwardArgs.EnvironmentName = $EnvironmentName }
if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $forwardArgs.CatalogOverridePath = $CatalogOverridePath }
if (-not [string]::IsNullOrWhiteSpace($PhysicalKbId)) { $forwardArgs.PhysicalKbId = $PhysicalKbId }
if (-not [string]::IsNullOrWhiteSpace($BootstrapFromTimestampUtc)) { $forwardArgs.BootstrapFromTimestampUtc = $BootstrapFromTimestampUtc }
if ($BootstrapExportAll.IsPresent) { $forwardArgs.BootstrapExportAll = $true }
if (-not [string]::IsNullOrWhiteSpace($ApprovedOlderOverwritePath)) { $forwardArgs.ApprovedOlderOverwritePath = $ApprovedOlderOverwritePath }
if (-not [string]::IsNullOrWhiteSpace($ApprovedSdtItemGuidChurnPath)) { $forwardArgs.ApprovedSdtItemGuidChurnPath = $ApprovedSdtItemGuidChurnPath }
if ($AllowTimestampRegression.IsPresent) { $forwardArgs.AllowTimestampRegression = $true }
if ($ResumePendingAttempt.IsPresent) { $forwardArgs.ResumePendingAttempt = $true }
if ($DiscardPendingAttempt.IsPresent) { $forwardArgs.DiscardPendingAttempt = $true }
if ($FullScan.IsPresent) { $forwardArgs.FullScan = $true }
if ($DryRun.IsPresent) { $forwardArgs.DryRun = $true }

& pwsh -NoProfile -File $enginePath @forwardArgs
exit $LASTEXITCODE
