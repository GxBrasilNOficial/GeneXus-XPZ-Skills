#requires -Version 7.4

<#
.SYNOPSIS
Executa exportação de XPZ via MSBuild com parâmetros explícitos.

.DESCRIPTION
Implementa a etapa de exportação simples da frente experimental: reaproveita
o probe Test-GeneXusMsBuildSetup.ps1, abre a KB em modo headless controlado,
posiciona versão e Environment quando informados, executa a task Export com
parâmetros explícitos e fecha a KB. O script não executa importação.

.EXAMPLE
pwsh -NoProfile -File scripts/Invoke-GeneXusXpzExport.ps1 -KbPath "C:\GxModels\MinhaKb" -XpzPath "<pasta-de-trabalho>\wpObjeto.xpz" -WorkingDirectory "<pasta-de-trabalho>\gx-export" -LogPath "<pasta-de-trabalho>\gx-export\export.json" -ObjectList "WebPanel:wpObjeto" -ParallelKbRoot "C:\Dev\Prod\MinhaKbParalela" -DependencyType "None" -ReferenceType "None"

Exportação seletiva/cirúrgica de um objeto. Use DependencyType=None e
ReferenceType=None quando a intenção for gerar pacote contendo somente os
objetos listados; o inventário pós-export continua obrigatório.

.PARAMETER KbPath
Caminho da KB a ser usada na exportação.

.PARAMETER XpzPath
Caminho do arquivo XPZ de saída.

.PARAMETER WorkingDirectory
Diretório de trabalho desta execução: validado e criado pelo probe e registrado como metadado. Não define onde ficam os artefatos da rodada (ver -ParallelKbRoot).

.PARAMETER LogPath
Caminho completo do log JSON desta execução.

.PARAMETER GeneXusDir
Caminho explícito da instalação do GeneXus. Quando omitido, usa fallback do probe.

.PARAMETER MsBuildPath
Caminho explícito do MSBuild.exe. Quando omitido, usa fallback do probe.

.PARAMETER VersionName
Nome opcional da versão a posicionar antes da exportação.

.PARAMETER EnvironmentName
Nome opcional do Environment a posicionar antes da exportação.

.PARAMETER ObjectList
Lista explícita de objetos a exportar, quando ExportAll não estiver habilitado.
Nome canônico do contrato de seleção de objeto. Aceita uma string única (lista
separada por vírgula) ou um array de strings; itens vazios são descartados.
Alias aceito: -ObjectNames.

.PARAMETER DependencyType
Valor explícito para DependencyType. Em exportação seletiva/cirúrgica com
ObjectList cujo objetivo seja conter somente os objetos listados, use "None".
Valores além de "None" e o default formal quando omitido devem ser confirmados
na instalação antes de uso operacional.

.PARAMETER ReferenceType
Valor explícito para ReferenceType. Em exportação seletiva/cirúrgica com
ObjectList cujo objetivo seja conter somente os objetos listados, use "None".
Valores além de "None" e o default formal quando omitido devem ser confirmados
na instalação antes de uso operacional.

.PARAMETER ExportKbInfo
Valor para ExportKBInfo. Default: true (exportação seletiva e completa), para que o
bloco Source do XPZ saia com a identidade da KB (kb, username, UNCPath, Version).
O default só vale quando a task Export expõe ExportKBInfo; se ela expuser apenas
ExportKBProperties, ou nenhuma das duas, o default é rebaixado para false com aviso
em warnings, sem bloquear. Valor explícito nunca é rebaixado: true explícito sem
nenhuma das duas propriedades bloqueia com exit 34. Use false explícito para XPZ
que será compartilhado sem usuário e caminho UNC da máquina.

.PARAMETER ExportAll
Valor explícito para ExportAll. Default: false.

.PARAMETER FullExport
Atalho ergonômico para exportação full. Equivale a ExportAll=true.

.PARAMETER VerboseLog
Amplia o detalhamento gravado no log sem alterar o resultado lógico.

.PARAMETER MonitorLogPath
Caminho opcional do log gravado por Watch-GeneXusMsBuildLog.ps1.

.PARAMETER StartWatcher
Switch. Quando presente, o próprio wrapper dispara Watch-GeneXusMsBuildLog.ps1 antes
de iniciar o MSBuild. Requer -MonitorLogPath.

.PARAMETER ParallelKbRoot
Raiz da pasta paralela da KB (onde existem ObjetosDaKbEmXml e KbIntelligence). Define a pasta da rodada: <ParallelKbRoot>\Temp\xpz-msbuild-import-export\. Inexistente, sob Program Files (x86) ou arquivo: exit 46, causeId parallel-kb-root-invalid.
Obrigatório em export seletivo (-ObjectList sem ExportAll/full): resolve o SQLite do índice.
Exige as duas áreas de XPZ (XpzExportadosParaSincronizacao e XpzJaSincronizados); sem elas, ou com arquivos em XpzExportadosPelaIDE e XpzJaSincronizados vazia, exit 46, causeId parallel-kb-setup-audit-required.

.PARAMETER PublishForSync
Depois do export, copia o XPZ para XpzExportadosParaSincronizacao, só com sucesso operacional, sinais lidos e inventário consolidado. Exige -ParallelKbRoot e -XpzPath fora das áreas de XPZ; não sobrescreve. Resultado em syncPublication; publicação recusada não muda o exit do export.

.PARAMETER IndexPath
Caminho explícito do kb-intelligence.sqlite; prevalece sobre a resolução via -ParallelKbRoot.

.PARAMETER CatalogOverridePath
Override opcional de scripts/gx-object-type-catalog.override.json (senão detectado pela pasta paralela).

.PARAMETER ExpectedObjectsJsonPath
Caminho opcional de JSON (array ou objeto com propriedade objects[]) preparado a partir da
listagem de Invoke-GeneXusKbListObjects.ps1, com as identidades de todos e somente os itens
de -ObjectList. Quando informado: (1) fornece identidades vivas
da KB (tipo, nome, GUID) ao preflight de identidade, transformando homonímia de
outros tipos no índice defasado em aviso; (2) quando combinado com -PublishForSync,
confere GUID, tipo e nome dos itens esperados no inventário do XPZ ANTES de chamar
Publish-XpzForSync (bloqueia publicação se houver divergência ou ausência).

.PARAMETER WatcherIntervalSeconds
Intervalo de polling em segundos do watcher. Padrão: 5. Intervalo válido: 1-60.

.PARAMETER WatcherSilenceThresholdSeconds
Segundos sem nova linha no log antes de o watcher emitir alerta de silêncio. Padrão: 120.
Intervalo válido: 30-3600.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$KbPath,

    [Parameter(Mandatory = $true)]
    [string]$XpzPath,

    [Parameter(Mandatory = $true)]
    [string]$WorkingDirectory,

    [Parameter(Mandatory = $true)]
    [string]$LogPath,

    [string]$GeneXusDir,

    [string]$MsBuildPath,

    [string]$VersionName,

    [string]$EnvironmentName,

    [Alias('ObjectNames')]
    [string[]]$ObjectList,

    [string]$DependencyType,

    [string]$ReferenceType,

    [ValidateSet('true', 'false')]
    [string]$ExportKbInfo = 'true',

    [ValidateSet('true', 'false')]
    [string]$ExportAll = 'false',

    [switch]$FullExport,

    [switch]$VerboseLog,

    [string]$MonitorLogPath,

    [switch]$StartWatcher,

    [string]$ParallelKbRoot,

    [switch]$PublishForSync,

    [string]$IndexPath,

    [string]$CatalogOverridePath,

    [string]$ExpectedObjectsJsonPath,

    [ValidateRange(1, 60)]
    [int]$WatcherIntervalSeconds = 5,

    [ValidateRange(30, 3600)]
    [int]$WatcherSilenceThresholdSeconds = 120
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$utf8NoBomEncodingSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'Utf8NoBomEncodingSupport.ps1'
if (-not (Test-Path -LiteralPath $utf8NoBomEncodingSupportPath -PathType Leaf)) {
    throw "UTF-8 no-BOM encoding support script not found: $utf8NoBomEncodingSupportPath"
}
. $utf8NoBomEncodingSupportPath

$stderrNoiseSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusMsBuildStderrNoiseSupport.ps1'
if (-not (Test-Path -LiteralPath $stderrNoiseSupportPath -PathType Leaf)) {
    throw "Stderr noise support script not found: $stderrNoiseSupportPath"
}
. $stderrNoiseSupportPath

$activeContextSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusMsBuildActiveContextSupport.ps1'
if (-not (Test-Path -LiteralPath $activeContextSupportPath -PathType Leaf)) {
    throw "Active context support script not found: $activeContextSupportPath"
}
. $activeContextSupportPath

$logPathGateSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusMsBuildLogPathSupport.ps1'
if (-not (Test-Path -LiteralPath $logPathGateSupportPath -PathType Leaf)) {
    throw "LogPath gate support script not found: $logPathGateSupportPath"
}
. $logPathGateSupportPath

$watcherSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusMsBuildWatcherSupport.ps1'
if (-not (Test-Path -LiteralPath $watcherSupportPath -PathType Leaf)) {
    throw "Watcher support script not found: $watcherSupportPath"
}
. $watcherSupportPath

$concurrencySupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusMsBuildConcurrencySupport.ps1'
if (-not (Test-Path -LiteralPath $concurrencySupportPath -PathType Leaf)) {
    throw "Concurrency support script not found: $concurrencySupportPath"
}
. $concurrencySupportPath

$exportInventoryGovernancePath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusXpzExportInventoryGovernance.ps1'
if (-not (Test-Path -LiteralPath $exportInventoryGovernancePath -PathType Leaf)) {
    throw "Export inventory governance script not found: $exportInventoryGovernancePath"
}
. $exportInventoryGovernancePath

$categoryBSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusMsBuildCategoryBSupport.ps1'
if (-not (Test-Path -LiteralPath $categoryBSupportPath -PathType Leaf)) {
    throw "Category B support script not found: $categoryBSupportPath"
}
. $categoryBSupportPath

$preflightSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusObjectListIdentityPreflight.ps1'
if (-not (Test-Path -LiteralPath $preflightSupportPath -PathType Leaf)) {
    throw "Object list identity preflight script not found: $preflightSupportPath"
}
. $preflightSupportPath

$transferAreaSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'XpzProtectedAreaSupport.ps1'
if (-not (Test-Path -LiteralPath $transferAreaSupportPath -PathType Leaf)) {
    throw "XPZ transfer area support script not found: $transferAreaSupportPath"
}
. $transferAreaSupportPath

if ($FullExport) {
    $ExportAll = 'true'
}

# Origem do ExportKbInfo: o default (true) pode ser rebaixado na checagem de suporte
# da task Export; valor explícito do chamador nunca é rebaixado. O valor efetivo só
# é conhecido depois dessa checagem.
$exportKbInfoRequested = $ExportKbInfo
$exportKbInfoSource = 'default'
if ($PSBoundParameters.ContainsKey('ExportKbInfo')) {
    $exportKbInfoSource = 'caller'
}
$exportKbInfoEffective = $null

# Normalizacao do contrato de selecao: -ObjectList (canonico, alias -ObjectNames)
# aceita string única ou string[]. O corpo do script, a pre-validacao e a task Export
# recebem a mesma string, separada por ';'. Sob StrictMode não se pode reatribuir o
# próprio $ObjectList (a restrição [string[]] persiste), por isso a variável dedicada.
[string]$objectListSpec = ConvertTo-GeneXusExportObjectListSpec -ObjectList $ObjectList

$ProgramFilesX86 = [System.IO.Path]::GetFullPath('C:\Program Files (x86)')


function Get-FullPathSafe {
    param([string]$PathValue)

    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        return $null
    }

    return [System.IO.Path]::GetFullPath($PathValue)
}

function Test-IsUnderProgramFilesX86 {
    param([string]$PathValue)

    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        return $false
    }

    $fullPath = Get-FullPathSafe -PathValue $PathValue
    $candidate = $fullPath.TrimEnd('\')
    $root = $ProgramFilesX86.TrimEnd('\')
    return $candidate.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)
}

function ConvertTo-JsonText {
    param([object]$InputObject)

    return ($InputObject | ConvertTo-Json -Depth 8)
}

function Write-JsonLog {
    param(
        [string]$TargetLogPath,
        [string]$JsonPayload
    )

    [System.IO.File]::WriteAllText($TargetLogPath, $JsonPayload + [Environment]::NewLine, (Get-Utf8NoBomEncoding))
}

function Add-StrategyTrace {
    param([string]$Message)

    $script:StrategyTrace.Add($Message)
}

function Add-BlockingReason {
    param([string]$Reason)

    if (-not $script:BlockingReasons.Contains($Reason)) {
        $script:BlockingReasons.Add($Reason)
    }
}

function Add-WarningMessage {
    param([string]$Message)

    if (-not $script:Warnings.Contains($Message)) {
        $script:Warnings.Add($Message)
    }
}

function Add-GeneXusSubdirsToPath {
    param([string]$ResolvedGeneXusDir)

    $gxSubPathCandidates = @(
        $ResolvedGeneXusDir,
        (Join-Path $ResolvedGeneXusDir 'gxnet'),
        (Join-Path $ResolvedGeneXusDir 'gxnet\bin'),
        (Join-Path $ResolvedGeneXusDir 'gxnetcore')
    )

    $currentPathEntries = @($env:PATH -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $gxSubPathsAdded = @()
    $gxSubPathsSkipped = @()

    foreach ($candidate in $gxSubPathCandidates) {
        if (-not (Test-Path -LiteralPath $candidate -PathType Container)) {
            $gxSubPathsSkipped += $candidate
            continue
        }

        $alreadyPresent = $false
        foreach ($entry in $currentPathEntries) {
            if ([string]::Equals($entry.TrimEnd('\'), $candidate.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
                $alreadyPresent = $true
                break
            }
        }

        if (-not $alreadyPresent) {
            $gxSubPathsAdded += $candidate
            $currentPathEntries += $candidate
        }
    }

    if ($gxSubPathsAdded.Count -gt 0) {
        $env:PATH = ($gxSubPathsAdded -join ';') + ';' + $env:PATH
    }

    $script:PathEnrichment = [ordered]@{
        applied        = ($gxSubPathsAdded.Count -gt 0)
        subdirsAdded   = $gxSubPathsAdded
        subdirsSkipped = $gxSubPathsSkipped
    }

    if ($gxSubPathsSkipped.Count -gt 0) {
        Add-WarningMessage -Message ("Subdirs esperados do GeneXus ausentes em '{0}': {1}. Instalacao pode estar nao-padrao; tools internas chamadas por Process.Start sem caminho absoluto podem falhar." -f $ResolvedGeneXusDir, ($gxSubPathsSkipped -join ', '))
    }

    Add-StrategyTrace -Message ("PATH enriquecido preventivamente com subdirs do GeneXus para execucao headless de import/export: [{0}]. Subdirs ausentes: [{1}]." -f ($gxSubPathsAdded -join ', '), ($gxSubPathsSkipped -join ', '))
}

function Resolve-ProbeScriptPath {
    $scriptDirectory = Split-Path -Parent $PSCommandPath
    $probePath = Join-Path $scriptDirectory 'Test-GeneXusMsBuildSetup.ps1'
    if (-not (Test-Path -LiteralPath $probePath -PathType Leaf)) {
        throw "Probe script not found: $probePath"
    }
    return $probePath
}

function Invoke-ProbeStage {
    param([string]$ProbeLogPath)

    $probeScriptPath = Resolve-ProbeScriptPath
    $probeArgs = @{
        WorkingDirectory = $WorkingDirectory
        LogPath = $ProbeLogPath
        KbPath = $KbPath
    }

    if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) {
        $probeArgs.GeneXusDir = $GeneXusDir
    }
    if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) {
        $probeArgs.MsBuildPath = $MsBuildPath
    }
    if ($VerboseLog.IsPresent) {
        $probeArgs.VerboseLog = $true
    }

    $probeOutput = & $probeScriptPath @probeArgs
    $probeExitCode = $LASTEXITCODE
    $probeJson = ($probeOutput -join [Environment]::NewLine)
    $probeDiagnostic = $probeJson | ConvertFrom-Json -Depth 8

    return [ordered]@{
        ExitCode = $probeExitCode
        Json = $probeJson
        Diagnostic = $probeDiagnostic
    }
}

function Escape-Xml {
    param([string]$Value)

    if ($null -eq $Value) {
        return ''
    }

    return [System.Security.SecurityElement]::Escape($Value)
}

function New-ArtifactDirectory {
    param([Parameter(Mandatory = $true)][string]$BaseDirectory)
    [System.IO.Directory]::CreateDirectory($BaseDirectory) | Out-Null
    $artifactDirectory = Join-Path $BaseDirectory ('gx-export-' + [System.Guid]::NewGuid().ToString('N'))
    [System.IO.Directory]::CreateDirectory($artifactDirectory) | Out-Null
    return $artifactDirectory
}

function Validate-XpzPath {
    $resolved = Get-FullPathSafe -PathValue $XpzPath
    $parent = [System.IO.Path]::GetDirectoryName($resolved)

    if ([string]::IsNullOrWhiteSpace($parent)) {
        Add-BlockingReason -Reason ("XpzPath inválido: '{0}'." -f $resolved)
        return [ordered]@{
            Path = $resolved
            Result = 'fail'
            Detail = 'XpzPath não possui diretório pai válido.'
            ExitCode = 33
        }
    }

    if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
        Add-BlockingReason -Reason ("XpzPath inválido: '{0}'." -f $resolved)
        return [ordered]@{
            Path = $resolved
            Result = 'fail'
            Detail = 'Diretório pai do XPZ não foi encontrado.'
            ExitCode = 33
        }
    }

    if (Test-IsUnderProgramFilesX86 -PathValue $resolved) {
        Add-BlockingReason -Reason ("XpzPath dentro da árvore somente leitura: '{0}'." -f $resolved)
        return [ordered]@{
            Path = $resolved
            Result = 'fail'
            Detail = 'XPZ de saída aponta para árvore estritamente somente leitura.'
            ExitCode = 33
        }
    }

    $publishTarget = $null
    if (-not [string]::IsNullOrWhiteSpace($ParallelKbRoot)) {
        $transferAreas = Get-XpzTransferAreaState -ParallelKbRoot $ParallelKbRoot
        $publishTarget = Join-Path $transferAreas.InboxPath ([System.IO.Path]::GetFileName($resolved))
    }
    if (Test-XpzPathUnderTransferArea -CandidatePath $resolved -ParallelKbRoot $ParallelKbRoot -IndexPath $IndexPath) {
        Add-BlockingReason -Reason ("XpzPath dentro de área de XPZ da pasta paralela: '{0}'. Exportar para Temp e publicar depois de validado (-PublishForSync)." -f $resolved)
        return [ordered]@{
            Path = $resolved
            Result = 'fail'
            Detail = 'A exportação não grava direto na entrada nem no arquivo de XPZ.'
            ExitCode = 33
        }
    }

    if ($PublishForSync.IsPresent) {
        $publishProblem = $null
        if ($null -eq $publishTarget) {
            $publishProblem = '-PublishForSync exige -ParallelKbRoot.'
        } elseif ([System.IO.Path]::GetExtension($resolved) -ne '.xpz') {
            $publishProblem = '-PublishForSync exige XpzPath com extensão .xpz.'
        } elseif (Test-Path -LiteralPath $publishTarget) {
            $publishProblem = "-PublishForSync: já existe na entrada e não será sobrescrito: '$publishTarget'. Usar outro nome em -XpzPath."
        }
        if ($null -ne $publishProblem) {
            Add-BlockingReason -Reason $publishProblem
            return [ordered]@{
                Path = $resolved
                Result = 'fail'
                Detail = $publishProblem
                ExitCode = 33
            }
        }
    }

    if (Test-Path -LiteralPath $resolved -PathType Leaf) {
        Add-WarningMessage -Message ('XpzPath já existe e pode ser sobrescrito pela exportação: {0}' -f $resolved)
    }

    return [ordered]@{
        Path = $resolved
        Result = 'ok'
        Detail = 'Destino de XPZ validado.'
        ExitCode = 0
    }
}

function Validate-RequiredExportShape {
    if ([string]::IsNullOrWhiteSpace($objectListSpec) -and $ExportAll -ne 'true') {
        Add-BlockingReason -Reason 'ObjectList não foi informado e ExportAll não está habilitado.'
        return [ordered]@{
            Result = 'fail'
            Detail = 'Exportação simples requer ObjectList ou ExportAll=true.'
            ExitCode = 33
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($objectListSpec) -and $ExportAll -eq 'true') {
        Add-WarningMessage -Message 'ObjectList foi informado junto com ExportAll=true; o wrapper vai privilegiar ExportAll.'
    }

    return [ordered]@{
        Result = 'ok'
        Detail = 'Formato básico da exportação validado.'
        ExitCode = 0
    }
}

function Get-ExportTaskPropertyNames {
    param([string]$ResolvedGeneXusDir)

    $assemblyPath = Join-Path $ResolvedGeneXusDir 'Genexus.MsBuild.Tasks.dll'
    $assembly = [System.Reflection.Assembly]::LoadFrom($assemblyPath)
    $taskType = $assembly.GetType('Genexus.MsBuild.Tasks.Export')
    if ($null -eq $taskType) {
        throw "Export task type not found in assembly: $assemblyPath"
    }

    return @(
        $taskType.GetProperties([System.Reflection.BindingFlags] 'Instance,Public') |
            Select-Object -ExpandProperty Name
    )
}

function Test-ExportTaskSupportsProperty {
    param(
        [string[]]$PropertyNames,
        [string]$PropertyName
    )

    return $PropertyNames -contains $PropertyName
}

function Resolve-ExportKbInfoPropertyName {
    param([string[]]$PropertyNames)

    if ($PropertyNames -contains 'ExportKBInfo') {
        return 'ExportKBInfo'
    }

    if ($PropertyNames -contains 'ExportKBProperties') {
        return 'ExportKBProperties'
    }

    return $null
}

function New-MsBuildProjectContent {
    param(
        [string]$ResolvedGeneXusDir,
        [string]$ResolvedKbPath,
        [string]$ResolvedXpzPath,
        [string]$ResolvedObjectList,
        [string]$ResolvedDependencyType,
        [string]$ResolvedReferenceType,
        [string]$ResolvedExportKbInfoPropertyName,
        [bool]$SupportsExportAll
    )

    $targetsPath = Join-Path $ResolvedGeneXusDir 'Genexus.Tasks.targets'
    $targetsEscaped = Escape-Xml -Value $targetsPath
    $kbPathEscaped = Escape-Xml -Value $ResolvedKbPath
    $xpzEscaped = Escape-Xml -Value $ResolvedXpzPath
    $versionEscaped = Escape-Xml -Value $VersionName
    $environmentEscaped = Escape-Xml -Value $EnvironmentName
    $objectListEscaped = Escape-Xml -Value $ResolvedObjectList
    $dependencyTypeEscaped = Escape-Xml -Value $ResolvedDependencyType
    $referenceTypeEscaped = Escape-Xml -Value $ResolvedReferenceType
    $exportKbInfoEscaped = Escape-Xml -Value $ExportKbInfo
    $exportAllEscaped = Escape-Xml -Value $ExportAll

    $objectsAttribute = ''
    if (-not [string]::IsNullOrWhiteSpace($objectListEscaped)) {
        $objectsAttribute = "      Objects=""`$(ObjectList)""`r`n"
    }

    $dependencyAttribute = ''
    if (-not [string]::IsNullOrWhiteSpace($dependencyTypeEscaped)) {
        $dependencyAttribute = "      DependencyType=""`$(DependencyType)""`r`n"
    }

    $referenceAttribute = ''
    if (-not [string]::IsNullOrWhiteSpace($referenceTypeEscaped)) {
        $referenceAttribute = "      ReferenceType=""`$(ReferenceType)""`r`n"
    }

    $exportKbInfoAttribute = ''
    if (-not [string]::IsNullOrWhiteSpace($ResolvedExportKbInfoPropertyName)) {
        $exportKbInfoAttribute = "      $ResolvedExportKbInfoPropertyName=""`$(ExportKbInfo)""`r`n"
    }

    $exportAllAttribute = ''
    if ($SupportsExportAll) {
        $exportAllAttribute = "      ExportAll=""`$(ExportAll)""`r`n"
    }

    return @"
<Project ToolsVersion="Current" DefaultTargets="Run" xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <Import Project="$targetsEscaped" />

  <PropertyGroup>
    <KBPath>$kbPathEscaped</KBPath>
    <XPZPath>$xpzEscaped</XPZPath>
    <KBVersion>$versionEscaped</KBVersion>
    <KBEnvironment>$environmentEscaped</KBEnvironment>
    <ObjectList>$objectListEscaped</ObjectList>
    <DependencyType>$dependencyTypeEscaped</DependencyType>
    <ReferenceType>$referenceTypeEscaped</ReferenceType>
    <ExportKbInfo>$exportKbInfoEscaped</ExportKbInfo>
    <ExportAll>$exportAllEscaped</ExportAll>
  </PropertyGroup>

  <Target Name="CloseOnError">
    <CloseKnowledgeBase ContinueOnError="WarnAndContinue" />
  </Target>

  <Target Name="Run">
    <OpenKnowledgeBase Directory="`$(KBPath)" CaptureOutput="true">
      <Output TaskParameter="TaskOutput" PropertyName="OpenOutput" />
    </OpenKnowledgeBase>
    <GetActiveVersion CaptureOutput="true">
      <Output TaskParameter="TaskOutput" PropertyName="ActiveVersionAtOpenOutput" />
    </GetActiveVersion>
    <GetActiveEnvironment CaptureOutput="true">
      <Output TaskParameter="TaskOutput" PropertyName="ActiveEnvironmentAtOpenOutput" />
    </GetActiveEnvironment>
    <SetActiveVersion Condition="'`$(KBVersion)' != ''" VersionName="`$(KBVersion)" />
    <SetActiveEnvironment Condition="'`$(KBEnvironment)' != ''" EnvironmentName="`$(KBEnvironment)" />
    <GetActiveVersion CaptureOutput="true">
      <Output TaskParameter="TaskOutput" PropertyName="ActiveVersionOutput" />
    </GetActiveVersion>
    <GetActiveEnvironment CaptureOutput="true">
      <Output TaskParameter="TaskOutput" PropertyName="ActiveEnvironmentOutput" />
    </GetActiveEnvironment>
    <Export
      File="`$(XPZPath)"$objectsAttribute$dependencyAttribute$referenceAttribute$exportKbInfoAttribute$exportAllAttribute />
    <Message Text="__EXPORTED_FILE__=`$(XPZPath)" Importance="High" />
    <Message Text="__OPEN_OUTPUT__=`$(OpenOutput)" Importance="High" />
    <Message Text="__ACTIVE_VERSION__=`$(ActiveVersionOutput)" Importance="High" />
    <Message Text="__ACTIVE_ENVIRONMENT__=`$(ActiveEnvironmentOutput)" Importance="High" />
    <CloseKnowledgeBase />
    <OnError ExecuteTargets="CloseOnError" />
  </Target>
</Project>
"@
}

function Invoke-MsBuildFile {
    param(
        [string]$ResolvedMsBuildPath,
        [string]$MsBuildFilePath,
        [string]$StdOutPath,
        [string]$StdErrPath
    )

    $arguments = @(
        $MsBuildFilePath,
        '/nologo',
        '/verbosity:minimal',
        '/nodeReuse:false',
        '/target:Run'
    )

    Add-StrategyTrace -Message ('MSBuild acionado com alvo Run em: {0}' -f $MsBuildFilePath)
    $process = Start-Process -FilePath $ResolvedMsBuildPath -ArgumentList (ConvertTo-GeneXusProcessArgumentLine -Arguments $arguments) -WorkingDirectory (Split-Path -Parent $MsBuildFilePath) -RedirectStandardOutput $StdOutPath -RedirectStandardError $StdErrPath -NoNewWindow -PassThru -Wait
    return $process.ExitCode
}

function Read-TextFileSafe {
    param([string]$PathValue)

    if (-not (Test-Path -LiteralPath $PathValue -PathType Leaf)) {
        return ''
    }

    return [System.IO.File]::ReadAllText($PathValue)
}

function Get-MarkerValue {
    param(
        [string]$Text,
        [string]$Marker
    )

    $match = [regex]::Match($Text, [regex]::Escape($Marker) + '(.*)')
    if (-not $match.Success) {
        return $null
    }

    return $match.Groups[1].Value.Trim()
}

function Get-RegexValue {
    param(
        [string]$Text,
        [string]$Pattern
    )

    $match = [regex]::Match($Text, $Pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        return $null
    }

    return $match.Groups[1].Value.Trim()
}

function Split-NonEmptyLines {
    param([string]$Text)
    # Preserva tipagem [string[]] mesmo quando o resultado tem 0 ou 1 elemento.
    # Sem isso, o PowerShell faz unwrapping em propriedade de hashtable:
    #   0 elementos -> $null (JSON: null)
    #   1 elemento  -> string solta (JSON: string em vez de array)
    # Duas quirks distintas a tratar:
    #   - 1+ elementos: `, $result` impede o unwrapping no retorno
    #   - 0 elementos: `[string[]]$x = @()` vira `$null`; usar [string[]]::new(0) explicito
    if ([string]::IsNullOrWhiteSpace($Text)) {
        return ,([string[]]::new(0))
    }
    [string[]]$result = @($Text -split "(`r`n|`n|`r)" |
                          Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    return ,$result
}

function Get-ExportExitCode {
    param(
        [int]$MsBuildExitCode,
        [string]$ResolvedXpzPath,
        [string[]]$ExportErrors,
        [string[]]$InvalidTypesRejected
    )

    if ($MsBuildExitCode -ne 0) {
        return 41
    }

    if (-not (Test-Path -LiteralPath $ResolvedXpzPath -PathType Leaf)) {
        return 42
    }

    return (Resolve-GeneXusMsBuildCategoryBExitCode `
        -BaseExitCode 0 `
        -MsBuildExitCode $MsBuildExitCode `
        -MsBuildErrors $ExportErrors `
        -InvalidTypesRejected $InvalidTypesRejected)
}

$script:BlockingReasons = New-Object System.Collections.Generic.List[string]
$script:Warnings = New-Object System.Collections.Generic.List[string]
$script:StrategyTrace = New-Object System.Collections.Generic.List[string]
$script:PathEnrichment = [ordered]@{
    applied        = $false
    subdirsAdded   = @()
    subdirsSkipped = @()
}
$script:TimingLog = [ordered]@{}
$script:WatcherContext = New-GeneXusMsBuildWatcherContext -StartWatcherRequested $StartWatcher.IsPresent

$resolvedLogPath = Get-FullPathSafe -PathValue $LogPath

$logPathRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath $resolvedLogPath
if ($logPathRejection.rejected) {
    Write-Output (New-GeneXusMsBuildLogPathBlockJson -WrapperName 'Invoke-GeneXusXpzExport.ps1' -ResolvedLogPath $resolvedLogPath -Reason $logPathRejection.reason)
    exit 50
}
$script:TimingLog['scriptStart'] = Get-GeneXusMsBuildNowIso

try {
    $watcherParameterValidation = Test-GeneXusMsBuildWatcherParameters -StartWatcherRequested $StartWatcher.IsPresent -MonitorLogPath $MonitorLogPath
    if (-not $watcherParameterValidation.ok) {
        Add-BlockingReason -Reason $watcherParameterValidation.reason
        $blocked = [ordered]@{
            status = 'bloqueado por politica de seguranca'
            causeId = $watcherParameterValidation.causeId
            summary = $watcherParameterValidation.summary
            exitCode = 46
            stage = 'pre-export'
            requestedContext = [ordered]@{
                VersionName = $VersionName
                EnvironmentName = $EnvironmentName
                ObjectList = $objectListSpec
                ExportKbInfo = $exportKbInfoRequested
                ExportKbInfoSource = $exportKbInfoSource
                ExportKbInfoEffective = $exportKbInfoEffective
                ExportAll = $ExportAll
                StartWatcherRequested = $StartWatcher.IsPresent
            }
            resolvedPaths = [ordered]@{
                GeneXusDir = (Get-FullPathSafe -PathValue $GeneXusDir)
                MsBuildPath = (Get-FullPathSafe -PathValue $MsBuildPath)
                KbPath = (Get-FullPathSafe -PathValue $KbPath)
                XpzPath = (Get-FullPathSafe -PathValue $XpzPath)
                WorkingDirectory = (Get-FullPathSafe -PathValue $WorkingDirectory)
                LogPath = $resolvedLogPath
            }
            artifacts = [ordered]@{ ExecutionLogPath = $resolvedLogPath }
            watcherContext = $script:WatcherContext
            timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            blockingReasons = @($script:BlockingReasons)
            warnings = @($script:Warnings)
            strategyTrace = @($script:StrategyTrace)
        }
        $blockedJson = ConvertTo-JsonText -InputObject $blocked
        if (-not [string]::IsNullOrWhiteSpace($resolvedLogPath) -and -not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            $parent = [System.IO.Path]::GetDirectoryName($resolvedLogPath)
            if (-not [string]::IsNullOrWhiteSpace($parent) -and (Test-Path -LiteralPath $parent -PathType Container)) {
                Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $blockedJson
            }
        }
        Write-Output $blockedJson
        exit 46
    }

    if ($VerboseLog.IsPresent) {
        Add-StrategyTrace -Message 'VerboseLog habilitado para detalhamento adicional da exportação headless.'
    }

    $artifactBase = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot $ParallelKbRoot -RepositoryRoot (Split-Path -Parent (Split-Path -Parent $PSCommandPath)) -Family 'import-export' -IndexPath $IndexPath
    if ($artifactBase.rejected) {
        Write-Output (New-GeneXusParallelKbRootBlockJson -WrapperName 'Invoke-GeneXusXpzExport.ps1' -ParallelKbRoot $ParallelKbRoot -Reason $artifactBase.reason)
        exit 46
    }
    $artifactDirectory = New-ArtifactDirectory -BaseDirectory $artifactBase.baseDirectory
    $probeLogPath = Join-Path $artifactDirectory 'probe-stage.json'
    $script:TimingLog['probeStart'] = Get-GeneXusMsBuildNowIso
    $probeStage = Invoke-ProbeStage -ProbeLogPath $probeLogPath
    $script:TimingLog['probeEnd'] = Get-GeneXusMsBuildNowIso

    Add-StrategyTrace -Message ('Probe executado antes da exportação com exitCode {0}.' -f $probeStage.ExitCode)

    if (-not [string]::IsNullOrWhiteSpace($VersionName)) {
        Add-StrategyTrace -Message 'VersionName informado explicitamente — confirmar que o valor e identificador aceito por SetActiveVersion (obtido via GetActiveVersion), nao nome descritivo de GetVersionProperty -Name Name.'
    }
    if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) {
        Add-StrategyTrace -Message 'EnvironmentName informado explicitamente — confirmar que o valor e identificador aceito por SetActiveEnvironment (obtido via GetActiveEnvironment), nao nome descritivo de GetEnvironmentProperty -Name Name.'
    }

    if ($probeStage.ExitCode -ne 0) {
        Add-BlockingReason -Reason 'Probe não apto para prosseguir bloqueou a exportação.'
        $probeDiagnostic = $probeStage.Diagnostic
        $blocked = [ordered]@{
            status = 'não apto para prosseguir'
            summary = 'Probe bloqueou a exportação.'
            exitCode = $probeStage.ExitCode
            stage = 'probe'
            requestedContext = [ordered]@{
                VersionName = $VersionName
                EnvironmentName = $EnvironmentName
                ObjectList = $objectListSpec
                DependencyType = $DependencyType
                ReferenceType = $ReferenceType
                ExportKbInfo = $exportKbInfoRequested
                ExportKbInfoSource = $exportKbInfoSource
                ExportKbInfoEffective = $exportKbInfoEffective
                ExportAll = $ExportAll
            }
            observedContext = [ordered]@{
                ActiveVersion = $null
                ActiveEnvironment = $null
                ActiveVersionAtOpen = $null
                ActiveEnvironmentAtOpen = $null
                pathEnrichment = $script:PathEnrichment
            }
            resolvedPaths = [ordered]@{
                GeneXusDir = $probeDiagnostic.resolvedPaths.GeneXusDir
                MsBuildPath = $probeDiagnostic.resolvedPaths.MsBuildPath
                KbPath = $probeDiagnostic.resolvedPaths.KbPath
                XpzPath = (Get-FullPathSafe -PathValue $XpzPath)
                WorkingDirectory = $probeDiagnostic.resolvedPaths.WorkingDirectory
                LogPath = $resolvedLogPath
            }
            pathActions = $probeDiagnostic.pathActions
            artifacts = [ordered]@{
                ProbeLogPath = $probeLogPath
                MsBuildFilePath = $null
                StdOutPath = $null
                StdErrPath = $null
                ExecutionLogPath = $resolvedLogPath
                XpzPath = (Get-FullPathSafe -PathValue $XpzPath)
            }
            watcherContext = $script:WatcherContext
            timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            blockingReasons = @($probeDiagnostic.blockingReasons + $script:BlockingReasons)
            warnings = @($probeDiagnostic.warnings)
            strategyTrace = @($probeDiagnostic.strategyTrace + $script:StrategyTrace)
        }

        $blockedJson = ConvertTo-JsonText -InputObject $blocked
        if (-not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $blockedJson
        }
        Write-Output $blockedJson
        exit $probeStage.ExitCode
    }

    $xpzValidation = Validate-XpzPath
    $exportShapeValidation = Validate-RequiredExportShape
    if ($xpzValidation.ExitCode -ne 0 -or $exportShapeValidation.ExitCode -ne 0) {
        $exitCode = if ($xpzValidation.ExitCode -ne 0) { $xpzValidation.ExitCode } else { $exportShapeValidation.ExitCode }
        $blockedJsonObject = [ordered]@{
            status = 'não apto para prosseguir'
            summary = 'Validação prévia bloqueou a exportação.'
            exitCode = $exitCode
            stage = 'pre-validate'
            requestedContext = [ordered]@{
                VersionName = $VersionName
                EnvironmentName = $EnvironmentName
                ObjectList = $objectListSpec
                DependencyType = $DependencyType
                ReferenceType = $ReferenceType
                ExportKbInfo = $exportKbInfoRequested
                ExportKbInfoSource = $exportKbInfoSource
                ExportKbInfoEffective = $exportKbInfoEffective
                ExportAll = $ExportAll
            }
            resolvedPaths = [ordered]@{
                GeneXusDir = $probeStage.Diagnostic.resolvedPaths.GeneXusDir
                MsBuildPath = $probeStage.Diagnostic.resolvedPaths.MsBuildPath
                KbPath = $probeStage.Diagnostic.resolvedPaths.KbPath
                XpzPath = $xpzValidation.Path
                WorkingDirectory = $probeStage.Diagnostic.resolvedPaths.WorkingDirectory
                LogPath = $resolvedLogPath
            }
            pathActions = $probeStage.Diagnostic.pathActions
            artifacts = [ordered]@{
                ProbeLogPath = $probeLogPath
                MsBuildFilePath = $null
                StdOutPath = $null
                StdErrPath = $null
                ExecutionLogPath = $resolvedLogPath
                XpzPath = $xpzValidation.Path
            }
            watcherContext = $script:WatcherContext
            timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            blockingReasons = @($script:BlockingReasons)
            warnings = @($script:Warnings)
            strategyTrace = @($probeStage.Diagnostic.strategyTrace + $script:StrategyTrace)
        }

        $blockedJson = ConvertTo-JsonText -InputObject $blockedJsonObject
        if (-not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $blockedJson
        }
        Write-Output $blockedJson
        exit $exitCode
    }

    $expectedLiveKbObjects = @()
    if (-not [string]::IsNullOrWhiteSpace($ExpectedObjectsJsonPath)) {
        if (-not (Test-Path -LiteralPath $ExpectedObjectsJsonPath -PathType Leaf)) {
            Add-BlockingReason -Reason ("ExpectedObjectsJsonPath não encontrado: '{0}'." -f $ExpectedObjectsJsonPath)
            throw "ExpectedObjectsJsonPath não encontrado: '$ExpectedObjectsJsonPath'."
        }
        $expectedRaw = Get-Content -LiteralPath $ExpectedObjectsJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json -NoEnumerate
        if ($expectedRaw -is [System.Array]) {
            $expectedLiveKbObjects = @($expectedRaw)
        } elseif ($null -ne $expectedRaw.PSObject.Properties['objects']) {
            $expectedLiveKbObjects = @($expectedRaw.objects)
        } else {
            throw "ExpectedObjectsJsonPath inválido: esperado array ou objeto com propriedade 'objects'."
        }
        if ($expectedLiveKbObjects.Count -eq 0) {
            throw "ExpectedObjectsJsonPath inválido: lista de objetos esperados está vazia."
        }
    }

    $preflightResult = Invoke-GeneXusObjectListIdentityPreflight `
        -ObjectList $objectListSpec `
        -ExportAll $ExportAll `
        -FullExportRequested $FullExport.IsPresent `
        -ParallelKbRoot $ParallelKbRoot `
        -IndexPath $IndexPath `
        -CatalogOverridePath $CatalogOverridePath `
        -LiveKbObjects $expectedLiveKbObjects

    foreach ($warn in @($preflightResult.warnings)) {
        Add-WarningMessage -Message $warn
    }

    if ($preflightResult.block) {
        foreach ($reason in @($preflightResult.blockingReasons)) {
            Add-BlockingReason -Reason $reason
        }

        $preflightBlocked = [ordered]@{
            status = 'não apto para prosseguir'
            summary = if ($null -ne $preflightResult.PSObject.Properties['catalogOverrideDiagnostic']) {
                'O caminho explícito do catálogo de tipos bloqueou a exportação seletiva.'
            } else {
                'Pré-validação de identidade no índice KbIntelligence bloqueou a exportação seletiva.'
            }
            exitCode = $preflightResult.exitCode
            stage = 'pre-export-identity'
            requestedContext = [ordered]@{
                VersionName = $VersionName
                EnvironmentName = $EnvironmentName
                ObjectList = $objectListSpec
                ExportKbInfo = $exportKbInfoRequested
                ExportKbInfoSource = $exportKbInfoSource
                ExportKbInfoEffective = $exportKbInfoEffective
                ExportAll = $ExportAll
                ParallelKbRoot = $ParallelKbRoot
                IndexPath = $IndexPath
            }
            resolvedPaths = [ordered]@{
                GeneXusDir = $probeStage.Diagnostic.resolvedPaths.GeneXusDir
                MsBuildPath = $probeStage.Diagnostic.resolvedPaths.MsBuildPath
                KbPath = $probeStage.Diagnostic.resolvedPaths.KbPath
                XpzPath = $xpzValidation.Path
                WorkingDirectory = $probeStage.Diagnostic.resolvedPaths.WorkingDirectory
                LogPath = $resolvedLogPath
                KbIntelligenceIndexPath = $preflightResult.indexPath
            }
            objectListPreflight = ConvertTo-GeneXusObjectListPreflightLogSection -PreflightResult $preflightResult
            pathActions = $probeStage.Diagnostic.pathActions
            artifacts = [ordered]@{
                ProbeLogPath = $probeLogPath
                ExecutionLogPath = $resolvedLogPath
                XpzPath = $xpzValidation.Path
            }
            watcherContext = $script:WatcherContext
            timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            blockingReasons = @($script:BlockingReasons)
            warnings = @($script:Warnings)
            strategyTrace = @($probeStage.Diagnostic.strategyTrace + $script:StrategyTrace)
        }

        $preflightBlockedJson = ConvertTo-JsonText -InputObject $preflightBlocked
        if (-not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $preflightBlockedJson
        }
        Write-Output $preflightBlockedJson
        exit $preflightResult.exitCode
    }

    if ($preflightResult.preflightEnabled) {
        Add-StrategyTrace -Message ('Pré-validação de identidade no índice: {0} item(ns); avisos={1}.' -f @($preflightResult.preflightItems).Count, @($preflightResult.warnings).Count)
    }

    $resolvedGeneXusDir = [string]$probeStage.Diagnostic.resolvedPaths.GeneXusDir
    $resolvedMsBuildPath = [string]$probeStage.Diagnostic.resolvedPaths.MsBuildPath
    $resolvedKbPath = [string]$probeStage.Diagnostic.resolvedPaths.KbPath
    $resolvedXpzPath = $xpzValidation.Path
    $resolvedObjectList = $objectListSpec
    $resolvedDependencyType = [string]$DependencyType
    $resolvedReferenceType = [string]$ReferenceType

    Add-GeneXusSubdirsToPath -ResolvedGeneXusDir $resolvedGeneXusDir

    $exportTaskPropertyNames = Get-ExportTaskPropertyNames -ResolvedGeneXusDir $resolvedGeneXusDir
    $exportKbInfoPropertyName = Resolve-ExportKbInfoPropertyName -PropertyNames $exportTaskPropertyNames
    $supportsExportAll = Test-ExportTaskSupportsProperty -PropertyNames $exportTaskPropertyNames -PropertyName 'ExportAll'

    if (-not [string]::IsNullOrWhiteSpace($resolvedObjectList) -and -not (Test-ExportTaskSupportsProperty -PropertyNames $exportTaskPropertyNames -PropertyName 'Objects')) {
        Add-BlockingReason -Reason 'A instalação atual não expõe a propriedade Objects na task Export.'
    }
    if (-not [string]::IsNullOrWhiteSpace($resolvedDependencyType) -and -not (Test-ExportTaskSupportsProperty -PropertyNames $exportTaskPropertyNames -PropertyName 'DependencyType')) {
        Add-BlockingReason -Reason 'A instalação atual não expõe a propriedade DependencyType na task Export.'
    }
    if (-not [string]::IsNullOrWhiteSpace($resolvedReferenceType) -and -not (Test-ExportTaskSupportsProperty -PropertyNames $exportTaskPropertyNames -PropertyName 'ReferenceType')) {
        Add-BlockingReason -Reason 'A instalação atual não expõe a propriedade ReferenceType na task Export.'
    }
    if ($ExportAll -eq 'true' -and -not (Test-ExportTaskSupportsProperty -PropertyNames $exportTaskPropertyNames -PropertyName 'ExportAll')) {
        Add-BlockingReason -Reason 'A instalação atual não expõe a propriedade ExportAll na task Export.'
    }
    if ($ExportKbInfo -eq 'true') {
        if ($exportKbInfoSource -eq 'default' -and $exportKbInfoPropertyName -ne 'ExportKBInfo') {
            # Default rebaixado: devolve o comportamento anterior (false) em vez de bloquear.
            $ExportKbInfo = 'false'
            if ([string]::IsNullOrWhiteSpace($exportKbInfoPropertyName)) {
                Add-WarningMessage -Message 'ExportKbInfo: default true rebaixado para false porque a task Export não expõe ExportKBInfo nem ExportKBProperties. O bloco Source do XPZ sairá vazio (sync com refresh parcial de kb-source-metadata.md; XPZ inválido como template de New-XpzImportPackage).'
            } else {
                Add-WarningMessage -Message ('ExportKbInfo: default true rebaixado para false porque a task Export expõe apenas {0}, cuja semântica não foi medida. O bloco Source do XPZ pode sair vazio; -ExportKbInfo true explícito emite o atributo nessa propriedade, mas o efeito dele não foi medido.' -f $exportKbInfoPropertyName)
            }
        } elseif ([string]::IsNullOrWhiteSpace($exportKbInfoPropertyName)) {
            Add-BlockingReason -Reason 'A instalação atual não expõe ExportKBInfo nem ExportKBProperties na task Export.'
        }
    }
    $exportKbInfoEffective = $ExportKbInfo
    $exportKbInfoPropertyLabel = '(nenhuma)'
    if (-not [string]::IsNullOrWhiteSpace($exportKbInfoPropertyName)) {
        $exportKbInfoPropertyLabel = $exportKbInfoPropertyName
    }
    Add-StrategyTrace -Message ('ExportKbInfo: pedido={0}; origem={1}; efetivo={2}; propriedade da task={3}.' -f $exportKbInfoRequested, $exportKbInfoSource, $exportKbInfoEffective, $exportKbInfoPropertyLabel)

    if ($script:BlockingReasons.Count -gt 0) {
        $unsupported = [ordered]@{
            status = 'não apto para prosseguir'
            summary = 'Exportação bloqueada porque a task Export não expõe um ou mais parâmetros solicitados.'
            exitCode = 34
            stage = 'task-support'
            requestedContext = [ordered]@{
                VersionName = $VersionName
                EnvironmentName = $EnvironmentName
                ObjectList = $objectListSpec
                DependencyType = $DependencyType
                ReferenceType = $ReferenceType
                ExportKbInfo = $exportKbInfoRequested
                ExportKbInfoSource = $exportKbInfoSource
                ExportKbInfoEffective = $exportKbInfoEffective
                ExportAll = $ExportAll
            }
            observedContext = [ordered]@{
                ActiveVersion = $null
                ActiveEnvironment = $null
                ActiveVersionAtOpen = $null
                ActiveEnvironmentAtOpen = $null
                pathEnrichment = $script:PathEnrichment
            }
            resolvedPaths = [ordered]@{
                GeneXusDir = $resolvedGeneXusDir
                MsBuildPath = $resolvedMsBuildPath
                KbPath = $resolvedKbPath
                XpzPath = $resolvedXpzPath
                WorkingDirectory = $probeStage.Diagnostic.resolvedPaths.WorkingDirectory
                LogPath = $resolvedLogPath
            }
            pathActions = $probeStage.Diagnostic.pathActions
            artifacts = [ordered]@{
                ProbeLogPath = $probeLogPath
                MsBuildFilePath = $null
                StdOutPath = $null
                StdErrPath = $null
                ExecutionLogPath = $resolvedLogPath
                XpzPath = $resolvedXpzPath
            }
            watcherContext = $script:WatcherContext
            timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            blockingReasons = @($probeStage.Diagnostic.blockingReasons + $script:BlockingReasons)
            warnings = @($script:Warnings)
            strategyTrace = @($probeStage.Diagnostic.strategyTrace + $script:StrategyTrace)
        }

        $unsupportedJson = ConvertTo-JsonText -InputObject $unsupported
        if (-not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $unsupportedJson
        }
        Write-Output $unsupportedJson
        exit 34
    }

    $msBuildFilePath = Join-Path $artifactDirectory 'export-xpz.msbuild'
    $stdOutPath = Join-Path $artifactDirectory 'msbuild.stdout.log'
    $stdErrPath = Join-Path $artifactDirectory 'msbuild.stderr.log'

    $projectContent = New-MsBuildProjectContent -ResolvedGeneXusDir $resolvedGeneXusDir -ResolvedKbPath $resolvedKbPath -ResolvedXpzPath $resolvedXpzPath -ResolvedObjectList $resolvedObjectList -ResolvedDependencyType $resolvedDependencyType -ResolvedReferenceType $resolvedReferenceType -ResolvedExportKbInfoPropertyName $exportKbInfoPropertyName -SupportsExportAll $supportsExportAll
    [System.IO.File]::WriteAllText($msBuildFilePath, $projectContent, (Get-Utf8NoBomEncoding))
    Add-StrategyTrace -Message ('Arquivo .msbuild temporário gerado em: {0}' -f $msBuildFilePath)

    $script:TimingLog['msbuildConcurrencyCheckStart'] = Get-GeneXusMsBuildNowIso
    $msBuildConcurrency = Invoke-GeneXusMsBuildKbConcurrencyCheck -KbPath $resolvedKbPath -ExcludeProcessId $PID
    $script:TimingLog['msbuildConcurrencyCheckEnd'] = Get-GeneXusMsBuildNowIso
    Add-StrategyTrace -Message ('Preflight de concorrência MSBuild concluído com status {0}.' -f $msBuildConcurrency.status)
    if ([int]$msBuildConcurrency.exitCode -ne 0) {
        Add-BlockingReason -Reason $msBuildConcurrency.summary
        $blocked = [ordered]@{
            status = 'bloqueado por MSBuild concorrente'
            summary = $msBuildConcurrency.summary
            exitCode = 46
            stage = 'pre-export'
            requestedContext = [ordered]@{
                VersionName = $VersionName
                EnvironmentName = $EnvironmentName
                XpzPath = $resolvedXpzPath
                ObjectList = $resolvedObjectList
                ExportKbInfo = $exportKbInfoRequested
                ExportKbInfoSource = $exportKbInfoSource
                ExportKbInfoEffective = $exportKbInfoEffective
            }
            resolvedPaths = [ordered]@{
                GeneXusDir = $resolvedGeneXusDir
                MsBuildPath = $resolvedMsBuildPath
                KbPath = $resolvedKbPath
                XpzPath = $resolvedXpzPath
                LogPath = $resolvedLogPath
            }
            artifacts = [ordered]@{
                ProbeLogPath = $probeLogPath
                MsBuildFilePath = $msBuildFilePath
                StdOutPath = $stdOutPath
                StdErrPath = $stdErrPath
            }
            watcherContext = $script:WatcherContext
            timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            msBuildConcurrency = $msBuildConcurrency
            blockingReasons = @($msBuildConcurrency.blockingReasons + $script:BlockingReasons)
            warnings = @($msBuildConcurrency.warnings + $script:Warnings)
            strategyTrace = @($probeStage.Diagnostic.strategyTrace + $script:StrategyTrace)
        }

        $blockedJson = ConvertTo-JsonText -InputObject $blocked
        if (-not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $blockedJson
        }
        Write-Output $blockedJson
        exit 46
    }

    if ($StartWatcher.IsPresent) {
        Start-GeneXusMsBuildWatcherProcess `
            -WatcherContext $script:WatcherContext `
            -ScriptsDirectory (Split-Path -Parent $PSCommandPath) `
            -LogFilePath $stdOutPath `
            -MonitorLogFilePath $MonitorLogPath `
            -IntervalSeconds $WatcherIntervalSeconds `
            -SilenceThresholdSeconds $WatcherSilenceThresholdSeconds
    }

    $script:TimingLog['msbuildStart'] = Get-GeneXusMsBuildNowIso
    $msBuildExitCode = Invoke-MsBuildFile -ResolvedMsBuildPath $resolvedMsBuildPath -MsBuildFilePath $msBuildFilePath -StdOutPath $stdOutPath -StdErrPath $stdErrPath
    $script:TimingLog['msbuildEnd'] = Get-GeneXusMsBuildNowIso
    # Pos-processamento resiliente: a partir daqui o MSBuild já rodou.
    # Falha local não pode descartar evidencia real do MSBuild (incluindo __EXPORTED_FILE__).
    $postProcessingFailed    = $false
    $postProcessingError     = $null
    $stdOutText              = ''
    $stdErrText              = ''
    $stdErrNoise             = ''
    $stdErrFiltered          = ''
    $gxWarningLines          = @()
    $exportErrors            = @()
    $invalidTypesRejected    = @()
    $knownStdOutNoise        = @()
    $exportSignals           = $null
    $exportSignalsDegraded   = $false
    $exportSignalsDegradedReason = $null
    $openOutput              = $null
    $activeVersionOutput     = $null
    $activeEnvironmentOutput = $null
    $activeVersionAtOpen     = $null
    $activeEnvironmentAtOpen = $null
    $setVersionFailed        = $false
    $setEnvironmentFailed    = $false
    $diagnosticSource        = $null
    $failureMarkers          = $null
    $exportedFileMarker      = $null

    try {
        $stdOutText = Read-TextFileSafe -PathValue $stdOutPath
        $stdErrText = Read-TextFileSafe -PathValue $stdErrPath
        $stdErrNoiseClassification = Get-GeneXusMsBuildStderrNoiseClassification -Text $stdErrText
        $stdErrNoise    = $stdErrNoiseClassification.NoiseText
        $stdErrFiltered = $stdErrNoiseClassification.FilteredText
        $gxWarningLines = @([regex]::Matches($stdOutText, '(?m)[^\r\n]*\(\d+,\d+\)\s*:\s*warning\s*:[^\r\n]*') | ForEach-Object { $_.Value.Trim() })

        $diagnosticSource = Resolve-GeneXusMsBuildDiagnosticSource -StdOutText $stdOutText -StdErrFilteredText $stdErrFiltered
        $failureMarkers = Resolve-GeneXusMsBuildFailureMarker -Text $diagnosticSource.SelectedText
        $setVersionFailed = $failureMarkers['SetVersion'].Loose
        $setEnvironmentFailed = $failureMarkers['SetEnvironment'].Loose

        $openOutput = Get-MarkerValue -Text $stdOutText -Marker '__OPEN_OUTPUT__='
        $versionReadings = Resolve-GeneXusKbActiveContextReadings -Text $stdOutText -Pattern "The active version is '([^']+)'" -RequestedName $VersionName -SetFailed $setVersionFailed
        $environmentReadings = Resolve-GeneXusKbActiveContextReadings -Text $stdOutText -Pattern "The active environment is '([^']+)'" -RequestedName $EnvironmentName -SetFailed $setEnvironmentFailed
        $activeVersionAtOpen     = $versionReadings.AtOpen
        $activeEnvironmentAtOpen = $environmentReadings.AtOpen
        $activeVersionOutput     = $versionReadings.Effective
        $activeEnvironmentOutput = $environmentReadings.Effective
        $exportedFileMarker = Get-MarkerValue -Text $stdOutText -Marker '__EXPORTED_FILE__='
    }
    catch {
        $postProcessingFailed = $true
        $postProcessingError  = $_.Exception.Message
        Add-StrategyTrace -Message ('Pos-processamento falhou apos MSBuild: {0}' -f $postProcessingError)
        if ($stdOutText) {
            try { $exportedFileMarker = Get-MarkerValue -Text $stdOutText -Marker '__EXPORTED_FILE__=' } catch {}
        }
    }

    $signalsPath = Join-Path $artifactDirectory 'msbuild.export.signals.json'
    $signalsScript = Join-Path $PSScriptRoot 'Read-MsBuildImportSignals.ps1'
    try {
        if (Test-Path -LiteralPath $signalsScript -PathType Leaf) {
            $signalsJson = & $signalsScript -StdOutPath $stdOutPath -StdErrPath $stdErrPath -RequestedVersionName $VersionName -RequestedEnvironmentName $EnvironmentName -SetVersionFailed:$setVersionFailed -SetEnvironmentFailed:$setEnvironmentFailed -Stage 'export' -OutputPath $signalsPath -AsJson
            $signalsJsonText = $signalsJson | Out-String
            if (-not [string]::IsNullOrWhiteSpace($signalsJsonText)) {
                $exportSignals = $signalsJsonText | ConvertFrom-Json
                if ($null -ne $exportSignals.PSObject.Properties['exportErrors']) {
                    $exportErrors = @($exportSignals.exportErrors)
                }
                if ($null -ne $exportSignals.PSObject.Properties['invalidTypesRejected']) {
                    $invalidTypesRejected = @($exportSignals.invalidTypesRejected)
                }
                if ($null -ne $exportSignals.PSObject.Properties['knownStdOutNoise']) {
                    $knownStdOutNoise = @($exportSignals.knownStdOutNoise)
                }
                if (($gxWarningLines.Count -eq 0) -and ($null -ne $exportSignals.PSObject.Properties['gxWarnings'])) {
                    $gxWarningLines = @($exportSignals.gxWarnings)
                }
            } else {
                $exportSignalsDegraded = $true
                $exportSignalsDegradedReason = 'Read-MsBuildImportSignals.ps1 nao devolveu sinais; erros do log nao foram avaliados.'
                Add-StrategyTrace -Message $exportSignalsDegradedReason
            }
            # O leitor trata log ausente como vazio: sem um dos arquivos, "zero erros" nao prova nada.
            if (-not ((Test-Path -LiteralPath $stdOutPath -PathType Leaf) -and (Test-Path -LiteralPath $stdErrPath -PathType Leaf))) {
                $exportSignals = $null
                $exportSignalsDegraded = $true
                $exportSignalsDegradedReason = 'Log do MSBuild ausente; os sinais de erro do export nao foram lidos.'
                Add-StrategyTrace -Message $exportSignalsDegradedReason
            }
        } else {
            $exportSignalsDegraded = $true
            $exportSignalsDegradedReason = 'Read-MsBuildImportSignals.ps1 nao encontrado; sinais compactos de export nao foram gerados.'
            Add-StrategyTrace -Message $exportSignalsDegradedReason
        }
    }
    catch {
        $exportSignalsDegraded = $true
        $exportSignalsDegradedReason = ('Falha ao gerar msbuild.export.signals.json: {0}' -f $_.Exception.Message)
        Add-StrategyTrace -Message $exportSignalsDegradedReason
    }

    if ($exportErrors.Count -gt 0) {
        Add-WarningMessage -Message ('MSBuild emitiu {0} linha(s) com error: no log apesar de sucesso aparente da task Export; ver exportErrors no diagnostico.' -f $exportErrors.Count)
        $maxExportErrorLines = 5
        for ($i = 0; $i -lt [Math]::Min($exportErrors.Count, $maxExportErrorLines); $i++) {
            Add-WarningMessage -Message ('exportErrors[{0}]: {1}' -f $i, $exportErrors[$i])
        }
        if ($exportErrors.Count -gt $maxExportErrorLines) {
            Add-WarningMessage -Message ('exportErrors: mais {0} linha(s) em msbuild.stdout.log / msbuild.stderr.log' -f ($exportErrors.Count - $maxExportErrorLines))
        }
    }

    $isSelectiveObjectList = (-not $FullExport.IsPresent) -and ($ExportAll -ne 'true') -and (-not [string]::IsNullOrWhiteSpace($objectListSpec))
    if ($invalidTypesRejected.Count -gt 0 -and $isSelectiveObjectList) {
        Add-WarningMessage -Message ('Tipo(s) rejeitado(s) na ObjectList: {0}. A task Export pode ter resolvido objetos apenas por nome (risco de homonimia se existir colisao).' -f ($invalidTypesRejected -join ', '))
    }

    $contextSourceText = if ($null -ne $diagnosticSource) { $diagnosticSource.SelectedText } else { $stdOutText }
    $missingEnvironmentOutput = Get-RegexValue -Text $contextSourceText -Pattern "Ambiente '([^']+)' n[aã]o existe"

    if ($setVersionFailed) {
        $actualVersion = if (-not [string]::IsNullOrWhiteSpace($activeVersionAtOpen)) { $activeVersionAtOpen } else { '(desconhecida)' }
        Add-BlockingReason -Reason ("SetActiveVersion falhou — a versao '{0}' nao existe nesta KB. A versao ativa no momento da abertura era '{1}'. Para usar a versao ativa, omita o parametro -VersionName." -f $VersionName, $actualVersion)
        if ([string]::IsNullOrWhiteSpace($activeVersionAtOpen)) {
            Add-WarningMessage -Message 'SetActiveVersion falhou, mas nenhuma leitura de GetActiveVersion na abertura foi observada; o contexto de abertura nao pode ser citado.'
        }
    }

    if ($setEnvironmentFailed) {
        $actualEnvironment = if (-not [string]::IsNullOrWhiteSpace($activeEnvironmentAtOpen)) { $activeEnvironmentAtOpen } else { '(desconhecido)' }
        $requestedEnvironment = if (-not [string]::IsNullOrWhiteSpace($missingEnvironmentOutput)) { $missingEnvironmentOutput } else { $EnvironmentName }
        Add-BlockingReason -Reason ("SetActiveEnvironment falhou — o Environment '{0}' nao existe nesta KB. O Environment ativo no momento da abertura era '{1}'. Para usar o Environment ativo, omita o parametro -EnvironmentName." -f $requestedEnvironment, $actualEnvironment)
        if ([string]::IsNullOrWhiteSpace($activeEnvironmentAtOpen)) {
            Add-WarningMessage -Message 'SetActiveEnvironment falhou, mas nenhuma leitura de GetActiveEnvironment na abertura foi observada; o contexto de abertura nao pode ser citado.'
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($VersionName) -and [string]::IsNullOrWhiteSpace($activeVersionOutput) -and -not $setVersionFailed) {
        Add-WarningMessage -Message 'Versão solicitada, mas nenhuma leitura de GetActiveVersion posterior a SetActiveVersion foi observada.'
    }
    if (-not [string]::IsNullOrWhiteSpace($EnvironmentName) -and [string]::IsNullOrWhiteSpace($activeEnvironmentOutput) -and -not $setEnvironmentFailed) {
        Add-WarningMessage -Message 'Environment solicitado, mas nenhuma leitura de GetActiveEnvironment posterior a SetActiveEnvironment foi observada.'
    }

    $fileExists = Test-Path -LiteralPath $resolvedXpzPath -PathType Leaf
    if (-not $fileExists) {
        Add-BlockingReason -Reason ('XPZ de saída não foi encontrado após a exportação: {0}' -f $resolvedXpzPath)
    }

    $exportExitCode = Get-ExportExitCode `
        -MsBuildExitCode $msBuildExitCode `
        -ResolvedXpzPath $resolvedXpzPath `
        -ExportErrors $exportErrors `
        -InvalidTypesRejected $invalidTypesRejected

    $msBuildCategoryBBlocked = ($exportExitCode -eq $script:GeneXusMsBuildCategoryBExitCode)

    if ($exportExitCode -eq 0) {
        if ($postProcessingFailed) {
            $status = 'sucesso operacional com falha no pos-processamento'
            $summary = 'Exportação headless concluída e XPZ gerado, mas o pós-processamento local falhou. Evidências do MSBuild preservadas.'
        } else {
            $status = 'sucesso operacional'
            $summary = 'Exportação headless concluída e XPZ gerado.'
        }
    } elseif ($msBuildCategoryBBlocked) {
        $categoryBSummary = Get-GeneXusMsBuildCategoryBStatusSummary `
            -OperationLabel 'Exportação headless' `
            -ArtifactOnDisk $fileExists `
            -ArtifactKind 'XPZ'
        $status = $categoryBSummary.Status
        $summary = $categoryBSummary.Summary
        foreach ($reason in (Get-GeneXusMsBuildCategoryBBlockingReasons -MsBuildErrors $exportErrors -InvalidTypesRejected $invalidTypesRejected -StageLabel 'Export')) {
            Add-BlockingReason -Reason $reason
        }
    } else {
        $status = 'falha operacional'
        $summary = 'Exportação headless falhou durante a execução do MSBuild.'
    }

    if ($exportExitCode -ne 0 -and -not $msBuildCategoryBBlocked) {
        if ($stdOutText -match "A versão '([^']+)' não existe") {
            Add-BlockingReason -Reason ("SetActiveVersion rejeitou VersionName '$($Matches[1])' — provavel incompatibilidade entre nome descritivo retornado por GetVersionProperty e identificador aceito pela task; para exportar da versao ativa, omitir -VersionName.")
        }
        if ($script:BlockingReasons.Count -eq 0) {
            Add-BlockingReason -Reason 'MSBuild falhou sem causa acionável classificada; consulte executionEvidence e logs brutos nos artefatos.'
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($exportedFileMarker) -and -not $fileExists) {
        Add-WarningMessage -Message 'O marcador de exportação foi emitido, mas o arquivo não foi encontrado no caminho final.'
    }

    $fileSizeBytes = $null
    if ($fileExists) {
        $fileSizeBytes = (Get-Item -LiteralPath $resolvedXpzPath).Length
        Add-StrategyTrace -Message ('XPZ gerado em: {0}' -f $resolvedXpzPath)
    }

    $inventoryBlock = $null
    if ($fileExists -and $exportExitCode -eq 0) {
        $inventoryBlock = New-ExportPackageInventoryBlock `
            -XpzPath $resolvedXpzPath `
            -ArtifactDirectory $artifactDirectory `
            -ObjectList $objectListSpec `
            -ExportAll $ExportAll `
            -FullExportRequested $FullExport.IsPresent `
            -ParallelKbRoot $ParallelKbRoot `
            -CatalogOverridePath $CatalogOverridePath
        if ($inventoryBlock.inventoryDegraded) {
            Add-WarningMessage -Message ('Inventario do pacote degradado: {0}' -f $inventoryBlock.inventoryError)
            Add-StrategyTrace -Message ('Inventario degradado: {0}' -f $inventoryBlock.inventoryError)
        } else {
            Add-StrategyTrace -Message ('Inventario consolidado: {0} objetos, {1} atributos; sub-estado={2}' -f $inventoryBlock.packageInventory.totalObjects, $inventoryBlock.packageInventory.totalAttributes, $inventoryBlock.operationalSubState)
        }
    }

    $operationalSubState = Resolve-ExportOperationalSubState -InventoryBlock $inventoryBlock -ExportErrors $exportErrors

    # Publicação só com evidência completa; qualquer dúvida deixa o XPZ onde foi gerado.
    $syncPublication = [ordered]@{ requested = $PublishForSync.IsPresent; published = $false; path = $null; sha256 = $null; reason = $null; guidCheck = $null }
    if ($PublishForSync.IsPresent) {
        if ($exportExitCode -ne 0) {
            $syncPublication.reason = 'exportação sem sucesso operacional'
        } elseif ($postProcessingFailed) {
            $syncPublication.reason = 'pós-processamento local falhou'
        } elseif ($exportSignalsDegraded) {
            $syncPublication.reason = 'sinais de erro não lidos; conferir o log bruto'
        } elseif ($operationalSubState -ne 'exportação concluída e inventário consolidado') {
            $syncPublication.reason = "inventário a conciliar: $operationalSubState"
        } else {
            $guidCheckOk = $true
            if ($expectedLiveKbObjects.Count -gt 0) {
                $guidMismatches = [System.Collections.Generic.List[string]]::new()
                if ([string]::IsNullOrWhiteSpace($inventoryBlock.packageInventoryPath) -or -not (Test-Path -LiteralPath $inventoryBlock.packageInventoryPath -PathType Leaf)) {
                    $guidMismatches.Add('inventário completo (package-inventory.json) indisponível para conferência de GUID antes de publicar')
                } else {
                    $fullInv = Get-Content -LiteralPath $inventoryBlock.packageInventoryPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($null -ne $fullInv.PSObject.Properties['items']) {
                        $invItems = @($fullInv.items)
                    } elseif ($null -ne $fullInv.PSObject.Properties['inventory']) {
                        $invItems = @($fullInv.inventory)
                    } else {
                        $invItems = @()
                    }
                    $invByGuid = @{}
                    foreach ($ii in $invItems) {
                        $ig = if ($null -ne $ii.PSObject.Properties['guid']) { ([string]$ii.guid).Trim().Trim('{', '}').ToLowerInvariant() } else { '' }
                        if (-not [string]::IsNullOrWhiteSpace($ig)) {
                            $invByGuid[$ig] = $ii
                        }
                    }
                    foreach ($exp in $expectedLiveKbObjects) {
                        $eg = if ($null -ne $exp.PSObject.Properties['guid']) { ([string]$exp.guid).Trim().Trim('{', '}').ToLowerInvariant() } else { '' }
                        $en = if ($null -ne $exp.PSObject.Properties['name']) { [string]$exp.name } else { '' }
                        $et = if ($null -ne $exp.PSObject.Properties['catalogTypeName'] -and -not [string]::IsNullOrWhiteSpace([string]$exp.catalogTypeName)) {
                            [string]$exp.catalogTypeName
                        } elseif ($null -ne $exp.PSObject.Properties['type'] -and -not [string]::IsNullOrWhiteSpace([string]$exp.type)) {
                            [string]$exp.type
                        } elseif ($null -ne $exp.PSObject.Properties['sdkTypeName']) {
                            [string]$exp.sdkTypeName
                        } else { '' }

                        if ([string]::IsNullOrWhiteSpace($eg)) {
                            $guidMismatches.Add("item esperado sem GUID: $et`:$en")
                            continue
                        }
                        if ([string]::IsNullOrWhiteSpace($et) -or [string]::IsNullOrWhiteSpace($en)) {
                            $guidMismatches.Add("item esperado sem tipo ou nome: '$et':'$en' ($eg)")
                            continue
                        }
                        if (-not $invByGuid.ContainsKey($eg)) {
                            $guidMismatches.Add("GUID esperado ausente no XPZ: $et`:$en ($eg)")
                            continue
                        }
                        $actual = $invByGuid[$eg]
                        $actualType = if ($null -ne $actual.PSObject.Properties['typeName']) { [string]$actual.typeName } elseif ($null -ne $actual.PSObject.Properties['type']) { [string]$actual.type } else { '' }
                        $actualName = if ($null -ne $actual.PSObject.Properties['name']) { [string]$actual.name } else { '' }
                        if ([string]::IsNullOrWhiteSpace($actualType) -or [string]::IsNullOrWhiteSpace($actualName)) {
                            $guidMismatches.Add("item encontrado no XPZ sem tipo ou nome para GUID $eg ($et`:$en)")
                            continue
                        }
                        if (-not $actualType.Equals($et, [System.StringComparison]::OrdinalIgnoreCase)) {
                            $guidMismatches.Add("tipo divergente para GUID $eg ($en): esperado='$et' encontrado='$actualType'")
                        }
                        if ($actualName -cne $en) {
                            $guidMismatches.Add("nome divergente para GUID $eg ($et): esperado='$en' encontrado='$actualName'")
                        }
                    }
                    if (-not [string]::IsNullOrWhiteSpace($objectListSpec)) {
                        $expectedKeys = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
                        foreach ($exp in $expectedLiveKbObjects) {
                            $en2 = if ($null -ne $exp.PSObject.Properties['name']) { ([string]$exp.name).Trim() } else { '' }
                            if ([string]::IsNullOrWhiteSpace($en2)) { continue }
                            foreach ($tProp in @('catalogTypeName', 'exportTaskLabel', 'type', 'sdkTypeName')) {
                                if ($null -ne $exp.PSObject.Properties[$tProp]) {
                                    $tv = ([string]$exp.$tProp).Trim()
                                    if (-not [string]::IsNullOrWhiteSpace($tv)) {
                                        [void]$expectedKeys.Add("$tv`:$en2")
                                    }
                                }
                            }
                        }
                        foreach ($reqToken in ($objectListSpec -split ';')) {
                            $reqTrim = $reqToken.Trim()
                            if ([string]::IsNullOrWhiteSpace($reqTrim)) { continue }
                            $sep = $reqTrim.IndexOf(':')
                            if ($sep -lt 1 -or $sep -ge ($reqTrim.Length - 1)) {
                                $guidMismatches.Add("item pedido em -ObjectList sem formato Tipo:Nome para conferência contra -ExpectedObjectsJsonPath: $reqTrim")
                                continue
                            }
                            $reqType = $reqTrim.Substring(0, $sep).Trim()
                            $reqName = $reqTrim.Substring($sep + 1).Trim()
                            if (-not $expectedKeys.Contains("$reqType`:$reqName")) {
                                $guidMismatches.Add("item pedido em -ObjectList sem entrada correspondente (Tipo:Nome) em -ExpectedObjectsJsonPath: $reqTrim")
                            }
                        }
                    }
                }
                $guidCheckOk = ($guidMismatches.Count -eq 0)
                $syncPublication.guidCheck = [ordered]@{
                    checked = $true
                    expectedCount = $expectedLiveKbObjects.Count
                    ok = $guidCheckOk
                    mismatches = @($guidMismatches)
                }
                if (-not $guidCheckOk) {
                    $syncPublication.reason = 'conferência de GUID/tipo/nome antes da publicação falhou: ' + ($guidMismatches -join '; ')
                }
            }
            if ($guidCheckOk) {
                try {
                    $published = Publish-XpzForSync -ParallelKbRoot $ParallelKbRoot -XpzPath $resolvedXpzPath
                    $syncPublication.published = $true
                    $syncPublication.path = $published.Path
                    $syncPublication.sha256 = $published.Sha256
                } catch {
                    $syncPublication.reason = $_.Exception.Message
                }
            }
        }
        if (-not $syncPublication.published) {
            Add-WarningMessage -Message ('XPZ não publicado para sync: {0}. O arquivo permanece em {1}.' -f $syncPublication.reason, $resolvedXpzPath)
        }
    }

    $diagnostic = [ordered]@{
        status = $status
        summary = $summary
        exitCode = $exportExitCode
        syncPublication = $syncPublication
        msBuildExitCode      = $msBuildExitCode
        executionEvidence = [ordered]@{
            msBuildExitCode = $msBuildExitCode
            msBuildFailed = ($msBuildExitCode -ne 0)
            wrapperExitCode = $exportExitCode
            StdOutPath = $stdOutPath
            StdErrPath = $stdErrPath
        }
        postProcessingFailed = $postProcessingFailed
        postProcessingError  = $postProcessingError
        stage = 'export'
        requestedContext = [ordered]@{
            VersionName = $VersionName
            EnvironmentName = $EnvironmentName
            ObjectList = $objectListSpec
            DependencyType = $DependencyType
            ReferenceType = $ReferenceType
            ExportKbInfo = $exportKbInfoRequested
            ExportKbInfoSource = $exportKbInfoSource
            ExportKbInfoEffective = $exportKbInfoEffective
            ExportAll = $ExportAll
            StartWatcherRequested = $StartWatcher.IsPresent
            ParallelKbRoot = $ParallelKbRoot
            IndexPath = $IndexPath
        }
        observedContext = [ordered]@{
            ActiveVersion = $activeVersionOutput
            ActiveEnvironment = $activeEnvironmentOutput
            ActiveVersionAtOpen = $activeVersionAtOpen
            ActiveEnvironmentAtOpen = $activeEnvironmentAtOpen
            OpenOutput = $openOutput
            pathEnrichment = $script:PathEnrichment
        }
        resolvedPaths = [ordered]@{
            GeneXusDir = $resolvedGeneXusDir
            MsBuildPath = $resolvedMsBuildPath
            KbPath = $resolvedKbPath
            XpzPath = $resolvedXpzPath
            WorkingDirectory = $probeStage.Diagnostic.resolvedPaths.WorkingDirectory
            LogPath = $resolvedLogPath
            KbIntelligenceIndexPath = if ($preflightResult.preflightEnabled) { $preflightResult.indexPath } else { $null }
        }
        objectListPreflight = ConvertTo-GeneXusObjectListPreflightLogSection -PreflightResult $preflightResult
        pathActions = $probeStage.Diagnostic.pathActions
        artifacts = [ordered]@{
            ProbeLogPath = $probeLogPath
            MsBuildFilePath = $msBuildFilePath
            StdOutPath = $stdOutPath
            StdErrPath = $stdErrPath
            ExecutionLogPath = $resolvedLogPath
            XpzPath = $resolvedXpzPath
            XpzSizeBytes = $fileSizeBytes
            PackageInventoryPath = if ($null -ne $inventoryBlock) { $inventoryBlock.packageInventoryPath } else { $null }
            ExportSignalsPath = $signalsPath
        }
        inventoryDegraded = if ($null -ne $inventoryBlock) { [bool]$inventoryBlock.inventoryDegraded } else { $null }
        inventoryError = if ($null -ne $inventoryBlock) { $inventoryBlock.inventoryError } else { $null }
        sidecarPublished = if ($null -ne $inventoryBlock) { $inventoryBlock.sidecarPublished } else { $null }
        sidecarError = if ($null -ne $inventoryBlock) { $inventoryBlock.sidecarError } else { $null }
        packageInventory = if ($null -ne $inventoryBlock) { $inventoryBlock.packageInventory } else { $null }
        operationalSubState = $operationalSubState
        msBuildCategoryBBlocked = $msBuildCategoryBBlocked
        exportSignalsDegraded = $exportSignalsDegraded
        exportSignalsDegradedReason = $exportSignalsDegradedReason
        compactSignals = $exportSignals
        watcherContext = $script:WatcherContext
        timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
        exportErrors = @($exportErrors)
        invalidTypesRejected = @($invalidTypesRejected)
        knownStdOutNoise = @($knownStdOutNoise)
        stdoutSignals = [ordered]@{
            exportMarkerFound = (-not [string]::IsNullOrWhiteSpace($exportedFileMarker))
            exportErrors = @($exportErrors)
            invalidTypesRejected = @($invalidTypesRejected)
            knownStdOutNoise = @($knownStdOutNoise)
            gxWarnings        = $gxWarningLines
        }
        stderrContent        = Split-NonEmptyLines -Text $stdErrFiltered
        stderrFilteredNoise  = Split-NonEmptyLines -Text $stdErrNoise
        blockingReasons = @($probeStage.Diagnostic.blockingReasons + $script:BlockingReasons)
        warnings = @($probeStage.Diagnostic.warnings + $script:Warnings)
        strategyTrace = @($probeStage.Diagnostic.strategyTrace + $script:StrategyTrace)
    }

    if ($preflightResult.preflightEnabled -and -not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) {
        $diagnostic.requestedContext['CatalogOverridePath'] = $preflightResult.catalogOverridePath
    }

    try {
        $json = ConvertTo-JsonText -InputObject $diagnostic
    }
    catch {
        $postProcessingFailed = $true
        $postProcessingError  = ('Falha ao serializar diagnostico apos MSBuild: {0}' -f $_.Exception.Message)
        Add-StrategyTrace -Message $postProcessingError
        if ($exportExitCode -eq 0) {
            $status = 'sucesso operacional com falha no pos-processamento'
            $summary = 'Exportação headless concluída e XPZ gerado, mas a serialização do diagnóstico falhou. Evidências primárias preservadas no log bruto.'
        }
        $fallback = [ordered]@{
            status                = $status
            summary               = $summary
            exitCode              = $exportExitCode
            msBuildExitCode       = $msBuildExitCode
            executionEvidence     = [ordered]@{
                msBuildExitCode = $msBuildExitCode
                msBuildFailed   = ($msBuildExitCode -ne 0)
                wrapperExitCode = $exportExitCode
                StdOutPath      = $stdOutPath
                StdErrPath      = $stdErrPath
            }
            postProcessingFailed  = $true
            postProcessingError   = $postProcessingError
            stage                 = 'export'
            artifacts             = [ordered]@{
                MsBuildStdoutLogPath = $stdOutPath
                MsBuildStderrLogPath = $stdErrPath
                ExecutionLogPath     = $resolvedLogPath
                XpzPath              = $resolvedXpzPath
            }
            watcherContext       = $script:WatcherContext
            timing               = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
            exportedFileMarker    = $exportedFileMarker
            note                  = 'Diagnostico completo nao pode ser serializado; consultar msbuild.stdout.log para evidencia primaria.'
        }
        try {
            $json = $fallback | ConvertTo-Json -Depth 3
        }
        catch {
            $msBuildExitCodeText = if ($null -eq $msBuildExitCode) { 'null' } else { [string]$msBuildExitCode }
            $msBuildFailedText = if ($null -eq $msBuildExitCode) { 'null' } elseif ($msBuildExitCode -ne 0) { 'true' } else { 'false' }
            $json = '{"status":"' + $status + '","exitCode":' + $exportExitCode + ',"msBuildExitCode":' + $msBuildExitCodeText + ',"executionEvidence":{"msBuildExitCode":' + $msBuildExitCodeText + ',"msBuildFailed":' + $msBuildFailedText + ',"wrapperExitCode":' + $exportExitCode + '},"postProcessingFailed":true,"note":"Fallback minimo: serializacao do fallback tambem falhou. Consultar msbuild.stdout.log."}'
        }
    }
    try { Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $json } catch {}
    Write-Output $json
    exit $exportExitCode
}
catch {
    $failure = [ordered]@{
        status = 'falha operacional'
        summary = 'Falha interna do script antes de concluir a exportação.'
        exitCode = 90
        msBuildExitCode      = $null
        postProcessingFailed = $false
        postProcessingError  = $null
        stage = 'export'
        requestedContext = [ordered]@{
            VersionName = $VersionName
            EnvironmentName = $EnvironmentName
            ObjectList = $objectListSpec
            DependencyType = $DependencyType
            ReferenceType = $ReferenceType
            ExportKbInfo = $exportKbInfoRequested
            ExportKbInfoSource = $exportKbInfoSource
            ExportKbInfoEffective = $exportKbInfoEffective
            ExportAll = $ExportAll
            StartWatcherRequested = $StartWatcher.IsPresent
        }
        resolvedPaths = [ordered]@{
            GeneXusDir = (Get-FullPathSafe -PathValue $GeneXusDir)
            MsBuildPath = (Get-FullPathSafe -PathValue $MsBuildPath)
            KbPath = (Get-FullPathSafe -PathValue $KbPath)
            XpzPath = (Get-FullPathSafe -PathValue $XpzPath)
            WorkingDirectory = (Get-FullPathSafe -PathValue $WorkingDirectory)
            LogPath = $resolvedLogPath
        }
        pathActions = [ordered]@{
            WorkingDirectory = 'blocked-internal-error'
        }
        artifacts = [ordered]@{
            ProbeLogPath = $null
            MsBuildFilePath = $null
            StdOutPath = $null
            StdErrPath = $null
            ExecutionLogPath = $resolvedLogPath
            XpzPath = (Get-FullPathSafe -PathValue $XpzPath)
        }
        watcherContext = $script:WatcherContext
        timing = (Get-GeneXusMsBuildTimingSection -TimingLog $script:TimingLog -MonitorLogPath $MonitorLogPath)
        stdoutSignals = [ordered]@{
            exportMarkerFound = $false
            gxWarnings        = @()
        }
        stderrContent        = @()
        stderrFilteredNoise  = @()
        blockingReasons = @($_.Exception.Message)
        warnings = @()
        strategyTrace = @($script:StrategyTrace)
    }

    $failureJson = ConvertTo-JsonText -InputObject $failure
    try {
        if (-not [string]::IsNullOrWhiteSpace($resolvedLogPath) -and -not (Test-IsUnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            $parent = [System.IO.Path]::GetDirectoryName($resolvedLogPath)
            if (-not [string]::IsNullOrWhiteSpace($parent) -and (Test-Path -LiteralPath $parent -PathType Container)) {
                Write-JsonLog -TargetLogPath $resolvedLogPath -JsonPayload $failureJson
            }
        }
    } catch {
        # best effort apenas
    }

    Write-Output $failureJson
    exit 90
}
