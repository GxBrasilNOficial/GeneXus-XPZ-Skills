#requires -Version 7.4

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$KbRoot,

    [Parameter(Mandatory = $true)]
    [string]$GateWrapperPath,

    [Parameter(Mandatory = $true)]
    [string]$MetadataWrapperTestPath,

    [string]$PowerShellRuntimeTestPath,

    [string]$NamingWrapperPath,

    [string]$SourceSanityWrapperPath,

    [string]$PackageCollisionWrapperPath,

    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Acumulador para o contrato estruturado opcional (-AsJson). O default textual
# (Emit-Line) permanece byte-identico; -AsJson emite os MESMOS pares como JSON,
# consumido pelo orquestrador da skill xpz-kb-parallel-pre-push (gates K8/K9).
$script:emitted = [ordered]@{}

function Invoke-WrapperText {
    param(
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "BLOCK: wrapper ausente: $Path"
    }

    $output = & $Path 2>&1
    if (-not $?) {
        $text = (($output | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine).Trim()
        if ([string]::IsNullOrWhiteSpace($text)) {
            throw "BLOCK: wrapper falhou sem saida: $Path"
        }

        throw $text
    }

    return (($output | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine).Trim()
}

function Get-MetadataField {
    param(
        [string[]]$Lines,
        [string]$FieldName
    )

    $pattern = '^\s*{0}\s*[:=]\s*(?<value>.+?)\s*$' -f [regex]::Escape($FieldName)
    foreach ($line in $Lines) {
        $match = [regex]::Match($line, $pattern)
        if ($match.Success) {
            return $match.Groups['value'].Value.Trim()
        }
    }

    return $null
}

function Normalize-Value {
    param([AllowNull()][string]$Value)

    if ($null -eq $Value) {
        return $null
    }

    $trimmed = $Value.Trim()
    if ($trimmed.Length -eq 0 -or $trimmed -eq '(ausente)') {
        return $null
    }

    return $trimmed
}

function Emit-Line {
    param(
        [string]$Key,
        [string]$Value
    )

    # Chave repetida (ex.: 'wrappers/inventario' multi-parte) acumula como lista,
    # preservando todas as partes no JSON do contrato estruturado (-AsJson). Chave
    # unica permanece string.
    if ($script:emitted.Contains($Key)) {
        $existing = $script:emitted[$Key]
        if ($existing -is [System.Collections.Generic.List[string]]) {
            [void]$existing.Add([string]$Value)
        } else {
            $list = [System.Collections.Generic.List[string]]::new()
            [void]$list.Add([string]$existing)
            [void]$list.Add([string]$Value)
            $script:emitted[$Key] = $list
        }
    } else {
        $script:emitted[$Key] = $Value
    }
    if (-not $AsJson) {
        '{0}: {1}' -f $Key, $Value
    }
}

function Get-SuggestedPowerShellRuntimeWrapperPath {
    param([string]$RootPath)

    $fullRootPath = [System.IO.Path]::GetFullPath($RootPath)
    $kbName = Split-Path -Leaf $fullRootPath
    $safeName = $kbName -replace '[^A-Za-z0-9]', ''
    if ([string]::IsNullOrWhiteSpace($safeName)) {
        $safeName = 'Kb'
    }

    return (Join-Path (Join-Path $fullRootPath 'scripts') ('Test-{0}KbPowerShellRuntime.ps1' -f $safeName))
}

function Resolve-PowerShellRuntimeTestPath {
    param(
        [string]$RootPath,
        [string]$ExplicitPath
    )

    $suggestedPath = Get-SuggestedPowerShellRuntimeWrapperPath -RootPath $RootPath
    $examplePath = Join-Path (Split-Path -Parent $scriptDir) 'xpz-kb-parallel-setup\examples\Test-KbPowerShellRuntime.example.ps1'

    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        return [ordered]@{
            path = $ExplicitPath
            source = 'explicit'
            suggestedPath = $suggestedPath
            examplePath = $examplePath
        }
    }

    $scriptsPath = Join-Path $RootPath 'scripts'
    $detected = @()
    if (Test-Path -LiteralPath $scriptsPath -PathType Container) {
        $detected = @(Get-ChildItem -LiteralPath $scriptsPath -File -Filter 'Test-*KbPowerShellRuntime.ps1' | Sort-Object Name)
    }

    if ($detected.Count -gt 0) {
        return [ordered]@{
            path = $detected[0].FullName
            source = if ($detected.Count -eq 1) { 'autodetected' } else { 'autodetected-first-of-many' }
            candidates = @($detected | ForEach-Object { $_.FullName })
            suggestedPath = $suggestedPath
            examplePath = $examplePath
        }
    }

    return [ordered]@{
        path = $null
        source = 'missing'
        candidates = @()
        suggestedPath = $suggestedPath
        examplePath = $examplePath
    }
}

$scriptDir = Split-Path -Parent $PSCommandPath

$powerShellRuntimeRaw = $null
$powerShellRuntimeStatus = $null
$powerShellRuntimeDetection = Resolve-PowerShellRuntimeTestPath -RootPath $KbRoot -ExplicitPath $PowerShellRuntimeTestPath
try {
    if (-not $powerShellRuntimeDetection['path']) {
        throw ("BLOCK: wrapper de runtime PowerShell nao informado nem detectado em scripts/Test-*KbPowerShellRuntime.ps1; criar wrapper local sugerido em {0} a partir de {1}" -f $powerShellRuntimeDetection['suggestedPath'], $powerShellRuntimeDetection['examplePath'])
    }
    $powerShellRuntimeRaw = Invoke-WrapperText -Path $powerShellRuntimeDetection['path']
    if ($powerShellRuntimeRaw -match '\bPOWERSHELL_RUNTIME_OK\b') {
        $powerShellRuntimeStatus = 'OK'
    } else {
        $powerShellRuntimeStatus = 'BLOCK'
    }
} catch {
    $powerShellRuntimeRaw = $_.Exception.Message.Trim()
    $powerShellRuntimeStatus = 'BLOCK'
}

if ($powerShellRuntimeStatus -ne 'OK') {
    Emit-Line -Key 'powershell/runtime' -Value $powerShellRuntimeStatus
    Emit-Line -Key 'powershell/runtime.evidencia' -Value $(if ($powerShellRuntimeRaw) { $powerShellRuntimeRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
    Emit-Line -Key 'powershell/runtime.detecao' -Value $powerShellRuntimeDetection['source']
    Emit-Line -Key 'powershell/runtime.wrapper_sugerido' -Value $powerShellRuntimeDetection['suggestedPath']
    Emit-Line -Key 'powershell/runtime.molde' -Value $powerShellRuntimeDetection['examplePath']
    Emit-Line -Key 'estado_operacional_sugerido' -Value 'runtime_powershell_bloqueado'
    if ($AsJson) { $script:emitted | ConvertTo-Json -Depth 5 }
    exit 1
}

# Safety-net do contrato "-AsJson nunca lanca" (simetrico ao Test-XpzKbIndexGate):
# qualquer throw daqui pra frente (metadata ausente, leitura, etc.) vira, sob
# -AsJson, JSON com estado bloqueante + error -- nunca um throw que o orquestrador
# interpretaria erradamente como "wrapper desatualizado".
try {

$metadataPath = Join-Path $KbRoot 'kb-source-metadata.md'
if (-not (Test-Path -LiteralPath $metadataPath -PathType Leaf)) {
    throw "BLOCK: kb-source-metadata.md nao encontrado: $metadataPath"
}

$metadataLines = [System.IO.File]::ReadAllLines($metadataPath)
$lastMaterialization = Normalize-Value (Get-MetadataField -Lines $metadataLines -FieldName 'last_xpz_materialization_run_at')

$gateRaw = $null
$gateStatus = $null
$inventorySemanticStatus = $null
# WRITABILITY_COVERAGE_CONTRACT_V1: GATE_OK só é aceito junto com writability_coverage.
$writabilityCoverage = 'unknown'
$writabilityCoverageWarning = 'Gate de indice sem campo writability_coverage; nao afirmar cobertura de gravabilidade.'
$sourceMaskDegraded = 'unknown'
$sourceMaskDegradedWarning = 'Gate de indice sem source_mask_degraded valido (true|false); nao afirmar cobertura completa da mascara.'
try {
    $gateRaw = Invoke-WrapperText -Path $GateWrapperPath
    $coverageMatch = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
    if ($coverageMatch.Success -and $coverageMatch.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) {
        $writabilityCoverage = $coverageMatch.Groups['value'].Value
        $warningMatch = [regex]::Match($gateRaw, 'writability_coverage_warning\s*[:=]\s*(?<value>.+)')
        if ($warningMatch.Success) { $writabilityCoverageWarning = $warningMatch.Groups['value'].Value.Trim() }
        else { $writabilityCoverageWarning = $null }
        $gateStatus = if ($gateRaw -match '\bGATE_OK\b') { 'OK' } else { 'PENDENTE' }
    } else {
        $gateStatus = 'PENDENTE'
    }
} catch {
    $gateRaw = $_.Exception.Message.Trim()
    $gateStatus = 'BLOCK'
}

$sourceMaskContractValid = $false
$maskDegradedMatch = if ($gateRaw) {
    [regex]::Match($gateRaw, '(?m)^[ \t]*source_mask_degraded[ \t]*[:=][ \t]*(?<value>true|false)[ \t]*\r?$')
} else {
    [regex]::Match('', 'a^')
}
if ($maskDegradedMatch.Success) {
    $sourceMaskDegraded = $maskDegradedMatch.Groups['value'].Value
    $maskWarningMatch = [regex]::Match($gateRaw, '(?m)^[ \t]*source_mask_degraded_warning[ \t]*[:=][ \t]*(?<value>.+?)[ \t]*\r?$')
    $maskWarning = if ($maskWarningMatch.Success) { $maskWarningMatch.Groups['value'].Value.Trim() } else { '' }
    if ($sourceMaskDegraded -eq 'true') {
        if (-not [string]::IsNullOrWhiteSpace($maskWarning)) {
            $sourceMaskDegradedWarning = $maskWarning
            $sourceMaskContractValid = $true
        } else {
            $sourceMaskDegraded = 'unknown'
            $sourceMaskDegradedWarning = 'Gate de indice com source_mask_degraded=true sem source_mask_degraded_warning; contrato incompleto.'
        }
    } elseif (-not [string]::IsNullOrWhiteSpace($maskWarning)) {
        $sourceMaskDegraded = 'unknown'
        $sourceMaskDegradedWarning = 'Gate de indice com source_mask_degraded=false e aviso de mascara; estado inconsistente.'
    } else {
        $sourceMaskDegradedWarning = $null
        $sourceMaskContractValid = $true
    }
}
if ($gateStatus -eq 'OK' -and -not $sourceMaskContractValid) {
    $gateStatus = 'PENDENTE'
}

$inventorySemanticMatch = if ($gateRaw) {
    [regex]::Match($gateRaw, 'inventory_validation_status\s*[:=]\s*(?<value>\S+)')
} else {
    [regex]::Match('', 'a^')
}
if ($inventorySemanticMatch.Success) {
    $inventorySemanticStatus = $inventorySemanticMatch.Groups['value'].Value.Trim()
} elseif ($gateStatus -eq 'BLOCK' -and $gateRaw -match 'inventario semantico|inventory_validation_status') {
    $inventorySemanticStatus = 'BLOCK'
} else {
    $inventorySemanticStatus = 'PENDENTE'
}

$metadataWrapperRaw = $null
$metadataWrapperStatus = $null
try {
    $metadataWrapperRaw = Invoke-WrapperText -Path $MetadataWrapperTestPath
    if ($metadataWrapperRaw -match '\bMETADATA_WRAPPER_OK\b') {
        $metadataWrapperStatus = 'OK'
    } elseif ($metadataWrapperRaw -match '\bPENDENTE_DE_DADOS\b') {
        $metadataWrapperStatus = 'PENDENTE_DE_DADOS'
    } else {
        $metadataWrapperStatus = 'PENDENTE'
    }
} catch {
    $metadataWrapperRaw = $_.Exception.Message.Trim()
    if ($metadataWrapperRaw -match '\bPENDENTE_DE_DADOS\b') {
        $metadataWrapperStatus = 'PENDENTE_DE_DADOS'
    } else {
        $metadataWrapperStatus = 'BLOCK'
    }
}

$deploymentMetadataRaw = $null
$deploymentMetadataStatus = $null
$deploymentMetadataScriptPath = Join-Path $scriptDir 'Test-XpzKbDeploymentMetadata.ps1'
if (Test-Path -LiteralPath $deploymentMetadataScriptPath -PathType Leaf) {
    try {
        $deploymentMetadataRaw = (& $deploymentMetadataScriptPath -MetadataPath $metadataPath 2>&1 |
            ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
        if ($deploymentMetadataRaw -match '\bDEPLOYMENT_METADATA_PLAUSIBILITY_OK\b') {
            $deploymentMetadataStatus = 'OK'
        } elseif ($deploymentMetadataRaw -match '\bDEPLOYMENT_METADATA_PENDENTE\b') {
            $deploymentMetadataStatus = 'PENDENTE'
        } else {
            $deploymentMetadataStatus = 'BLOCK'
        }
    } catch {
        $deploymentMetadataRaw = $_.Exception.Message.Trim()
        if ($deploymentMetadataRaw -match '\bPENDENTE:') {
            $deploymentMetadataStatus = 'PENDENTE'
        } else {
            $deploymentMetadataStatus = 'BLOCK'
        }
    }
} else {
    $deploymentMetadataRaw = 'Test-XpzKbDeploymentMetadata.ps1 ausente no motor compartilhado'
    $deploymentMetadataStatus = 'PENDENTE'
}

$syncStatus = if ($lastMaterialization) { 'OK' } else { 'PENDENTE' }
$syncEvidence = if ($lastMaterialization) {
    "last_xpz_materialization_run_at=$lastMaterialization"
} else {
    'last_xpz_materialization_run_at ausente'
}

$namingRaw = $null
$namingStatus = 'INDETERMINADO'
if ($lastMaterialization) {
    try {
        if (-not $NamingWrapperPath) {
            $defaultNamingScriptPath = Join-Path $scriptDir 'Test-XpzObjetosDaKbNaming.ps1'
            if (Test-Path -LiteralPath $defaultNamingScriptPath -PathType Leaf) {
                $namingOutput = & $defaultNamingScriptPath -ParallelKbRoot $KbRoot -AsJson 2>&1
            } else {
                throw "BLOCK: wrapper de naming nao informado"
            }
        } else {
            $namingOutput = & $NamingWrapperPath -AsJson 2>&1
        }

        $namingExitCode = $LASTEXITCODE
        $namingRaw = (($namingOutput | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine).Trim()
        $namingData = $namingRaw | ConvertFrom-Json
        $indetermined = @($namingData.all | Where-Object { $_.StatusNaming -in @('INDETERMINADO', 'TIPO_DESCONHECIDO') })
        if ($namingData.status -eq 'NAMING_DIVERGENT' -or $namingExitCode -eq 1) {
            $namingStatus = 'DIVERGENT'
        } elseif ($namingData.status -eq 'NAMING_INDETERMINADO' -or $indetermined.Count -gt 0) {
            $namingStatus = 'INDETERMINADO'
        } elseif ($namingData.status -eq 'NAMING_OK' -and $namingExitCode -eq 0) {
            $namingStatus = 'OK'
        } else {
            $namingStatus = 'INDETERMINADO'
        }
        $divergentList = @($namingData.divergent) -join ','
        $namingRaw = "status=$($namingData.status); divergent=$divergentList; total=$(@($namingData.all).Count)"
    } catch {
        $namingRaw = $_.Exception.Message.Trim()
        $namingStatus = 'INDETERMINADO'
    }
} else {
    $namingRaw = 'last_xpz_materialization_run_at ausente; naming nao auditado'
}

$packagesDir = Join-Path $KbRoot 'PacotesGeradosParaImportacaoNaKbNoGenexus'
$packageDirExists = Test-Path -LiteralPath $packagesDir -PathType Container
$hasSourceSanityWrapper = $SourceSanityWrapperPath -and (Test-Path -LiteralPath $SourceSanityWrapperPath -PathType Leaf)
$hasPackageCollisionWrapper = $PackageCollisionWrapperPath -and (Test-Path -LiteralPath $PackageCollisionWrapperPath -PathType Leaf)

if ($packageDirExists -or $hasSourceSanityWrapper -or $hasPackageCollisionWrapper) {
    if ($hasSourceSanityWrapper -and $hasPackageCollisionWrapper) {
        $packageAuditStatus = 'OK'
    } else {
        $packageAuditStatus = 'PENDENTE'
    }
} else {
    $packageAuditStatus = 'NAO_ADOTADO'
}

$packageEvidenceParts = @()
$packageEvidenceParts += ('packages_dir={0}' -f $(if ($packageDirExists) { 'presente' } else { 'ausente' }))
$packageEvidenceParts += ('source_sanity_wrapper={0}' -f $(if ($hasSourceSanityWrapper) { 'presente' } else { 'ausente' }))
$packageEvidenceParts += ('package_collision_wrapper={0}' -f $(if ($hasPackageCollisionWrapper) { 'presente' } else { 'ausente' }))
$packageEvidence = $packageEvidenceParts -join '; '

$declarativeFiles = @('AGENTS.md', 'README.md') | ForEach-Object { Join-Path $KbRoot $_ }
$declarativeDriftEntries = @()
$declarativeIgnoreCase = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
$declarativeDriftPattern = [regex]::new('\blast_(xpz_materialization|index_build)_run_at\b[^\r\n]*?[:=][^\r\n]*?\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}', $declarativeIgnoreCase)
foreach ($declarativePath in $declarativeFiles) {
    if (-not (Test-Path -LiteralPath $declarativePath -PathType Leaf)) { continue }
    $declarativeText = [System.IO.File]::ReadAllText($declarativePath)
    $driftMatches = $declarativeDriftPattern.Matches($declarativeText)
    if ($driftMatches.Count -gt 0) {
        $driftFields = @($driftMatches | ForEach-Object { (@($_.Value -split '[:=]', 2))[0].Trim().Trim('`').Trim() } | Sort-Object -Unique)
        $declarativeDriftEntries += ('{0}:{1}' -f (Split-Path -Leaf $declarativePath), ($driftFields -join ','))
    }
}
if ($declarativeDriftEntries.Count -gt 0) {
    $declarativeStatus = 'DRIFT_TIMESTAMPS_LITERAIS'
    $declarativeEvidence = $declarativeDriftEntries -join '; '
    $declarativeRecommendedAction = 'remover timestamps literais de AGENTS.md/README.md e substituir por ponteiros as fontes autoritativas; nao atualizar os valores literais'
} else {
    $declarativeStatus = 'OK'
    $declarativeEvidence = 'sem timestamps literais de last_xpz_materialization_run_at ou last_index_build_run_at em AGENTS.md/README.md locais'
    $declarativeRecommendedAction = $null
}
$hasDeclarativeDrift = $declarativeStatus -ne 'OK'

# Registro de eventos pos-build (dimensao pos-build/registro). Evidencia: para cada environment, o JSON
# de build mais recente em Temp\ cujo stdoutSignals.postBuildEvents tenha eventos nao inertes. Sem
# registro (noEntryForEnvironment) e com evento a registrar, o environment fica PENDENTE; sem nenhum JSON de
# build com eventos, ou com o mais recente so com linhas por arquivo do contorno do compressor e sem outra
# pendencia, o resultado e SEM_EVIDENCIA (informativo, nao pendencia nem limpo). Reusa os motores de classificacao
# e de estado de registro (mesmos de Register-GeneXusKbPostBuildEvents.ps1 e dos wrappers de build).
. (Join-Path $scriptDir 'GeneXusMsBuildPostBuildEventsSupport.ps1')
. (Join-Path $scriptDir 'GeneXusKbDeploymentEnvironmentSupport.ps1')
$postBuildRegistryStatus = 'SEM_EVIDENCIA'
$postBuildRegistryEvidence = 'sem registro, espelho ou JSON de build com eventos pos-build em Temp\ (rodar um build para evidenciar)'
$postBuildMetadataPath = Join-Path $KbRoot 'kb-source-metadata.md'
$postBuildTempRoot = Join-Path $KbRoot 'Temp'
$postBuildLatestByEnv = @{}
$postBuildUsableTimeByEnv = @{}
if (Test-Path -LiteralPath $postBuildTempRoot -PathType Container) {
    $postBuildJsonFiles = @(Get-ChildItem -LiteralPath $postBuildTempRoot -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending)
    foreach ($postBuildJsonFile in $postBuildJsonFiles) {
        try {
            $postBuildDoc = (Get-Content -LiteralPath $postBuildJsonFile.FullName -Raw) | ConvertFrom-Json -ErrorAction Stop
        } catch {
            continue
        }
        if ($null -eq $postBuildDoc.PSObject.Properties['stdoutSignals'] -or $null -eq $postBuildDoc.stdoutSignals) { continue }
        if ($null -eq $postBuildDoc.stdoutSignals.PSObject.Properties['postBuildEvents']) { continue }
        if ($null -eq $postBuildDoc.PSObject.Properties['observedContext'] -or $null -eq $postBuildDoc.observedContext) { continue }
        if ($null -eq $postBuildDoc.observedContext.PSObject.Properties['ActiveEnvironment']) { continue }
        $postBuildEnvName = [string]$postBuildDoc.observedContext.ActiveEnvironment
        if ([string]::IsNullOrWhiteSpace($postBuildEnvName)) { continue }
        $postBuildEnvName = $postBuildEnvName.Trim()
        # Build com diagnostico utilizavel mais recente por environment (com ou sem eventos), para o aviso de
        # build mais novo sem diagnostico utilizavel (abaixo).
        if (-not $postBuildUsableTimeByEnv.ContainsKey($postBuildEnvName)) { $postBuildUsableTimeByEnv[$postBuildEnvName] = $postBuildJsonFile.LastWriteTime }
        if ($postBuildLatestByEnv.ContainsKey($postBuildEnvName)) { continue }
        $postBuildExecutable = @(@($postBuildDoc.stdoutSignals.postBuildEvents) | Where-Object {
            -not [string]::IsNullOrWhiteSpace($_) -and -not (Test-GeneXusPostBuildEventInert -Line $_)
        })
        if ($postBuildExecutable.Count -eq 0) { continue }
        # A linha por arquivo do contorno do compressor nao e evento a registrar. Sai da lista depois da escolha do
        # build, para um build so com essas linhas nao devolver a avaliacao a um build mais antigo.
        $postBuildRegistrable = @($postBuildExecutable | Where-Object { -not (Test-GeneXusPostBuildCompressorFixLine -Line $_) })
        # Fatos do build para o veredito de base (suporte compartilhado, o mesmo usado pelo Register).
        $postBuildLatestByEnv[$postBuildEnvName] = [pscustomobject]@{
            file  = $postBuildJsonFile.FullName
            # Rotulo na evidencia: caminho relativo a Temp\ (as copias de BuildAll e SpecifyGenerate dividem a mesma
            # pasta, entao so a pasta pai nao identifica o JSON; e este arquivo que vai em -BuildResultJsonPath).
            label = [System.IO.Path]::GetRelativePath($postBuildTempRoot, $postBuildJsonFile.FullName)
            time  = $postBuildJsonFile.LastWriteTime
            count = $postBuildRegistrable.Count
            compressorLineCount = $postBuildExecutable.Count - $postBuildRegistrable.Count
            lines = @($postBuildRegistrable | ForEach-Object { $_.Trim() })
            facts = Get-GeneXusPostBuildBaseFacts -BuildJson $postBuildDoc
        }
    }
}
# Espelho legivel "## Eventos pos-build registrados" (subsecao "### env: X", linhas "- `evento`").
# Auditoria humana, mas a auditoria usa para checar forma (familia x legada) e divergencia com o campo,
# inclusive sem build. Ausencia da secao = sem espelho (nao e divergencia).
$postBuildMirror = @{}
$postBuildMirrorPresent = $false
if (Test-Path -LiteralPath $postBuildMetadataPath -PathType Leaf) {
    $postBuildMirrorEnv = $null
    $postBuildInMirror = $false
    foreach ($postBuildMetaLine in @(Get-Content -LiteralPath $postBuildMetadataPath)) {
        $postBuildTrim = $postBuildMetaLine.Trim()
        if ($postBuildTrim -eq '## Eventos pos-build registrados') {
            $postBuildInMirror = $true
            $postBuildMirrorPresent = $true
            $postBuildMirrorEnv = $null
            continue
        }
        if ($postBuildInMirror -and $postBuildTrim -match '^##\s') { $postBuildInMirror = $false; $postBuildMirrorEnv = $null; continue }
        if (-not $postBuildInMirror) { continue }
        if ($postBuildTrim -match '^###\s+env:\s*(.+)$') {
            $postBuildMirrorEnv = $Matches[1].Trim()
            if (-not $postBuildMirror.ContainsKey($postBuildMirrorEnv)) { $postBuildMirror[$postBuildMirrorEnv] = @() }
            continue
        }
        if ($null -ne $postBuildMirrorEnv -and $postBuildTrim -match '^-\s+`(.+)`$') {
            $postBuildMirror[$postBuildMirrorEnv] += $Matches[1]
        }
    }
}

# Campo kb_environment_post_build_event_hashes (autoridade para o build) e uniao de environments.
$postBuildFieldMap = $null
if (Test-Path -LiteralPath $postBuildMetadataPath -PathType Leaf) {
    $postBuildFieldMap = (Read-GeneXusKbDeploymentMetadataFields -MetadataPath $postBuildMetadataPath).kb_environment_post_build_event_hashes
}
$postBuildEnvs = @{}
foreach ($postBuildKey in $postBuildLatestByEnv.Keys) { $postBuildEnvs[$postBuildKey] = $true }
foreach ($postBuildKey in $postBuildMirror.Keys) { $postBuildEnvs[$postBuildKey] = $true }
if ($null -ne $postBuildFieldMap) {
    foreach ($postBuildKey in $postBuildFieldMap.Keys) { $postBuildEnvs[$postBuildKey] = $true }
}

if ($postBuildEnvs.Count -gt 0) {
    $postBuildParts = @()
    $postBuildPendingEnvs = @()
    $postBuildUnknownEnvs = @()
    foreach ($postBuildEnvKey in @($postBuildEnvs.Keys | Sort-Object)) {
        $postBuildRegistry = Get-GeneXusPostBuildEventRegistryState -MetadataPath $postBuildMetadataPath -EnvironmentName $postBuildEnvKey
        # Hashes registrados no campo (forma de familia ou legada), comparados sem diferenciar caixa.
        $postBuildRegisteredSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($postBuildRegisteredHash in @($postBuildRegistry.hashes)) {
            if (-not [string]::IsNullOrWhiteSpace($postBuildRegisteredHash)) { [void]$postBuildRegisteredSet.Add($postBuildRegisteredHash.Trim()) }
        }
        $postBuildReasons = @()
        $postBuildPending = $false
        $postBuildHasBuild = $postBuildLatestByEnv.ContainsKey($postBuildEnvKey)
        $postBuildAction = 'regravar com Register-*KbPostBuildEvents.ps1'

        # 1) Pareamento espelho x campo, sem build. Cada linha do espelho casa com um hash do campo na forma
        #    de familia ou na legada. Linha sem par ou hash do campo sem linha = divergencia (sempre PENDENTE,
        #    regravar). Par obtido so pela forma legada = forma legada (PENDENTE, regravar).
        $postBuildMirrorLines = @()
        if ($postBuildMirror.ContainsKey($postBuildEnvKey)) { $postBuildMirrorLines = @($postBuildMirror[$postBuildEnvKey]) }
        $postBuildLegacyForm = 0
        if ($postBuildMirrorPresent) {
            $postBuildMatched = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            $postBuildUnpaired = 0
            foreach ($postBuildMirrorLine in $postBuildMirrorLines) {
                $postBuildFamilyHash = Get-GeneXusPostBuildEventFamilyHash -Line $postBuildMirrorLine
                if ($postBuildRegisteredSet.Contains($postBuildFamilyHash)) {
                    [void]$postBuildMatched.Add($postBuildFamilyHash)
                    continue
                }
                $postBuildLegacyHash = Get-GeneXusPostBuildEventNormalizedHash -Line $postBuildMirrorLine
                if ($postBuildRegisteredSet.Contains($postBuildLegacyHash)) {
                    [void]$postBuildMatched.Add($postBuildLegacyHash)
                    $postBuildLegacyForm++
                    continue
                }
                $postBuildUnpaired++
            }
            if ($postBuildUnpaired -gt 0 -or $postBuildMatched.Count -ne $postBuildRegisteredSet.Count) {
                $postBuildReasons += "espelho divergente do campo ($postBuildAction)"
                $postBuildPending = $true
            } elseif ($postBuildLegacyForm -gt 0) {
                $postBuildReasons += "forma legada=$postBuildLegacyForm ($postBuildAction)"
                $postBuildPending = $true
            }
        }

        # 3) Cobertura pelo build mais recente com eventos (quando existir).
        if ($postBuildHasBuild) {
            $postBuildEntry = $postBuildLatestByEnv[$postBuildEnvKey]
            if ($postBuildEntry.compressorLineCount -gt 0) {
                $postBuildReasons += "linhas do contorno do compressor desconsideradas=$($postBuildEntry.compressorLineCount)"
            }
            if ($postBuildEntry.count -eq 0) {
                $postBuildReasons += "nenhum evento a registrar no build Temp\$($postBuildEntry.label)"
            } elseif ($postBuildRegistry.state -ne 'available') {
                $postBuildReasons += "sem registro (build Temp\$($postBuildEntry.label); $postBuildAction)"
                $postBuildPending = $true
            } else {
                $postBuildUnregistered = 0
                $postBuildLegacyOnly = 0
                foreach ($postBuildLine in @($postBuildEntry.lines)) {
                    if ($postBuildRegisteredSet.Contains((Get-GeneXusPostBuildEventFamilyHash -Line $postBuildLine))) { continue }
                    if ($postBuildRegisteredSet.Contains((Get-GeneXusPostBuildEventNormalizedHash -Line $postBuildLine))) {
                        $postBuildLegacyOnly++
                    } else {
                        $postBuildUnregistered++
                    }
                }
                if ($postBuildUnregistered -gt 0) {
                    $postBuildReasons += "sem registro=$postBuildUnregistered (build Temp\$($postBuildEntry.label); $postBuildAction)"
                    $postBuildPending = $true
                }
                if ($postBuildLegacyOnly -gt 0) {
                    $postBuildReasons += "so na forma legada=$postBuildLegacyOnly (build Temp\$($postBuildEntry.label); $postBuildAction)"
                    $postBuildPending = $true
                }
            }
        }

        if ($postBuildPending) {
            $postBuildPendingEnvs += $postBuildEnvKey
        } elseif ($postBuildHasBuild -and $postBuildLatestByEnv[$postBuildEnvKey].count -eq 0) {
            $postBuildUnknownEnvs += $postBuildEnvKey
        } elseif ($postBuildHasBuild) {
            $postBuildReasons += ('registro coerente com o build Temp\{0}' -f $postBuildLatestByEnv[$postBuildEnvKey].label)
        } elseif ($postBuildMirrorLines.Count -gt 0) {
            $postBuildReasons += 'registro de familia coerente com o espelho; sem build para conferir cobertura'
            $postBuildUnknownEnvs += $postBuildEnvKey
        } else {
            $postBuildReasons += 'sem espelho e sem build: forma do registro nao confirmada'
            $postBuildUnknownEnvs += $postBuildEnvKey
        }
        $postBuildParts += ('{0}: {1}' -f $postBuildEnvKey, ($postBuildReasons -join '; '))
    }
    $postBuildRegistryEvidence = $postBuildParts -join ' | '
    $postBuildRegistryStatus = if ($postBuildPendingEnvs.Count -gt 0) {
        'PENDENTE'
    } elseif ($postBuildUnknownEnvs.Count -gt 0) {
        'SEM_EVIDENCIA'
    } else {
        'OK'
    }
}
$hasPostBuildRegistryPendencies = $postBuildRegistryStatus -eq 'PENDENTE'

# Base do registro (dimensao pos-build/base): informa se o build mais recente com eventos serve de base para
# registrar. A linha e agregada (NAO_APTO se algum environment nao serve); o veredito de cada environment fica na
# evidencia ("<env>: apto" / "<env>: nao apto"). Informativa: nao altera o estado sugerido. Evita que o agente tenha de
# interpretar o JSON de build: um build nao apto exige build novo antes de qualquer registro. Build so com linhas do
# contorno do compressor nao tem o que registrar: nao e apto nem nao apto, e nao conta no agregado (sem outro environment,
# SEM_EVIDENCIA).
$postBuildBaseStatus = 'SEM_EVIDENCIA'
$postBuildBaseEvidence = 'sem JSON de build com eventos pos-build em Temp\ (rodar um build para evidenciar)'
if ($postBuildLatestByEnv.Count -gt 0) {
    $postBuildBaseParts = @()
    $postBuildBaseAccepted = 0
    $postBuildBaseRejected = 0
    foreach ($postBuildBaseEnv in @($postBuildLatestByEnv.Keys | Sort-Object)) {
        $postBuildBaseEntry = $postBuildLatestByEnv[$postBuildBaseEnv]
        $postBuildBaseFile = "Temp\$($postBuildBaseEntry.label)"
        if ($postBuildBaseEntry.count -eq 0) {
            $postBuildBaseParts += ('{0}: nenhum evento a registrar (build {1})' -f $postBuildBaseEnv, $postBuildBaseFile)
            continue
        }
        $postBuildBaseVerdict = Get-GeneXusPostBuildBaseVerdict -Facts $postBuildBaseEntry.facts
        if ($postBuildBaseVerdict.ok) {
            $postBuildBaseAccepted++
            $postBuildBaseParts += ('{0}: apto ({1}; build {2})' -f $postBuildBaseEnv, $postBuildBaseVerdict.reason, $postBuildBaseFile)
        } else {
            $postBuildBaseRejected++
            $postBuildBaseParts += ('{0}: nao apto ({1}; build {2}); gerar build novo antes de registrar' -f $postBuildBaseEnv, $postBuildBaseVerdict.reason, $postBuildBaseFile)
        }
    }
    $postBuildBaseEvidence = $postBuildBaseParts -join ' | '
    if ($postBuildBaseRejected -gt 0) {
        $postBuildBaseStatus = 'NAO_APTO'
    } elseif ($postBuildBaseAccepted -gt 0) {
        $postBuildBaseStatus = 'APTO'
    }
}

# Build mais novo sem diagnostico utilizavel (informativo, nao muda status): os wrappers gravam a copia do
# diagnostico em Temp\xpz-msbuild-build\ tambem na recuperacao e na falha padrao. Esses JSONs nao trazem
# stdoutSignals ou observedContext.ActiveEnvironment e nao entram na avaliacao; trazem validationEnvironment
# quando o environment era conhecido. A comparacao e por environment: para cada environment, a copia sem
# diagnostico mais recente avisa quando nao ha build utilizavel mais novo desse environment. Sem environment
# identificado, avisa quando algum environment avaliado tem build mais antigo que a copia (ou nenhum foi avaliado).
$postBuildNewestNotes = [System.Collections.Generic.List[string]]::new()
$postBuildCopyRoot = Join-Path $postBuildTempRoot 'xpz-msbuild-build'
if (Test-Path -LiteralPath $postBuildCopyRoot -PathType Container) {
    $postBuildUnusableByEnv = @{}
    $postBuildCopies = @(Get-ChildItem -LiteralPath $postBuildCopyRoot -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(buildall|specifygenerate)-.+\.json$' } |
        Sort-Object LastWriteTime -Descending)
    foreach ($postBuildCopy in $postBuildCopies) {
        $postBuildCopyUsable = $false
        $postBuildCopyEnv = ''
        try {
            $postBuildCopyDoc = (Get-Content -LiteralPath $postBuildCopy.FullName -Raw) | ConvertFrom-Json -ErrorAction Stop
            $postBuildCopyUsable = ($null -ne $postBuildCopyDoc.PSObject.Properties['stdoutSignals'] -and $null -ne $postBuildCopyDoc.stdoutSignals -and
                $null -ne $postBuildCopyDoc.PSObject.Properties['observedContext'] -and $null -ne $postBuildCopyDoc.observedContext -and
                $null -ne $postBuildCopyDoc.observedContext.PSObject.Properties['ActiveEnvironment'] -and
                -not [string]::IsNullOrWhiteSpace([string]$postBuildCopyDoc.observedContext.ActiveEnvironment))
            if ($null -ne $postBuildCopyDoc.PSObject.Properties['validationEnvironment'] -and -not [string]::IsNullOrWhiteSpace([string]$postBuildCopyDoc.validationEnvironment)) {
                $postBuildCopyEnv = ([string]$postBuildCopyDoc.validationEnvironment).Trim()
            }
        } catch {
            $postBuildCopyUsable = $false
        }
        if ($postBuildCopyUsable) { continue }
        if (-not $postBuildUnusableByEnv.ContainsKey($postBuildCopyEnv)) { $postBuildUnusableByEnv[$postBuildCopyEnv] = $postBuildCopy }
    }
    foreach ($postBuildCopyEnvKey in @($postBuildUnusableByEnv.Keys | Sort-Object)) {
        $postBuildCopy = $postBuildUnusableByEnv[$postBuildCopyEnvKey]
        if ($postBuildCopyEnvKey -ne '') {
            if ($postBuildUsableTimeByEnv.ContainsKey($postBuildCopyEnvKey) -and $postBuildUsableTimeByEnv[$postBuildCopyEnvKey] -ge $postBuildCopy.LastWriteTime) { continue }
            if ($postBuildLatestByEnv.ContainsKey($postBuildCopyEnvKey)) {
                $postBuildNewestNotes.Add(('build mais recente {0} do environment {1} sem diagnostico utilizavel (recuperacao ou falha); avaliacao pelo build anterior desse environment' -f $postBuildCopy.Name, $postBuildCopyEnvKey))
            } else {
                $postBuildNewestNotes.Add(('build mais recente {0} do environment {1} sem diagnostico utilizavel (recuperacao ou falha); nenhum build anterior avaliado para esse environment' -f $postBuildCopy.Name, $postBuildCopyEnvKey))
            }
            continue
        }
        if ($postBuildLatestByEnv.Count -eq 0) {
            $postBuildNewestNotes.Add(('build mais recente {0} sem diagnostico utilizavel e sem environment identificado (recuperacao ou falha); nenhum build anterior avaliado' -f $postBuildCopy.Name))
            continue
        }
        $postBuildStaleEnvs = @($postBuildLatestByEnv.Keys | Where-Object { $postBuildUsableTimeByEnv[$_] -lt $postBuildCopy.LastWriteTime } | Sort-Object)
        if ($postBuildStaleEnvs.Count -gt 0) {
            $postBuildNewestNotes.Add(('build mais recente {0} sem diagnostico utilizavel e sem environment identificado (recuperacao ou falha); pode ser de {1}, avaliado por build anterior' -f $postBuildCopy.Name, ($postBuildStaleEnvs -join ', ')))
        }
    }
}
foreach ($postBuildNewestNote in $postBuildNewestNotes) {
    $postBuildRegistryEvidence = ('{0} | {1}' -f $postBuildRegistryEvidence, $postBuildNewestNote)
    $postBuildBaseEvidence = ('{0} | {1}' -f $postBuildBaseEvidence, $postBuildNewestNote)
}

# Dimensao importacao_msbuild (regra 8.g6.i), informativa: evidencia objetiva de uso do fluxo de importacao
# headless (Invoke-GeneXusXpzImport.ps1). Mera existencia de PacotesGeradosParaImportacaoNaKbNoGenexus nao
# basta. Evidencia suficiente: artefato nominal de importacao em Temp\ ou em qualquer subpasta, ou wrapper local
# Invoke-*KbXpzImport.ps1. Referencia documental em AGENTS.md/README.md NAO conta: o modelo AGENTS.md.example ja
# traz instrucoes genericas sobre importacao headless, e toda pasta criada a partir dele daria ADOTADO.
# msbuild.stdout.log NAO conta: BuildAll, SpecifyGenerate, exportacao e outros scripts MSBuild tambem o gravam.
# Os nomes abaixo sao proprios da importacao (real ou preview) ou de convencao de redirecionamento.
$importMsbuildStatus = 'NAO_ADOTADO'
$importMsbuildEvidence = 'sem artefato de importacao em Temp\ (nem subpastas) e sem wrapper local Invoke-*KbXpzImport.ps1'
$importArtifactNames = @('import.json', 'import.log', 'import.monitor.log', 'import-real.msbuild', 'import-preview.msbuild', 'msbuild.import.signals.json')
$importArtifact = $null
if (Test-Path -LiteralPath $postBuildTempRoot -PathType Container) {
    $importArtifact = Get-ChildItem -LiteralPath $postBuildTempRoot -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $importArtifactNames -contains $_.Name.ToLowerInvariant() } |
        Select-Object -First 1
}
$importWrapper = $null
$importScriptsDir = Join-Path $KbRoot 'scripts'
if (Test-Path -LiteralPath $importScriptsDir -PathType Container) {
    $importWrapper = Get-ChildItem -LiteralPath $importScriptsDir -File -Filter 'Invoke-*KbXpzImport.ps1' -ErrorAction SilentlyContinue |
        Select-Object -First 1
}
$importParts = @()
if ($null -ne $importArtifact) { $importParts += ('artefato de importacao: {0}' -f [System.IO.Path]::GetRelativePath($KbRoot, $importArtifact.FullName)) }
if ($null -ne $importWrapper) { $importParts += ('wrapper local: scripts\{0}' -f $importWrapper.Name) }
if ($importParts.Count -gt 0) {
    $importMsbuildStatus = 'ADOTADO'
    $importMsbuildEvidence = $importParts -join ' | '
}

$inventoryScriptPath = Join-Path $scriptDir 'Test-XpzWrapperInventory.ps1'
$examplesPath = Join-Path (Split-Path -Parent $scriptDir) 'xpz-kb-parallel-setup\examples'
$inventoryStatus = 'INVENTORY_UNKNOWN'
if (Test-Path -LiteralPath $inventoryScriptPath -PathType Leaf) {
    try {
        $inventoryOutput = (& $inventoryScriptPath -KbParallelRoot $KbRoot -SkillsExamplesPath $examplesPath 2>&1 |
            ForEach-Object { $_.ToString() }) -join ' '
        $inventoryStatus = $inventoryOutput.Trim()
    } catch {
        $inventoryStatus = "INVENTORY_UNKNOWN: $($_.Exception.Message.Trim())"
    }
} else {
    $inventoryStatus = 'INVENTORY_UNKNOWN: motor Test-XpzWrapperInventory.ps1 ausente'
}

# Regex de pendencia metodologica do inventario: somente estes 5 tokens bloqueiam o estado de setup.
# INVENTORY_UNKNOWN bloqueia porque o inventario nao concluiu (nao conferiu os wrappers).
# Deliberadamente FORA daqui (por construcao, nao por acaso): INVENTORY_ENGINE_DIAGNOSTIC (infra do
# repo de skills), INVENTORY_SURFACE_ADVISORY (reducao opcional/ValidateSet do diff de superficie) e
# INVENTORY_HELP_ADVISORY (comment-based help: ajuda invisivel, .PARAMETER orfao, flag desconhecida
# em script simple) — todos sao avisos consultivos que NAO bloqueiam. A perda de contrato obrigatorio
# do diff de superficie e a flag orfa no .EXAMPLE de script advanced ja chegam aqui via
# INVENTORY_CUSTOMIZED (reasons surface_mismatch / help_example_undeclared_param). NAO adicionar os
# rotulos de aviso a este regex (guarda-regressao: Test-XpzWrapperInventorySelfTest.ps1).
$hasInventoryMethodologyPendencies = $inventoryStatus -match '\b(INVENTORY_GAPS|INVENTORY_SHORT_NAMING|INVENTORY_CUSTOMIZED|INVENTORY_LEGACY_ORPHANS|INVENTORY_UNKNOWN)\b'
$hasMetadataWrapperPendencies = $metadataWrapperStatus -ne 'OK'
$hasDeploymentMetadataPendencies = $deploymentMetadataStatus -in @('BLOCK', 'PENDENTE')

# Areas de XPZ: auditoria so diagnostica; Invoke-XpzTransferAreaMigration (biblioteca) planeja e aplica.
. (Join-Path $scriptDir 'XpzProtectedAreaSupport.ps1')
$transferAreas = Get-XpzTransferAreaState -ParallelKbRoot (Split-Path -Parent $metadataPath)
$transferAreaStatus = 'OK'
$transferAreaEvidence = "$($transferAreas.InboxPath) | $($transferAreas.ArchivePath)"
if (-not $transferAreas.Ready) {
    $transferAreaStatus = 'PENDENTE'
    if ($transferAreas.Collision) { $transferAreaStatus = 'COLISAO' }
    $transferAreaEvidence = $transferAreas.Reason
}
$transferAreaGitIgnore = Get-XpzTransferAreaGitIgnoreState -ParallelKbRoot $transferAreas.Root
# O agente pode receber o SKILL.md truncado; premissa e ordem seguem na propria saida.
$transferAreaConfirm = $null
$transferAreaPlan = $null
if (-not $transferAreas.Ready) {
    if ($transferAreas.LegacyExists) {
        $unmarked = @($transferAreas.LegacyUnmarkedXpz)
        $transferAreaConfirm = "a migracao assume que os $($transferAreas.LegacyFileCount) arquivo(s) de XpzExportadosPelaIDE ja foram sincronizados; $($unmarked.Count) .xpz sem prefixo processado_"
        if ($unmarked.Count -gt 0) {
            $transferAreaConfirm += " (nao prova pendencia; perguntar ao usuario): $(@($unmarked | Select-Object -First 20) -join ' | ')"
            if ($unmarked.Count -gt 20) { $transferAreaConfirm += " | ... mais $($unmarked.Count - 20)" }
        }
    }
    $transferAreaPlan = 'antes de propor o plano, ler a secao "Migracao das areas de XPZ" em xpz-kb-parallel-setup/SKILL.md; ordem: 1) confirmar a premissa com o usuario; 2) .gitignore; 3) Invoke-XpzTransferAreaMigration, primeiro sem -Apply (com .xpz sem prefixo, -Apply exige -UserConfirmedAllSynced, so depois do sim do usuario); 4) wrappers locais; 5) AGENTS.md, README.md e monitor; 6) export da IDE para a entrada nova; 7) reauditar'
    if ($transferAreas.Collision) {
        $transferAreaPlan = 'nao migrar: preservar as duas pastas e decidir com o usuario; ler a secao "Migracao das areas de XPZ" em xpz-kb-parallel-setup/SKILL.md'
    }
}

$suggestedState = switch ($true) {
    ($powerShellRuntimeStatus -ne 'OK') { 'runtime_powershell_bloqueado'; break }
    ($transferAreaStatus -ne 'OK') { 'atualizacao_metodologica_pendente'; break }
    ($syncStatus -eq 'PENDENTE') { 'pronto_para_primeira_materializacao'; break }
    ($namingStatus -eq 'DIVERGENT') { 'naming_objetos_da_kb_pendente'; break }
    ($hasMetadataWrapperPendencies) { 'atualizacao_metodologica_pendente'; break }
    ($hasDeploymentMetadataPendencies) { 'atualizacao_metodologica_pendente'; break }
    ($hasPostBuildRegistryPendencies) { 'atualizacao_metodologica_pendente'; break }
    ($hasInventoryMethodologyPendencies) { 'atualizacao_metodologica_pendente'; break }
    ($hasDeclarativeDrift) { 'atualizacao_metodologica_pendente'; break }
    ($syncStatus -eq 'OK' -and $gateStatus -eq 'OK' -and $inventorySemanticStatus -eq 'OK' -and $packageAuditStatus -eq 'OK') { 'materializado_e_indice_validado'; break }
    ($syncStatus -eq 'OK' -and $gateStatus -eq 'OK' -and $inventorySemanticStatus -eq 'OK' -and $packageAuditStatus -eq 'NAO_ADOTADO') { 'materializado_e_indice_validado'; break }
    ($syncStatus -eq 'OK' -and $gateStatus -eq 'OK' -and $inventorySemanticStatus -eq 'OK' -and $packageAuditStatus -eq 'PENDENTE') { 'auditoria_de_empacotamento_pendente'; break }
    # Estado nao previsto nas regras acima e pendencia, nunca sucesso.
    default { 'estado_nao_modelado' }
}

# A auditoria e a fonte da assinatura repassada ao motor de gravacao e copiada no handoff.
$signatureScriptPath = Join-Path $scriptDir 'Get-XpzSetupContractSignature.ps1'
if (-not (Test-Path -LiteralPath $signatureScriptPath -PathType Leaf)) {
    throw "BLOCK: motor de assinatura do contrato de setup ausente: $signatureScriptPath"
}
$signatureJson = & $signatureScriptPath -SkillsRoot (Split-Path -Parent $scriptDir) -AsJson
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace([string]$signatureJson)) {
    throw "BLOCK: nao foi possivel calcular assinatura atual do contrato de setup"
}
$setupContractSignature = $signatureJson | ConvertFrom-Json

Emit-Line -Key 'powershell/runtime' -Value $powerShellRuntimeStatus
Emit-Line -Key 'powershell/runtime.evidencia' -Value $(if ($powerShellRuntimeRaw) { $powerShellRuntimeRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
Emit-Line -Key 'powershell/runtime.detecao' -Value $powerShellRuntimeDetection['source']
Emit-Line -Key 'areas-xpz/estrutura' -Value $transferAreaStatus
Emit-Line -Key 'areas-xpz/estrutura.evidencia' -Value $transferAreaEvidence
Emit-Line -Key 'areas-xpz/gitignore' -Value $transferAreaGitIgnore
if ($transferAreaConfirm) { Emit-Line -Key 'areas-xpz/confirmar' -Value $transferAreaConfirm }
if ($transferAreaPlan) { Emit-Line -Key 'areas-xpz/roteiro' -Value $transferAreaPlan }
if (-not [string]::IsNullOrWhiteSpace($transferAreas.Notice)) {
    Emit-Line -Key 'areas-xpz/aviso' -Value $transferAreas.Notice
}
Emit-Line -Key 'sync/materializacao' -Value $syncStatus
Emit-Line -Key 'sync/materializacao.evidencia' -Value $syncEvidence
Emit-Line -Key 'naming/objetos-da-kb' -Value $namingStatus
Emit-Line -Key 'naming/objetos-da-kb.evidencia' -Value $(if ($namingRaw) { $namingRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
Emit-Line -Key 'indice/gate' -Value $gateStatus
Emit-Line -Key 'indice/gate.evidencia' -Value $(if ($gateRaw) { $gateRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
Emit-Line -Key 'indice/gravabilidade.cobertura' -Value $writabilityCoverage
if (-not [string]::IsNullOrWhiteSpace($writabilityCoverageWarning)) {
    Emit-Line -Key 'indice/gravabilidade.aviso' -Value $writabilityCoverageWarning
}
Emit-Line -Key 'indice/mascara' -Value $sourceMaskDegraded
if (-not [string]::IsNullOrWhiteSpace($sourceMaskDegradedWarning)) {
    Emit-Line -Key 'indice/mascara.aviso' -Value $sourceMaskDegradedWarning
}
Emit-Line -Key 'indice/semantica' -Value $inventorySemanticStatus
Emit-Line -Key 'indice/semantica.evidencia' -Value $(if ($gateRaw) { $gateRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
Emit-Line -Key 'metadata wrapper' -Value $metadataWrapperStatus
Emit-Line -Key 'metadata wrapper.evidencia' -Value $(if ($metadataWrapperRaw) { $metadataWrapperRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
Emit-Line -Key 'metadata/deploy' -Value $deploymentMetadataStatus
Emit-Line -Key 'metadata/deploy.evidencia' -Value $(if ($deploymentMetadataRaw) { $deploymentMetadataRaw.Replace([Environment]::NewLine, ' | ') } else { '(sem saida)' })
Emit-Line -Key 'pos-build/registro' -Value $postBuildRegistryStatus
Emit-Line -Key 'pos-build/registro.evidencia' -Value $postBuildRegistryEvidence
Emit-Line -Key 'pos-build/base' -Value $postBuildBaseStatus
Emit-Line -Key 'pos-build/base.evidencia' -Value $postBuildBaseEvidence
Emit-Line -Key 'importacao_msbuild' -Value $importMsbuildStatus
Emit-Line -Key 'importacao_msbuild.evidencia' -Value $importMsbuildEvidence
Emit-Line -Key 'empacotamento local' -Value $packageAuditStatus
Emit-Line -Key 'empacotamento local.evidencia' -Value $packageEvidence
Emit-Line -Key 'declarativo/timestamps' -Value $declarativeStatus
Emit-Line -Key 'declarativo/timestamps.evidencia' -Value $declarativeEvidence
if (-not [string]::IsNullOrWhiteSpace($declarativeRecommendedAction)) {
    Emit-Line -Key 'declarativo/timestamps.acao_recomendada' -Value $declarativeRecommendedAction
}
if ($inventoryStatus -match '\|') {
    foreach ($inventoryPart in @($inventoryStatus -split '\|')) {
        $trimmedInventoryPart = $inventoryPart.Trim()
        if (-not [string]::IsNullOrWhiteSpace($trimmedInventoryPart)) {
            Emit-Line -Key 'wrappers/inventario' -Value $trimmedInventoryPart
        }
    }
} else {
    Emit-Line -Key 'wrappers/inventario' -Value $inventoryStatus
}
Emit-Line -Key 'setup_contract_signature_version' -Value ([string]$setupContractSignature.signatureVersion)
Emit-Line -Key 'setup_contract_signature_hash' -Value ([string]$setupContractSignature.signatureHash)
Emit-Line -Key 'estado_operacional_sugerido' -Value $suggestedState

if ($AsJson) { $script:emitted | ConvertTo-Json -Depth 5 }

} catch {
    # Excecao fora dos try/catch internos (ex.: kb-source-metadata.md ausente).
    # Sob -AsJson honra o contrato: estado bloqueante (auditoria_incompleta) +
    # error, nunca throw. Em texto re-lanca (default retrocompativel).
    if ($AsJson) {
        if (-not $script:emitted.Contains('estado_operacional_sugerido')) {
            $script:emitted['estado_operacional_sugerido'] = 'auditoria_incompleta'
        }
        $script:emitted['error'] = ($_.Exception.Message -replace '^BLOCK:\s*', '')
        $script:emitted | ConvertTo-Json -Depth 5
        exit 1
    }
    throw
}
