#requires -Version 7.4

<#
.SYNOPSIS
    Executa casos minimos de validação do inventario de wrappers XPZ.

.DESCRIPTION
    Cria uma pasta paralela temporaria e uma pasta temporaria de exemplos para validar
    que divergencia de #requires -Version classifica wrapper como CUSTOMIZADO, sem
    tratar Test-*KbPowerShellRuntime.ps1 como falso positivo. Também valida os sinais
    consultivos de wrappers recomendados ausentes e os sinais bloqueantes de scripts
    legados orfaos, e os motivos de INVENTORY_CUSTOMIZED: missing_AsJson_passthrough
    (K8/K9), source_mask_contract_missing (gate K9 com implementacao local sem
    emissao efetiva de source_mask_degraded; comentario, variavel morta, streams
    nao capturaveis como Write-Host/Write-Verbose/Write-Information/Out-Host e
    redirecionamento para null/arquivo contam como ausencia), consumes_legacy_text_stdout (Update-*KbFromXpz),
    unsafe_last_exitcode_after_ps1_engine (wrappers auditados que chamam motor PowerShell por variavel) e forwards_unknown_engine_param
    (repasse a motor compartilhado advanced de parametro nao-declarado; caso end-to-end).
    Valida ainda o diff de superficie wrapper-vs-molde (surface_mismatch -> INVENTORY_CUSTOMIZED;
    reducoes opcionais/ValidateSet -> INVENTORY_SURFACE_ADVISORY) em casos de unidade + end-to-end,
    o comment-based help (flag orfa no .EXAMPLE de script advanced -> INVENTORY_CUSTOMIZED
    reason=help_example_undeclared_param; ajuda invisivel -> INVENTORY_HELP_ADVISORY), o consumidor
    do contrato de cobertura de gravabilidade (molde real, delegador puro, raiz diferente,
    redirecionamento de stdout, copia local e hibrido) e a guarda-regressao que localiza por
    conteudo o regex de pendencia do agregador (Test-XpzSetupAudit.ps1) e falha se ele casar os
    rotulos de aviso.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $PSCommandPath
$inventoryScriptPath = Join-Path $scriptDir 'Test-XpzWrapperInventory.ps1'
# Dot-source do helper para os casos de UNIDADE do diff de superficie (Get-XpzWrapperSurfaceFinding).
. (Join-Path $scriptDir 'XpzWrapperEngineParamSupport.ps1')
# Fonte unica de encoding UTF-8 sem BOM (norma de reuso; ver 09-inventario, Utf8NoBomEncodingSupport.ps1).
. (Join-Path $scriptDir 'Utf8NoBomEncodingSupport.ps1')

function Assert-Contains {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,

        [Parameter(Mandatory = $true)]
        [string]$Pattern,

        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    if ($Text -notmatch $Pattern) {
        throw "ASSERT_FAILED: $Message | output=$Text"
    }
}

function Assert-NotContains {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,

        [Parameter(Mandatory = $true)]
        [string]$Pattern,

        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    if ($Text -match $Pattern) {
        throw "ASSERT_FAILED: $Message | output=$Text"
    }
}

# --- Auxiliares dos casos de UNIDADE do diff de superficie ---
$script:surfaceFixtureCounter = 0
$script:surfaceUtf8 = Get-Utf8NoBomEncoding

function New-SurfaceFixture {
    param([string]$Dir, [string]$Content)
    $script:surfaceFixtureCounter++
    $p = Join-Path $Dir ('sfx-{0}.ps1' -f $script:surfaceFixtureCounter)
    [System.IO.File]::WriteAllText($p, $Content, $script:surfaceUtf8)
    return $p
}

function Get-SurfaceReasonList {
    param([object[]]$Items)
    if (-not $Items) { return '' }
    return ((@($Items | ForEach-Object { [string]$_.Reason }) | Sort-Object) -join '|')
}

function Assert-Surface {
    # Compara os reasons (ordenados) de Blocking/Advisory de Get-XpzWrapperSurfaceFinding contra o esperado.
    param(
        [string]$Molde,
        [string]$Local,
        [string]$Dir,
        [string[]]$Block = @(),
        [string[]]$Adv = @(),
        [string]$Message
    )
    $moldePath = New-SurfaceFixture -Dir $Dir -Content $Molde
    $localPath = New-SurfaceFixture -Dir $Dir -Content $Local
    $finding = Get-XpzWrapperSurfaceFinding -MoldePath $moldePath -LocalPath $localPath
    $gotB = Get-SurfaceReasonList $finding.Blocking
    $gotA = Get-SurfaceReasonList $finding.Advisory
    $wantB = ((@($Block) | Sort-Object) -join '|')
    $wantA = ((@($Adv) | Sort-Object) -join '|')
    if ($gotB -ne $wantB) { throw "ASSERT_FAILED: $Message (blocking) esperado=[$wantB] obtido=[$gotB]" }
    if ($gotA -ne $wantA) { throw "ASSERT_FAILED: $Message (advisory) esperado=[$wantA] obtido=[$gotA]" }
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-wrapper-inventory-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
$kbRoot = Join-Path $tempRoot 'Kb'
$scriptsPath = Join-Path $kbRoot 'scripts'
$examplesPath = Join-Path $tempRoot 'examples'

try {
    [void](New-Item -ItemType Directory -Path $scriptsPath -Force)
    [void](New-Item -ItemType Directory -Path $examplesPath -Force)

    @'
## Source/Version

| field | value |
|---|---|
| name | Demo |
'@ | Set-Content -LiteralPath (Join-Path $kbRoot 'kb-source-metadata.md') -Encoding utf8NoBOM

    @'
#requires -Version 7.4
Write-Output "metadata"
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Get-KbMetadata.example.ps1') -Encoding utf8NoBOM

    @'
#requires -version 5.1
Write-Output "metadata"
'@ | Set-Content -LiteralPath (Join-Path $scriptsPath 'Get-DemoKbMetadata.ps1') -Encoding utf8NoBOM

    @'
Write-Output "runtime"
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbPowerShellRuntime.example.ps1') -Encoding utf8NoBOM

    @'
Write-Output "runtime"
'@ | Set-Content -LiteralPath (Join-Path $scriptsPath 'Test-DemoKbPowerShellRuntime.ps1') -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern '\bINVENTORY_CUSTOMIZED\b' -Message 'requires divergente deve classificar CUSTOMIZADO'
    Assert-Contains -Text $output -Pattern 'Get-DemoKbMetadata\.ps1\(reason=requires_version_mismatch: local=5\.1 canonical=7\.4\)' -Message 'diagnostico deve identificar wrapper e versoes'
    Assert-NotContains -Text $output -Pattern '\bINVENTORY_OK\b' -Message 'inventario com CUSTOMIZADO nao pode retornar OK'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbPowerShellRuntime\.ps1\(reason=requires_version_mismatch' -Message 'wrapper de runtime e excecao intencional'

    foreach ($optionalExample in @('New-KbFront', 'Get-KbLastUpdate', 'New-KbImportPackage', 'Resolve-KbIdentity', 'Resolve-KbGeneratedCsPath')) {
        @'
#requires -Version 7.4
Write-Output "optional"
'@ | Set-Content -LiteralPath (Join-Path $examplesPath "$optionalExample.example.ps1") -Encoding utf8NoBOM
    }

    $frontPath = Join-Path $kbRoot 'ObjetosGeradosParaImportacaoNaKbNoGenexus\MinhaFrente_11111111-1111-1111-1111-111111111111_20260524'
    $packagesPath = Join-Path $kbRoot 'PacotesGeradosParaImportacaoNaKbNoGenexus'
    [void](New-Item -ItemType Directory -Path $frontPath -Force)
    [void](New-Item -ItemType Directory -Path $packagesPath -Force)
    '<Object lastUpdate="2026-05-24T00:00:00.0000000Z" />' |
        Set-Content -LiteralPath (Join-Path $frontPath 'Objeto.xml') -Encoding utf8NoBOM
    '<ExportFile />' |
        Set-Content -LiteralPath (Join-Path $packagesPath 'MinhaFrente_11111111-1111-1111-1111-111111111111_20260524_01.import_file.xml') -Encoding utf8NoBOM
    '| kb (GUID) | 11111111-1111-1111-1111-111111111111 |' |
        Add-Content -LiteralPath (Join-Path $kbRoot 'kb-source-metadata.md') -Encoding utf8NoBOM

    foreach ($scriptName in @(
        'Test-DemoKbFullSnapshot.ps1',
        'Test-DemoFullSnapshot.ps1',
        'Update-DemoKbFromXpz.ps1',
        'Update-DemoFromXpz.ps1',
        'Test-DemoKbIndexGate.ps1',
        'Test-DemoKbGate.ps1'
    )) {
        '#requires -Version 7.4' |
            Set-Content -LiteralPath (Join-Path $scriptsPath $scriptName) -Encoding utf8NoBOM
    }

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern '\bINVENTORY_LEGACY_ORPHANS\b' -Message 'scripts legados lado a lado devem ser reportados'
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(legacy=Test-DemoKbGate\.ps1\)' -Message 'gate legado deve apontar para canonico atual'
    Assert-Contains -Text $output -Pattern '\bINVENTORY_RECOMMENDED_MISSING\b' -Message 'wrappers recomendados ausentes devem ser reportados'
    Assert-Contains -Text $output -Pattern 'New-DemoKbFront\.ps1' -Message 'historico de frente deve recomendar wrapper de abertura'
    Assert-Contains -Text $output -Pattern 'Get-DemoKbLastUpdate\.ps1' -Message 'lastUpdate em XML gerado deve recomendar wrapper de timestamp'
    Assert-Contains -Text $output -Pattern 'New-DemoKbImportPackage\.ps1' -Message 'pacote import_file deve recomendar wrapper de pacote'
    Assert-Contains -Text $output -Pattern 'Resolve-DemoKbIdentity\.ps1' -Message 'metadata de identidade deve recomendar wrapper de identidade'

    @'
#requires -Version 7.4
param(
    [Parameter(Mandatory = $true)][string[]]$KbEnvironmentNames,
    [Parameter(Mandatory = $true)][string[]]$KbEnvironmentOutputDirs,
    [string]$KbNativePath,
    [string]$InventoryWorkingDirectory
)
Write-Output "deployment"
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Set-KbSourceMetadataDeployment.example.ps1') -Encoding utf8NoBOM

    $deploymentStandardPath = Join-Path $scriptsPath 'Set-DemoKbSourceMetadataDeployment.ps1'

    @'
#requires -Version 7.4
param(
    [switch]$InventoryFromKbNativePath,
    [string[]]$KbEnvironmentNames,
    [string[]]$KbEnvironmentOutputDirs,
    [string]$KbNativePath,
    [string]$InventoryWorkingDirectory
)
'@ | Set-Content -LiteralPath $deploymentStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Set-DemoKbSourceMetadataDeployment\.ps1\(reason=uses_removed_inventory_discovery\)' -Message 'wrapper com InventoryFromKbNativePath deve ser sinalizado como descoberta automatica removida'

    @'
#requires -Version 7.4
param(
    [string]$KbNativePath,
    [string]$InventoryWorkingDirectory
)
'@ | Set-Content -LiteralPath $deploymentStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Set-DemoKbSourceMetadataDeployment\.ps1\(reason=missing_KbEnvironmentNames\)' -Message 'wrapper sem KbEnvironmentNames deve ser sinalizado'

    @'
#requires -Version 7.4
param(
    [string[]]$KbEnvironmentNames,
    [string]$KbNativePath,
    [string]$InventoryWorkingDirectory
)
'@ | Set-Content -LiteralPath $deploymentStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Set-DemoKbSourceMetadataDeployment\.ps1\(reason=missing_KbEnvironmentOutputDirs\)' -Message 'wrapper sem KbEnvironmentOutputDirs deve ser sinalizado'

    @'
#requires -Version 7.4
param(
    [string[]]$KbEnvironmentNames,
    [string[]]$KbEnvironmentOutputDirs,
    [string]$InventoryWorkingDirectory
)
'@ | Set-Content -LiteralPath $deploymentStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Set-DemoKbSourceMetadataDeployment\.ps1\(reason=missing_KbNativePath_for_msbuild_validation\)' -Message 'wrapper sem KbNativePath deve ser sinalizado'

    @'
#requires -Version 7.4
param(
    [string[]]$KbEnvironmentNames,
    [string[]]$KbEnvironmentOutputDirs,
    [string]$KbNativePath
)
'@ | Set-Content -LiteralPath $deploymentStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Set-DemoKbSourceMetadataDeployment\.ps1\(reason=missing_InventoryWorkingDirectory_for_msbuild_validation\)' -Message 'wrapper sem InventoryWorkingDirectory deve ser sinalizado'

    # K8/K9: molde repassa -AsJson; wrapper local sem -AsJson deve virar CUSTOMIZADO
    @'
#requires -Version 7.4
param([switch]$AsJson)
& $enginePath -AsJson:$AsJson
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbSetupAudit.example.ps1') -Encoding utf8NoBOM
    @'
#requires -Version 7.4
param([switch]$AsJson)
$forward = @{}
if ($AsJson) { $forward['AsJson'] = $true }
& $engine @forward
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbIndexGate.example.ps1') -Encoding utf8NoBOM

    $setupAuditStandardPath = Join-Path $scriptsPath 'Test-DemoKbSetupAudit.ps1'
    $indexGateStandardPath = Join-Path $scriptsPath 'Test-DemoKbIndexGate.ps1'

    @'
#requires -Version 7.4
param()
& $enginePath
'@ | Set-Content -LiteralPath $setupAuditStandardPath -Encoding utf8NoBOM

    @'
#requires -Version 7.4
param()
& $engine
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=missing_AsJson_passthrough\)' -Message 'wrapper K8 sem repasse de -AsJson deve ser sinalizado'
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=missing_AsJson_passthrough\)' -Message 'wrapper K9 sem repasse de -AsJson deve ser sinalizado'

    # Mesmos wrappers, agora repassando -AsJson, nao podem ser sinalizados por esse motivo
    @'
#requires -Version 7.4
param([switch]$AsJson)
& $enginePath -AsJson:$AsJson
'@ | Set-Content -LiteralPath $setupAuditStandardPath -Encoding utf8NoBOM

    @'
#requires -Version 7.4
param([switch]$AsJson)
$forward = @{}
if ($AsJson) { $forward['AsJson'] = $true }
& $engine @forward
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=missing_AsJson_passthrough\)' -Message 'wrapper K8 com repasse de -AsJson nao pode ser sinalizado por esse motivo'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=missing_AsJson_passthrough\)' -Message 'wrapper K9 com repasse de -AsJson nao pode ser sinalizado por esse motivo'

    # Wrapper K9 com implementacao local precisa expor source_mask_degraded;
    # delegador fino ao motor compartilhado nao entra nessa checagem.
    @'
#requires -Version 7.4
param([switch]$AsJson)
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'gate local sem source_mask_degraded deve ser sinalizado'

    # Mencao textual nao basta: variavel morta e comentario continuam sem emitir.
    @'
#requires -Version 7.4
param([switch]$AsJson)
$payload = @{ status = 'OK'; sourceMaskDegraded = $false }
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'variavel nao emitida nao pode satisfazer o contrato'

    @'
#requires -Version 7.4
param([switch]$AsJson)
# sourceMaskDegraded apenas em comentario
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'comentario nao pode satisfazer o contrato'

    @'
#requires -Version 7.4
param([switch]$AsJson)
Write-Output 'GATE_OK'
Write-Output ('source_mask_degraded: {0}' -f $false)
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'Write-Output com o campo deve satisfazer o contrato'

    @'
#requires -Version 7.4
param([switch]$AsJson)
$out = [ordered]@{ status = 'OK' }
$out['sourceMaskDegraded'] = $false
[pscustomobject]$out | ConvertTo-Json
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'objeto serializado com o campo deve satisfazer o contrato'

    foreach ($streamCommand in @('Write-Host', 'Write-Verbose', 'Write-Information')) {
        $streamFixture = @"
#requires -Version 7.4
param([switch]`$AsJson)
$streamCommand 'source_mask_degraded: false'
Write-Output 'GATE_OK'
"@
        Set-Content -LiteralPath $indexGateStandardPath -Value $streamFixture -Encoding utf8NoBOM
        $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
            ForEach-Object { $_.ToString() }) -join ' '
        Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message "$streamCommand nao pode satisfazer o contrato"
    }

    @'
#requires -Version 7.4
param([switch]$AsJson)
Write-Output 'source_mask_degraded: false' | Out-Host
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'Out-Host nao pode satisfazer o contrato'

    foreach ($redirection in @('> $null', "> 'mask-probe.txt'")) {
        $redirectFixture = @"
#requires -Version 7.4
param([switch]`$AsJson)
Write-Output 'source_mask_degraded: false' $redirection
Write-Output 'GATE_OK'
"@
        Set-Content -LiteralPath $indexGateStandardPath -Value $redirectFixture -Encoding utf8NoBOM
        $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
            ForEach-Object { $_.ToString() }) -join ' '
        Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message "redirecionamento '$redirection' nao pode satisfazer o contrato"
    }

    @'
#requires -Version 7.4
param([switch]$AsJson)
Write-Output 'source_mask_degraded: false' 2> $null
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'redirecionamento apenas de erro nao pode invalidar a saida de sucesso'

    @'
#requires -Version 7.4
param([switch]$AsJson)
$payload = @{ status = 'OK'; sourceMaskDegraded = $false }
Write-Host $payload.status
Write-Output 'GATE_OK'
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=source_mask_contract_missing\)' -Message 'acesso a outra propriedade nao pode satisfazer o contrato'

    @'
#requires -Version 7.4
param([switch]$AsJson)
$forward = @{}
if ($AsJson) { $forward['AsJson'] = $true }
& $engine @forward
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    # Contrato de consumo da cobertura: wrapper antigo que reduz o gate a GATE_OK
    # falha mesmo com a superficie/parametros corretos; o marcador + leitura da cobertura passa.
    @'
#requires -Version 7.4
param([switch]$AsJson)
& $enginePath -AsJson:$AsJson
$gateRaw = 'GATE_OK'
$gateStatus = if ($gateRaw -match '\bGATE_OK\b') { 'OK' } else { 'PENDENTE' }
'@ | Set-Content -LiteralPath $setupAuditStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=WRITABILITY_CONSUMER_CONTRACT_STALE\)' -Message 'consumidor antigo GATE_OK sem cobertura deve ser detectado'

    @'
#requires -Version 7.4
param([switch]$AsJson)
# WRITABILITY_COVERAGE_CONTRACT_V1
& $enginePath -AsJson:$AsJson
$gateRaw = 'writability_coverage: partial GATE_OK'
$coverageMatch = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
$writabilityCoverage = 'unknown'
$gateStatus = if ($gateRaw -match '\bGATE_OK\b') { 'OK' } else { 'PENDENTE' }
if ($coverageMatch.Success -and $coverageMatch.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) {
    $writabilityCoverage = $coverageMatch.Groups['value'].Value
} else {
    $gateStatus = 'PENDENTE'
}
$maskMatch = [regex]::Match($gateRaw, 'source_mask_degraded\s*[:=]\s*(?<value>true|false)')
$sourceMaskDegraded = if ($maskMatch.Success) { $maskMatch.Groups['value'].Value } else { 'unknown' }
if ($sourceMaskDegraded -eq 'unknown') { $gateStatus = 'PENDENTE' }
'@ | Set-Content -LiteralPath $setupAuditStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'WRITABILITY_CONSUMER_CONTRACT_STALE' -Message 'consumidor com marcador e cobertura nao pode ser stale'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'consumidor direto com prova AST nao pode ser unclassified'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=' -Message 'consumidor direto com prova AST nao pode receber finding do setup'

    # Consumidor direto que le so a cobertura e ignora a mascara.
    @'
#requires -Version 7.4
param([switch]$AsJson)
# WRITABILITY_COVERAGE_CONTRACT_V1
& $enginePath -AsJson:$AsJson
$gateRaw = 'writability_coverage: partial GATE_OK'
$coverageMatch = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
$writabilityCoverage = 'unknown'
$gateStatus = if ($gateRaw -match '\bGATE_OK\b') { 'OK' } else { 'PENDENTE' }
if ($coverageMatch.Success -and $coverageMatch.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) {
    $writabilityCoverage = $coverageMatch.Groups['value'].Value
} else {
    $gateStatus = 'PENDENTE'
}
'@ | Set-Content -LiteralPath $setupAuditStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=source_mask_consumer_contract_missing\)' -Message 'consumidor direto sem mascara deve ser sinalizado'

    # Migracao parcial: declara [switch]$AsJson mas NAO repassa ao motor -> deve ser
    # sinalizado (a checagem detecta o repasse, nao a mera mencao do termo).
    @'
#requires -Version 7.4
param([switch]$AsJson)
& $enginePath
'@ | Set-Content -LiteralPath $setupAuditStandardPath -Encoding utf8NoBOM

    @'
#requires -Version 7.4
param([switch]$AsJson)
$forward = @{}
& $engine @forward
'@ | Set-Content -LiteralPath $indexGateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=missing_AsJson_passthrough\)' -Message 'wrapper K8 que declara AsJson mas nao repassa deve ser sinalizado'
    Assert-Contains -Text $output -Pattern 'Test-DemoKbIndexGate\.ps1\(reason=missing_AsJson_passthrough\)' -Message 'wrapper K9 que declara AsJson mas nao repassa deve ser sinalizado'

    # Update-KbFromXpz x Sync-GeneXusXpzToXml: drift de contrato de CONSUMO. O molde consome o
    # stdout do motor como JSON v1 (ConvertFrom-Json); wrapper local que ainda trata como TEXTO
    # (sem ConvertFrom-Json) deve ser sinalizado consumes_legacy_text_stdout.
    @'
#requires -Version 7.4
param([string]$InputPath)
$raw = & $enginePath -InputPath $InputPath
$result = $raw | ConvertFrom-Json
[Console]::Error.WriteLine("Created: $($result.Created)")
$raw
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Update-KbFromXpz.example.ps1') -Encoding utf8NoBOM

    $updateStandardPath = Join-Path $scriptsPath 'Update-DemoKbFromXpz.ps1'

    # FALHA: wrapper textual antigo (Format-List, sem ConvertFrom-Json)
    @'
#requires -Version 7.4
param([string]$InputPath)
$result = & $enginePath -InputPath $InputPath
$result | Format-List
'@ | Set-Content -LiteralPath $updateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Update-DemoKbFromXpz\.ps1\(reason=consumes_legacy_text_stdout\)' -Message 'wrapper Update-*KbFromXpz textual (sem ConvertFrom-Json) deve ser sinalizado'

    # PASSA: wrapper migrado para o contrato JSON v1 (consome ConvertFrom-Json) nao pode ser
    # sinalizado por esse motivo
    @'
#requires -Version 7.4
param([string]$InputPath)
$raw = & $enginePath -InputPath $InputPath
$result = $raw | ConvertFrom-Json
[Console]::Error.WriteLine("Created: $($result.Created)")
$raw
'@ | Set-Content -LiteralPath $updateStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-NotContains -Text $output -Pattern 'Update-DemoKbFromXpz\.ps1\(reason=consumes_legacy_text_stdout\)' -Message 'wrapper Update-*KbFromXpz migrado para JSON v1 nao pode ser sinalizado por esse motivo'

    # Molde com sessao de sync: copia local anterior a ela e copia antiga da estrutura sao drift.
    $updateMoldPath = Join-Path $examplesPath 'Update-KbFromXpz.example.ps1'
    $structureMoldPath = Join-Path $examplesPath 'Test-KbStructure.example.ps1'
    $structureLocalPath = Join-Path $scriptsPath 'Test-DemoKbStructure.ps1'
    $updateMoldBefore = [System.IO.File]::ReadAllText($updateMoldPath)
    Assert-NotContains -Text $output -Pattern 'managed_sync_contract_missing' -Message 'molde sem sessao de sync nao pode exigi-la'
    Set-Content -LiteralPath $updateMoldPath -Value ($updateMoldBefore + "`n`$s = Open-XpzSyncSession`n") -Encoding utf8NoBOM
    Set-Content -LiteralPath $structureMoldPath -Value "'XpzExportadosParaSincronizacao', 'XpzJaSincronizados'" -Encoding utf8NoBOM
    Set-Content -LiteralPath $structureLocalPath -Value "'XpzExportadosPelaIDE'" -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Update-DemoKbFromXpz\.ps1\(reason=managed_sync_contract_missing\)' -Message 'wrapper de sync sem a sessao deve ser sinalizado'
    Assert-Contains -Text $output -Pattern 'Test-DemoKbStructure\.ps1\(reason=legacy_xpz_transfer_areas\)' -Message 'teste de estrutura antigo deve ser sinalizado'
    Set-Content -LiteralPath $updateMoldPath -Value $updateMoldBefore -Encoding utf8NoBOM
    Remove-Item -LiteralPath $structureMoldPath, $structureLocalPath -Force

    # Copia local que termina na chamada engole o bloqueio do script chamado; molde integro nao e sinalizado.
    foreach ($exitCase in @(
        @{ Base = 'Test-KbFullSnapshot'; Local = 'Test-DemoKbFullSnapshot'; Call = '& $wrapperPath @params' },
        @{ Base = 'Test-KbPackageCollision'; Local = 'Test-DemoKbPackageCollision'; Call = '& $enginePath -FrontPrefix' },
        @{ Base = 'New-KbImportPackage'; Local = 'New-DemoKbImportPackage'; Call = '& $enginePath @argsForEngine' },
        @{ Base = 'New-KbFront'; Local = 'New-DemoKbFront'; Call = '& $enginePath @argsForEngine' }
    )) {
        $exitMoldPath = Join-Path $examplesPath "$($exitCase.Base).example.ps1"
        $exitLocalPath = Join-Path $scriptsPath "$($exitCase.Local).ps1"
        $exitMoldText = [System.IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) "xpz-kb-parallel-setup\examples\$($exitCase.Base).example.ps1"))
        $callIndex = $exitMoldText.IndexOf($exitCase.Call)
        if ($callIndex -lt 0) { throw "ASSERT_FAILED: chamada nao encontrada no molde $($exitCase.Base)" }
        $before = @{}
        foreach ($path in @($exitMoldPath, $exitLocalPath)) {
            $before[$path] = if (Test-Path -LiteralPath $path) { [System.IO.File]::ReadAllText($path) } else { $null }
        }
        Set-Content -LiteralPath $exitMoldPath -Value $exitMoldText -Encoding utf8NoBOM
        $exitPattern = [regex]::Escape("$($exitCase.Local).ps1(reason=exit_code_not_propagated)")
        foreach ($flagged in @($true, $false)) {
            $localText = if ($flagged) { $exitMoldText.Substring(0, $callIndex) + $exitCase.Call + "`n# exit `$codigo" } else { $exitMoldText }
            Set-Content -LiteralPath $exitLocalPath -Value $localText -Encoding utf8NoBOM
            $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
                ForEach-Object { $_.ToString() }) -join ' '
            if ($flagged) {
                Assert-Contains -Text $output -Pattern $exitPattern -Message "$($exitCase.Base) sem repasse do codigo de saida deve ser sinalizado"
            } else {
                Assert-NotContains -Text $output -Pattern $exitPattern -Message "$($exitCase.Base) igual ao molde nao pode ser sinalizado"
            }
        }
        foreach ($path in @($exitMoldPath, $exitLocalPath)) {
            if ($null -ne $before[$path]) { [System.IO.File]::WriteAllText($path, $before[$path]) } else { Remove-Item -LiteralPath $path -Force }
        }
    }

    # Motor compartilhado .ps1 bem-sucedido nao define necessariamente $LASTEXITCODE.
    # O padrao legado `exit $LASTEXITCODE` quebra sob StrictMode ou reaproveita valor
    # antigo. A regra e generica para wrappers que chamam motores PowerShell.
    @'
#requires -Version 7.4
param([string]$BuildResultJsonPath)
$global:LASTEXITCODE = $null
& $engineScript -BuildResultJsonPath $BuildResultJsonPath
$lastCommandSucceeded = $?
$lastExitCodeVariable = Get-Variable -Name LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
if ($null -ne $lastExitCodeVariable -and $lastExitCodeVariable.Value -is [int]) {
    exit $lastExitCodeVariable.Value
}
if (-not $lastCommandSucceeded) {
    exit 1
}
exit 0
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Register-KbPostBuildEvents.example.ps1') -Encoding utf8NoBOM

    $registerStandardPath = Join-Path $scriptsPath 'Register-DemoKbPostBuildEvents.ps1'
    @'
#requires -Version 7.4
param([string]$BuildResultJsonPath)
& $engineScript -BuildResultJsonPath $BuildResultJsonPath
exit $LASTEXITCODE
'@ | Set-Content -LiteralPath $registerStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Register-DemoKbPostBuildEvents\.ps1\(reason=unsafe_last_exitcode_after_ps1_engine\)' -Message 'wrapper que chama motor PowerShell com exit LASTEXITCODE deve ser sinalizado'

    @'
#requires -Version 7.4
param([string]$BuildResultJsonPath)
& $ScriptPath -BuildResultJsonPath $BuildResultJsonPath
exit $LASTEXITCODE
'@ | Set-Content -LiteralPath $registerStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Register-DemoKbPostBuildEvents\.ps1\(reason=unsafe_last_exitcode_after_ps1_engine\)' -Message 'wrapper que chama motor PowerShell por variavel generica com exit LASTEXITCODE deve ser sinalizado'

    @'
#requires -Version 7.4
param([string]$BuildResultJsonPath)
$global:LASTEXITCODE = $null
& $engineScript -BuildResultJsonPath $BuildResultJsonPath
$lastCommandSucceeded = $?
$lastExitCodeVariable = Get-Variable -Name LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
if ($null -ne $lastExitCodeVariable -and $lastExitCodeVariable.Value -is [int]) {
    exit $lastExitCodeVariable.Value
}
if (-not $lastCommandSucceeded) {
    exit 1
}
exit 0
'@ | Set-Content -LiteralPath $registerStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-NotContains -Text $output -Pattern 'Register-DemoKbPostBuildEvents\.ps1\(reason=unsafe_last_exitcode_after_ps1_engine\)' -Message 'wrapper que chama motor PowerShell com saida segura nao pode ser sinalizado por esse motivo'

    # forwards_unknown_engine_param end-to-end: wrapper local que repassa parametro inexistente
    # a motor compartilhado advanced REAL (Test-GeneXusSourceSanity.ps1) deve sair dentro da
    # linha INVENTORY_CUSTOMIZED (capturada pelo agregador).
    @'
#requires -Version 7.4
Write-Output "sanity"
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbSourceSanity.example.ps1') -Encoding utf8NoBOM

    @'
#requires -Version 7.4
param([string]$InputPath)
$enginePath = Join-Path $SharedSkillsRoot 'scripts\Test-GeneXusSourceSanity.ps1'
& $enginePath -InputPath $InputPath -BogusXyz $z
'@ | Set-Content -LiteralPath (Join-Path $scriptsPath 'Test-DemoKbSourceSanity.ps1') -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Test-DemoKbSourceSanity\.ps1\(reason=forwards_unknown_engine_param: -BogusXyz -> Test-GeneXusSourceSanity\.ps1\)' -Message 'parametro inexistente repassado a motor advanced deve ser sinalizado pelo inventario dentro de INVENTORY_CUSTOMIZED'

    # ============================================================================
    # Diff de superficie de wrapper (surface_mismatch / INVENTORY_SURFACE_ADVISORY)
    # UNIDADE: Get-XpzWrapperSurfaceFinding com fixtures surface-fieis (so a superficie importa).
    # ============================================================================
    $surfaceDir = Join-Path $tempRoot 'surface'
    [void](New-Item -ItemType Directory -Path $surfaceDir -Force)
    $D = $surfaceDir

    # BLOQUEIA: perda de contrato obrigatorio
    Assert-Surface -Dir $D -Molde 'param([Parameter(Mandatory)][string]$Query, [string]$Opt)' -Local 'param([string]$Opt)' -Block @('mandatory_param_missing') -Message 'U01 obrigatorio ausente -> surface_mismatch'
    Assert-Surface -Dir $D -Molde 'param([Parameter(Mandatory)][string]$Q)' -Local 'param([string]$Q)' -Block @('mandatory_downgraded') -Message 'U10 obrigatorio rebaixado -> surface_mismatch'
    Assert-Surface -Dir $D -Molde 'param([Parameter(Mandatory)][string]$Q)' -Local 'param([string]$Other)' -Block @('mandatory_param_missing') -Message 'U14 [Parameter(Mandatory)] sem =$true e obrigatorio'
    Assert-Surface -Dir $D -Molde 'param([System.Management.Automation.ParameterAttribute(Mandatory=$true)][string]$Q)' -Local 'param([string]$Other)' -Block @('mandatory_param_missing') -Message 'U16 [Parameter] por FQN e lido'
    Assert-Surface -Dir $D -Molde 'param([Parameter(ParameterSetName="A")][Parameter(ParameterSetName="B",Mandatory=$true)][string]$Q)' -Local 'param([string]$Q)' -Block @('mandatory_downgraded') -Message 'U12 multiplos [Parameter] com Mandatory num set -> obrigatorio'

    # BLOQUEIA / AVISA / QUIETO conforme a superficie do MOLDE quando o LOCAL nao tem param() de topo (v14)
    $localFn = "function Foo { param([Parameter(Mandatory)][string]`$X) }`nWrite-Output 'x'"
    Assert-Surface -Dir $D -Molde 'param([Parameter(Mandatory)][string]$Q)' -Local $localFn -Block @('no_param_block') -Message 'U13a sem param() topo + molde obrigatorio -> surface_mismatch no_param_block (nao herda da funcao interna)'
    Assert-Surface -Dir $D -Molde 'param([string]$Q)' -Local $localFn -Adv @('no_param_block') -Message 'U13b sem param() topo + molde so-opcional -> advisory no_param_block'
    Assert-Surface -Dir $D -Molde "[CmdletBinding()]`nparam()" -Local $localFn -Message 'U13c sem param() topo + molde zero-superficie -> quieto'

    # AVISA: reducao opcional / ValidateSet / promocao / extra obrigatorio
    Assert-Surface -Dir $D -Molde 'param([string]$A, [string]$B)' -Local 'param([string]$A)' -Adv @('optional_param_missing') -Message 'U03 opcional ausente -> advisory'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b','c')][string]`$Q)" -Local "param([ValidateSet('a','b')][string]`$Q)" -Adv @('validateset_reduced') -Message 'U04a ValidateSet reduzido (subconjunto) -> advisory'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b')][string]`$Q)" -Local "param([ValidateSet('a','c')][string]`$Q)" -Adv @('validateset_reduced') -Message 'U04b ValidateSet valor trocado (diferenca de conjunto) -> advisory'
    Assert-Surface -Dir $D -Molde "param([System.Management.Automation.ValidateSetAttribute('a','b')][string]`$Q)" -Local "param([ValidateSet('a')][string]`$Q)" -Adv @('validateset_reduced') -Message 'U15 ValidateSet por FQN e lido'
    Assert-Surface -Dir $D -Molde 'param([string]$Q)' -Local 'param([Parameter(Mandatory)][string]$Q)' -Adv @('optional_promoted_to_mandatory') -Message 'U11 opcional -> obrigatorio -> advisory'
    Assert-Surface -Dir $D -Molde 'param([string]$A)' -Local 'param([string]$A, [Parameter(Mandatory)][string]$Extra)' -Adv @('extra_mandatory_added') -Message 'U08 param extra obrigatorio -> advisory'
    Assert-Surface -Dir $D -Molde "[CmdletBinding()]`nparam()" -Local 'param([Parameter(Mandatory)][string]$Z)' -Adv @('extra_mandatory_added') -Message 'U09 molde zero-superficie + local obrigatorio -> advisory extra_mandatory_added'

    # QUIETO: excedente / a frente / delegacao legitima / nao-comparavel
    Assert-Surface -Dir $D -Molde 'param([string]$Root = "X")' -Local 'param([string]$Root = "Y")' -Message 'U02 fiel (so default diferente) -> quieto'
    Assert-Surface -Dir $D -Molde 'param([string]$A)' -Local 'param([string]$A, [string]$Extra)' -Message 'U07 param extra opcional -> quieto'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b')][string]`$Q)" -Local 'param([string]$Q)' -Message 'U05a ValidateSet removido no local -> quieto (delegacao)'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b')][string]`$Q)" -Local "param([ValidateSet('a','b','c')][string]`$Q)" -Message 'U05b ValidateSet local superset -> quieto'
    Assert-Surface -Dir $D -Molde "param([ValidateSet()][string]`$Q)" -Local "param([ValidateSet('a')][string]`$Q)" -Message 'U05c ValidateSet vazio no molde -> nao-comparavel -> quieto'
    Assert-Surface -Dir $D -Molde 'param([ValidateSet(1,2,3)][int]$Q)' -Local 'param([ValidateSet(1,2)][int]$Q)' -Message 'U05d ValidateSet non-string -> nao-comparavel -> quieto'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a',`$z)][string]`$Q)" -Local "param([ValidateSet('a')][string]`$Q)" -Message 'U05e ValidateSet misto (literal+var) -> nao-comparavel -> quieto'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b')][ValidateSet('b','c')][string]`$Q)" -Local "param([ValidateSet('a')][string]`$Q)" -Message 'U06 param com 2 [ValidateSet] (AND/intersecao) -> nao-comparavel -> quieto'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b',IgnoreCase=`$true)][string]`$Q)" -Local "param([ValidateSet('a','b')][string]`$Q)" -Message 'U17 ValidateSet arg nomeado ignorado -> compara so posicionais -> quieto'

    # Coexistencia: BLOQUEIO + AVISO no mesmo wrapper (achado por-wrapper, nao global)
    Assert-Surface -Dir $D -Molde "param([Parameter(Mandatory)][string]`$Query, [string]`$Opt, [ValidateSet('a','b','c')][string]`$Kind)" -Local "param([ValidateSet('a')][string]`$Kind)" -Block @('mandatory_param_missing') -Adv @('optional_param_missing', 'validateset_reduced') -Message 'U18 coexistencia bloqueio + avisos no mesmo wrapper'

    # Cantos OUT-OF-SCOPE (kimi): travar o comportamento CONHECIDO para pegar regressao
    Assert-Surface -Dir $D -Molde "param([Parameter(Mandatory)][string]`$Path)" -Local "param([Parameter(Mandatory)][Alias('Path')][string]`$Local)" -Block @('mandatory_param_missing') -Adv @('extra_mandatory_added') -Message 'OOS-a [Alias] renomeado -> bloqueio+aviso espurios (limitacao conhecida, sem suporte a alias)'
    Assert-Surface -Dir $D -Molde "param([ValidateSet('a','b')][string]`$Q)" -Local "param([ValidateSet('A','B',IgnoreCase=`$false)][string]`$Q)" -Message 'OOS-b IgnoreCase=$false divergente comparado como OrdinalIgnoreCase (limitacao conhecida) -> quieto'
    Assert-Surface -Dir $D -Molde 'param([string]$Q)' -Local "filter Bar { `$_ }" -Adv @('no_param_block') -Message 'OOS-c wrapper em forma de filter -> no_param_block (advisory por molde so-opcional)'

    # ============================================================================
    # END-TO-END pelo inventario: rotulos emitidos, coexistencia e advisory-so nao vira INVENTORY_OK
    # ============================================================================
    # E2E-1: bloqueio (rebaixado) + advisory (opcional ausente) no mesmo wrapper Query
    @'
#requires -Version 7.4
param(
    [Parameter(Mandatory = $true)]
    [string]$Query,
    [string]$Opt
)
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Query-KbIntelligence.example.ps1') -Encoding utf8NoBOM
    $queryStandardPath = Join-Path $scriptsPath 'Query-DemoKbIntelligence.ps1'
    @'
#requires -Version 7.4
param(
    [string]$Query
)
'@ | Set-Content -LiteralPath $queryStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'INVENTORY_CUSTOMIZED\b' -Message 'E2E-1 perda de obrigatorio deve entrar em INVENTORY_CUSTOMIZED'
    Assert-Contains -Text $output -Pattern 'Query-DemoKbIntelligence\.ps1\(reason=surface_mismatch: mandatory_downgraded -Query\)' -Message 'E2E-1 mandatory rebaixado emitido como surface_mismatch'
    Assert-Contains -Text $output -Pattern 'INVENTORY_SURFACE_ADVISORY:.*Query-DemoKbIntelligence\.ps1\(reason=optional_param_missing: -Opt\)' -Message 'E2E-1 opcional ausente emitido como INVENTORY_SURFACE_ADVISORY'
    Assert-NotContains -Text $output -Pattern '\bINVENTORY_OK\b' -Message 'E2E-1 wrapper com surface_mismatch nao pode retornar OK'

    # E2E-1b: molde REAL do sync. Wrapper local anterior ao -ApprovedSdtItemGuidChurnPath nao consegue
    # autorizar troca de GUID de item de SDT; deve sair como advisory, e o molde deve repassar o parametro.
    $realUpdateMold = [System.IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'xpz-kb-parallel-setup\examples\Update-KbFromXpz.example.ps1'))
    Assert-Contains -Text $realUpdateMold -Pattern '\$params\.ApprovedSdtItemGuidChurnPath\s*=' -Message 'E2E-1b molde do sync deve repassar ApprovedSdtItemGuidChurnPath ao motor'
    $realFullMold = [System.IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'xpz-kb-parallel-setup\examples\Test-KbFullSnapshot.example.ps1'))
    Assert-Contains -Text $realFullMold -Pattern '\[string\]\$ApprovedSdtItemGuidChurnPath' -Message 'E2E-1b molde da conferencia full deve expor ApprovedSdtItemGuidChurnPath'
    Assert-Contains -Text $realFullMold -Pattern '\$params\.ApprovedSdtItemGuidChurnPath\s*=' -Message 'E2E-1b molde da conferencia full deve repassar ApprovedSdtItemGuidChurnPath ao wrapper diario'
    $staleUpdate = $realUpdateMold.Replace('    [string]$ApprovedSdtItemGuidChurnPath', '').Replace("[switch]`$NoGitSummary,", "[switch]`$NoGitSummary")
    Set-Content -LiteralPath (Join-Path $examplesPath 'Update-KbFromXpz.example.ps1') -Value $realUpdateMold -Encoding utf8NoBOM
    Set-Content -LiteralPath $updateStandardPath -Value $staleUpdate -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Update-DemoKbFromXpz\.ps1\(reason=optional_param_missing: -ApprovedSdtItemGuidChurnPath\)' -Message 'E2E-1b wrapper de sync sem ApprovedSdtItemGuidChurnPath deve sair como advisory'

    # E2E-2: advisory-so (ValidateSet reduzido) -> INVENTORY_SURFACE_ADVISORY sem surface_mismatch, e sem INVENTORY_OK
    @'
#requires -Version 7.4
param(
    [ValidateSet('a', 'b', 'c')]
    [string]$Query
)
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Query-KbIntelligence.example.ps1') -Encoding utf8NoBOM
    @'
#requires -Version 7.4
param(
    [ValidateSet('a')]
    [string]$Query
)
'@ | Set-Content -LiteralPath $queryStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'INVENTORY_SURFACE_ADVISORY:.*Query-DemoKbIntelligence\.ps1\(reason=validateset_reduced: -Query \[b, c\]\)' -Message 'E2E-2 ValidateSet reduzido emitido como advisory com os valores faltantes'
    Assert-NotContains -Text $output -Pattern 'Query-DemoKbIntelligence\.ps1\(reason=surface_mismatch' -Message 'E2E-2 reducao de ValidateSet nao pode bloquear (nao e surface_mismatch)'
    Assert-NotContains -Text $output -Pattern '\bINVENTORY_OK\b' -Message 'E2E-2 advisory-so ainda nao e INVENTORY_OK (emite status part)'

    # E2E-3: overlap de check por-token (requires_version_mismatch) + surface_mismatch no mesmo wrapper
    @'
#requires -Version 7.4
param(
    [Parameter(Mandatory = $true)]
    [string]$Query
)
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Query-KbIntelligence.example.ps1') -Encoding utf8NoBOM
    @'
#requires -version 5.1
param(
    [string]$Other
)
'@ | Set-Content -LiteralPath $queryStandardPath -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'Query-DemoKbIntelligence\.ps1\(reason=requires_version_mismatch' -Message 'E2E-3 check por-token (requires) segue reportado'
    Assert-Contains -Text $output -Pattern 'Query-DemoKbIntelligence\.ps1\(reason=surface_mismatch: mandatory_param_missing -Query\)' -Message 'E2E-3 surface_mismatch coexiste com o check por-token (redundancia aceita)'

    # ============================================================================
    # Comment-based help: flag orfa no .EXAMPLE (bloqueio) e ajuda invisivel (advisory)
    # ============================================================================
    # E2E-4: .EXAMPLE invoca o nome generico do molde (-AlternateSelfLeaf) com flag inexistente -> CUSTOMIZED
    @'
#requires -Version 7.4
param(
    [string]$KbRoot
)
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Rebuild-KbIntelligenceIndex.example.ps1') -Encoding utf8NoBOM
    @'
#requires -Version 7.4

<#
.SYNOPSIS
Rebuild consultivo.
.DESCRIPTION
d.
.EXAMPLE
.\Rebuild-KbIntelligenceIndex.ps1 -BogusHelpFlag
#>
[CmdletBinding()]
param(
    [string]$KbRoot
)
'@ | Set-Content -LiteralPath (Join-Path $scriptsPath 'Rebuild-DemoKbIntelligenceIndex.ps1') -Encoding utf8NoBOM

    # E2E-5: #requires colado ao <# -> ajuda invisivel -> apenas INVENTORY_HELP_ADVISORY
    @'
#requires -Version 7.4
param(
    [string]$KbRoot
)
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbStructure.example.ps1') -Encoding utf8NoBOM
    @'
#requires -Version 7.4
<#
.SYNOPSIS
Test structure consultivo.
.DESCRIPTION
d.
#>
[CmdletBinding()]
param(
    [string]$KbRoot
)
'@ | Set-Content -LiteralPath (Join-Path $scriptsPath 'Test-DemoKbStructure.ps1') -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '

    Assert-Contains -Text $output -Pattern 'INVENTORY_CUSTOMIZED:.*Rebuild-DemoKbIntelligenceIndex\.ps1\(reason=help_example_undeclared_param:-BogusHelpFlag\)' -Message 'E2E-4 flag orfa no .EXAMPLE deve bloquear via INVENTORY_CUSTOMIZED'
    Assert-Contains -Text $output -Pattern 'INVENTORY_HELP_ADVISORY:.*Test-DemoKbStructure\.ps1\(reason=help_invisible\)' -Message 'E2E-5 ajuda invisivel deve sair como INVENTORY_HELP_ADVISORY'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbStructure\.ps1\(reason=(?!help_invisible)' -Message 'E2E-5 wrapper so com ajuda invisivel nao pode ter outro motivo'

    # ============================================================================
    # GUARDA anti-regressao: o regex de pendencia do agregador (Test-XpzSetupAudit.ps1) casa
    # INVENTORY_CUSTOMIZED mas NAO os rotulos de aviso/diagnostico. Localizado POR CONTEUDO
    # (nao por numero de linha) para sobreviver a drift.
    # ============================================================================
    $auditPath = Join-Path $scriptDir 'Test-XpzSetupAudit.ps1'
    $auditLines = [System.IO.File]::ReadAllLines($auditPath)
    $regexLine = @($auditLines | Where-Object { $_ -match 'hasInventoryMethodologyPendencies\s*=' }) | Select-Object -First 1
    if (-not $regexLine) { throw 'ASSERT_FAILED: nao encontrei a linha de $hasInventoryMethodologyPendencies em Test-XpzSetupAudit.ps1' }
    $regexMatch = [regex]::Match($regexLine, "-match\s+'(?<pat>[^']*)'")
    if (-not $regexMatch.Success) { throw "ASSERT_FAILED: nao consegui extrair o regex literal da linha de pendencia | linha=$regexLine" }
    $blockRegex = $regexMatch.Groups['pat'].Value

    Assert-Contains -Text 'INVENTORY_CUSTOMIZED: X(reason=surface_mismatch: mandatory_param_missing -Query)' -Pattern $blockRegex -Message 'regex de pendencia DEVE casar INVENTORY_CUSTOMIZED (surface_mismatch bloqueia via CUSTOMIZED)'
    Assert-NotContains -Text 'INVENTORY_SURFACE_ADVISORY: X(reason=validateset_reduced: -Query [a, b])' -Pattern $blockRegex -Message 'REGRESSAO: regex de pendencia NAO pode casar INVENTORY_SURFACE_ADVISORY'
    Assert-NotContains -Text 'INVENTORY_ENGINE_DIAGNOSTIC: X(reason=engine_unresolved_or_unparseable: Y)' -Pattern $blockRegex -Message 'REGRESSAO: regex de pendencia NAO pode casar INVENTORY_ENGINE_DIAGNOSTIC'
    Assert-NotContains -Text 'INVENTORY_ENGINE_DIAGNOSTIC: X(reason=writability_consumer_contract_engine_without_contract: Y)' -Pattern $blockRegex -Message 'REGRESSAO: regex de pendencia NAO pode casar engine_without_contract'
    Assert-NotContains -Text 'INVENTORY_ENGINE_DIAGNOSTIC: X(reason=writability_consumer_contract_engine_unavailable: Y)' -Pattern $blockRegex -Message 'REGRESSAO: regex de pendencia NAO pode casar engine_unavailable'
    Assert-NotContains -Text 'INVENTORY_HELP_ADVISORY: X(reason=help_invisible)' -Pattern $blockRegex -Message 'REGRESSAO: regex de pendencia NAO pode casar INVENTORY_HELP_ADVISORY'
    Assert-Contains -Text 'INVENTORY_CUSTOMIZED: X(reason=help_example_undeclared_param:-AsJson)' -Pattern $blockRegex -Message 'regex de pendencia DEVE casar help_example_undeclared_param (bloqueia via CUSTOMIZED)'
    Assert-Contains -Text 'INVENTORY_UNKNOWN: nao foi possivel inferir o prefixo KB' -Pattern $blockRegex -Message 'regex de pendencia DEVE casar INVENTORY_UNKNOWN (inventario inconclusivo bloqueia)'

    # Cobertura da tabela de classificacao: toda categoria emitida pelo inventario tem
    # uma linha em SKILL.md. A checagem e por categoria, nao por motivo (L1.2 do plano).
    $skillsRootForTable = Split-Path -Parent $scriptDir
    $skillPath = Join-Path $skillsRootForTable 'xpz-kb-parallel-setup\SKILL.md'
    $inventorySource = [System.IO.File]::ReadAllText($inventoryScriptPath)
    $emittedCategories = @([regex]::Matches($inventorySource, '\bINVENTORY_[A-Z_]+\b') | ForEach-Object { $_.Value } | Sort-Object -Unique)
    $skillTableLines = @([System.IO.File]::ReadAllLines($skillPath) | Where-Object { $_ -match '^\s*\|' })
    foreach ($category in $emittedCategories) {
        $categoryPattern = '(?<![A-Za-z0-9_])' + [regex]::Escape($category) + '(?![A-Za-z0-9_])'
        $categoryRows = @($skillTableLines | Where-Object { $_ -match $categoryPattern })
        if ($categoryRows.Count -eq 0) {
            throw "ASSERT_FAILED: categoria $category emitida pelo inventario sem linha na tabela de classificacao de SKILL.md"
        }
    }

    # Detector Copy dirigido: molde legado, splat renomeado e negativos reais.
    $legacyCopy = @'
#requires -Version 7.4
param([string]$FrontName,[string[]]$ObjectList)
$engine = Join-Path $SharedSkillsRoot 'scripts/Copy-GeneXusAcervoToFront.ps1'
$trimmed = @($ObjectList | ForEach-Object {
    $item = [string]$_
    if ($item -match '^[^:]+:(?<name>.+)$') { $Matches['name'] } else { $item }
})
$forward = @{}
$forward.ObjectNames = @($forward.ObjectNames) + $trimmed
& $engine @forward
'@
    $copyMoldePath = Join-Path $scriptDir '../xpz-kb-parallel-setup/examples/Copy-KbAcervoToFront.example.ps1'
    Assert-NotContains -Text ([string](Test-XpzCopyObjectListTypeLoss $copyMoldePath)) -Pattern 'True' -Message 'molde corrigido não perde tipo'
    $legacyPath = New-SurfaceFixture $tempRoot $legacyCopy
    if (-not (Test-XpzCopyObjectListTypeLoss $legacyPath)) { throw 'ASSERT_FAILED: legado Copy não reconhecido' }
    $renamed = $legacyCopy.Replace('$forward', '$renamedSplat').Replace('@forward', '@renamedSplat').Replace('$trimmed', '$renamedNames').Replace('.ObjectNames =', "['ObjectNames'] =")
    $renamedPath = New-SurfaceFixture $tempRoot $renamed
    if (-not (Test-XpzCopyObjectListTypeLoss $renamedPath)) { throw 'ASSERT_FAILED: splat/variáveis renomeadas não reconhecidos' }
    # Forma real do molde legado (anterior a fa1aa1cb): repassa -ObjectNames literal e depois
    # acrescenta os nomes extraídos de -ObjectList na mesma chave. Caso de campo que escapava.
    $legacyMoldeCopy = @'
#requires -Version 7.4
param([string]$FrontName,[string[]]$ObjectNames,[string[]]$ObjectList)
$engine = Join-Path $SharedSkillsRoot 'scripts/Copy-GeneXusAcervoToFront.ps1'
$argsForScript = @{ FrontName = $FrontName }
if ($null -ne $ObjectNames -and $ObjectNames.Count -gt 0) {
    $argsForScript.ObjectNames = $ObjectNames
}
if ($null -ne $ObjectList -and $ObjectList.Count -gt 0) {
    $objectListNames = @($ObjectList | ForEach-Object {
        $item = [string]$_
        if ($item -match '^[^:]+:(?<name>.+)$') { $Matches['name'] } else { $item }
    })
    $argsForScript.ObjectNames = @($argsForScript.ObjectNames) + $objectListNames
}
& $engine @argsForScript
'@
    $legacyMoldePath = New-SurfaceFixture $tempRoot $legacyMoldeCopy
    if (-not (Test-XpzCopyObjectListTypeLoss $legacyMoldePath)) { throw 'ASSERT_FAILED: forma real do molde legado Copy não reconhecida' }
    # Repasse literal DEPOIS da escrita com nomes extraídos pode limpar o valor: não prova perda.
    $legacyMoldeCleanedAfter = $legacyMoldeCopy.Replace('& $engine @argsForScript', '$argsForScript.ObjectNames = $ObjectNames' + "`n" + '& $engine @argsForScript')
    $legacyMoldeCleanedAfterPath = New-SurfaceFixture $tempRoot $legacyMoldeCleanedAfter
    if (Test-XpzCopyObjectListTypeLoss $legacyMoldeCleanedAfterPath) { throw 'ASSERT_FAILED: falso positivo Copy com repasse literal posterior' }
    foreach ($negative in @(
        $legacyCopy.Replace('& $engine @forward', '& $engine -ObjectList $ObjectList'),
        $legacyCopy.Replace('Copy-GeneXusAcervoToFront.ps1', 'Invoke-GeneXusXpzExport.ps1'),
        $legacyCopy.Replace('^[^:]+:(?<name>.+)$', '^(?=.+:)(?<name>.+)$'),
        $legacyCopy.Replace("$" + "Matches['name']", "$" + "Matches['0']"),
        $legacyCopy.Replace('& $engine @forward', '$forward.ObjectNames = $ObjectList' + "`n" + '& $engine @forward'),
        $legacyCopy.Replace("$" + "Matches['name']", '"$($Matches[''type'']):$($Matches[''name''])"'),
        ("# comentário: " + $legacyCopy.Replace("`n", "`n# ")),
        $legacyCopy.Replace('$forward.ObjectNames = @($forward.ObjectNames) + $trimmed', '$forward.ObjectList = $ObjectList')
    )) {
        $negativePath = New-SurfaceFixture $tempRoot $negative
        if (Test-XpzCopyObjectListTypeLoss $negativePath) { throw "ASSERT_FAILED: falso positivo Copy: $negative" }
    }
    # Inventário end-to-end usa o reason e dispensa mudança no agregador.
    Copy-Item $copyMoldePath (Join-Path $examplesPath 'Copy-KbAcervoToFront.example.ps1') -Force
    [IO.File]::WriteAllText((Join-Path $scriptsPath 'Copy-DemoKbAcervoToFront.ps1'), $legacyCopy, (Get-Utf8NoBomEncoding))
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath) -join ' '
    Assert-Contains $output 'INVENTORY_CUSTOMIZED:.*copy_objectlist_type_loss' 'inventário legado Copy'
    Copy-Item $copyMoldePath (Join-Path $scriptsPath 'Copy-DemoKbAcervoToFront.ps1') -Force
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath) -join ' '
    Assert-NotContains $output 'copy_objectlist_type_loss' 'inventário Copy corrigido'
    Assert-Contains 'INVENTORY_CUSTOMIZED: Copy(reason=copy_objectlist_type_loss)' $blockRegex 'agregador reconhece Copy'

    # D14: wrapper que chama ImportThenBuild sem ler roundtripStatus.
    @'
#requires -Version 7.4
param([string]$InputPath)
& (Join-Path $SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImportThenBuild.ps1') -InputPath $InputPath
if ($LASTEXITCODE -eq 0) { Write-Output 'ok' }
'@ | Set-Content -LiteralPath (Join-Path $examplesPath 'Update-KbFromXpz.example.ps1') -Encoding utf8NoBOM
    $updateRoundtripPath = Join-Path $scriptsPath 'Update-DemoKbFromXpz.ps1'
    @'
#requires -Version 7.4
param([string]$InputPath)
& (Join-Path $SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImportThenBuild.ps1') -InputPath $InputPath
if ($LASTEXITCODE -eq 0) { Write-Output 'ok' }
'@ | Set-Content -LiteralPath $updateRoundtripPath -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Update-DemoKbFromXpz\.ps1\(reason=roundtrip_exit_only_without_status\)' -Message 'wrapper ImportThenBuild sem roundtripStatus deve ser sinalizado'

    # Lockstep import-real-sem-watcher: wrapper local chamando Invoke-GeneXusXpzImport.ps1 sem StartWatcher nem AllowWithoutWatcher.
    $importLocalPath = Join-Path $scriptsPath 'Invoke-DemoKbXpzImport.ps1'
    @'
#requires -Version 7.4
param([string]$InputPath)
& (Join-Path $SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImport.ps1') -InputPath $InputPath
'@ | Set-Content -LiteralPath $importLocalPath -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Invoke-DemoKbXpzImport\.ps1\(reason=import_real_without_watcher\)' -Message 'wrapper local Import sem StartWatcher/AllowWithoutWatcher deve ser sinalizado'

    @'
#requires -Version 7.4
param([string]$InputPath)
& (Join-Path $SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImport.ps1') -InputPath $InputPath -StartWatcher -MonitorLogPath 'C:\Temp\w.log'
'@ | Set-Content -LiteralPath $importLocalPath -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'import_real_without_watcher' -Message 'wrapper local Import com StartWatcher nao deve ser sinalizado'

    # Matriz por AST: par incompleto, mencao fora da chamada, splat rastreavel e nao rastreavel.
    $importTarget = "(Join-Path `$SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImport.ps1')"
    $importCases = @(
        @{ Label = 'so StartWatcher'; Flag = $true; Body = "& $importTarget -StartWatcher" },
        @{ Label = 'so AllowWithoutWatcher'; Flag = $true; Body = "& $importTarget -AllowWithoutWatcher" },
        @{ Label = 'motivo vazio'; Flag = $true; Body = "& $importTarget -AllowWithoutWatcher -WithoutWatcherReason ''" },
        @{ Label = 'StartWatcher:$false'; Flag = $true; Body = "& $importTarget -StartWatcher:`$false -MonitorLogPath 'm.log'" },
        @{ Label = 'mencao em comentario'; Flag = $true; Body = "# StartWatcher MonitorLogPath`n& $importTarget" },
        @{ Label = 'motor por variavel'; Flag = $true; Body = "`$engine = Join-Path `$SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImport.ps1'`n& `$engine -InputPath `$InputPath" },
        @{ Label = 'pwsh -File'; Flag = $true; Body = "& pwsh -NoProfile -File $importTarget -InputPath `$InputPath" },
        @{ Label = 'splat sem watcher'; Flag = $true; Body = "`$p = @{ InputPath = `$InputPath }`n& $importTarget @p" },
        @{ Label = 'segunda chamada incompleta'; Flag = $true; Body = "& $importTarget -StartWatcher -MonitorLogPath 'm.log'`n& $importTarget" },
        @{ Label = 'ao lado do integrador'; Flag = $true; Body = "& $importTarget`n`$j = & (Join-Path `$SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImportThenBuild.ps1') | ConvertFrom-Json`n`$j.roundtripStatus" },
        @{ Label = 'chave atribuida apos a chamada'; Flag = $true; Body = "`$p = @{ StartWatcher = `$true }`n& $importTarget @p`n`$p.MonitorLogPath = 'm.log'" },
        @{ Label = 'chave sobrescrita por nulo'; Flag = $true; Body = "`$p = @{ StartWatcher = `$true; MonitorLogPath = 'm.log' }`n`$p.MonitorLogPath = `$null`n& $importTarget @p" },
        @{ Label = 'hashtable reatribuida'; Flag = $true; Body = "`$p = @{ StartWatcher = `$true; MonitorLogPath = 'm.log' }`n`$p = @{ InputPath = 'x' }`n& $importTarget @p" },
        @{ Label = 'log sem valor'; Flag = $true; Body = "& $importTarget -MonitorLogPath -StartWatcher" },
        @{ Label = 'motivo sem valor no fim'; Flag = $true; Body = "& $importTarget -AllowWithoutWatcher -WithoutWatcherReason" },
        @{ Label = 'log por parametro'; Flag = $false; Body = "& $importTarget -StartWatcher -MonitorLogPath `$InputPath" },
        @{ Label = 'nulo substituido por valor'; Flag = $false; Body = "`$p = [ordered]@{ StartWatcher = `$true; MonitorLogPath = `$null }`n`$p.MonitorLogPath = 'm.log'`n& $importTarget @p" },
        @{ Label = 'chaves em if'; Flag = $false; Body = "`$p = @{ InputPath = 'x' }`nif (`$InputPath) { `$p.StartWatcher = `$true; `$p.MonitorLogPath = 'm.log' }`n& $importTarget @p" },
        @{ Label = 'soma de hashtable'; Flag = $false; Body = "`$p = @{ InputPath = 'x' }`n`$p += @{ StartWatcher = `$true; MonitorLogPath = 'm.log' }`n& $importTarget @p" },
        @{ Label = 'splat repassado a comando'; Flag = $false; Body = "`$p = @{ InputPath = 'x' }`nAdd-Watcher `$p`n& $importTarget @p" },
        @{ Label = 'splat dentro de funcao'; Flag = $true; Body = "function Start-Import { `$p = @{ InputPath = 'x' }; & $importTarget @p }`nStart-Import" },
        @{ Label = 'escape completo'; Flag = $false; Body = "& $importTarget -AllowWithoutWatcher -WithoutWatcherReason 'autorizado'" },
        @{ Label = 'splat completo'; Flag = $false; Body = "`$p = @{ InputPath = `$InputPath }`n`$p.StartWatcher = `$true`n`$p['MonitorLogPath'] = 'm.log'`n& $importTarget @p" },
        @{ Label = 'splat nao rastreavel'; Flag = $false; Body = "& $importTarget @PSBoundParameters" },
        @{ Label = 'so mencao em texto'; Flag = $false; Body = "Write-Output 'Invoke-GeneXusXpzImport.ps1'" }
    )
    foreach ($importCase in $importCases) {
        "#requires -Version 7.4`nparam([string]`$InputPath)`n$($importCase.Body)" | Set-Content -LiteralPath $importLocalPath -Encoding utf8NoBOM
        $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
            ForEach-Object { $_.ToString() }) -join ' '
        $importPattern = 'Invoke-DemoKbXpzImport\.ps1\(reason=import_real_without_watcher\)'
        if ($importCase.Flag) {
            Assert-Contains -Text $output -Pattern $importPattern -Message "import sem watcher ($($importCase.Label)) deve ser sinalizado"
        } else {
            Assert-NotContains -Text $output -Pattern $importPattern -Message "import ($($importCase.Label)) nao deve ser sinalizado"
        }
    }
    Remove-Item -LiteralPath $importLocalPath -Force -ErrorAction SilentlyContinue

    @'
#requires -Version 7.4
param([string]$InputPath)
$raw = & (Join-Path $SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImportThenBuild.ps1') -InputPath $InputPath
$json = $raw | ConvertFrom-Json
if ($json.roundtripStatus -eq 'roundtrip-ok') { Write-Output 'ok' }
'@ | Set-Content -LiteralPath $updateRoundtripPath -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Update-DemoKbFromXpz\.ps1\(reason=roundtrip_exit_only_without_status\)' -Message 'wrapper que le roundtripStatus nao pode ser sinalizado por esse motivo'

    # ============================================================================
    # Consumidor do contrato de cobertura de gravabilidade: ancora no molde real,
    # delegador puro, raiz diferente, redirecionamento de stdout, copia local,
    # hibrido e ajuda/comentario.
    # ============================================================================
    $realSetupMold = Join-Path $scriptDir '../xpz-kb-parallel-setup/examples/Test-KbSetupAudit.example.ps1'
    $moldText = [System.IO.File]::ReadAllText($realSetupMold)
    Copy-Item -LiteralPath $realSetupMold -Destination (Join-Path $examplesPath 'Test-KbSetupAudit.example.ps1') -Force
    Copy-Item -LiteralPath $realSetupMold -Destination $setupAuditStandardPath -Force

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'molde real nao pode ser unclassified'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=WRITABILITY_CONSUMER_CONTRACT_STALE\)' -Message 'molde real nao pode ser stale'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_engine_without_contract' -Message 'molde real nao pode acusar motor sem contrato'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_engine_unavailable' -Message 'molde real nao pode acusar motor indisponivel'

    $canonicalSetupAudit = @'
#requires -Version 7.4
param(
    [string]$KbRoot,
    [string]$GateWrapperPath,
    [string]$MetadataWrapperTestPath,
    [string]$SharedSkillsRoot = 'C:\Skills',
    [switch]$AsJson
)
$enginePath = Join-Path $SharedSkillsRoot 'scripts\Test-XpzSetupAudit.ps1'
& $enginePath -KbRoot $KbRoot -GateWrapperPath $GateWrapperPath -MetadataWrapperTestPath $MetadataWrapperTestPath -AsJson:$AsJson
'@

    Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbSetupAudit.example.ps1') -Value $canonicalSetupAudit -Encoding utf8NoBOM
    Set-Content -LiteralPath $setupAuditStandardPath -Value $canonicalSetupAudit -Encoding utf8NoBOM

    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'delegador canonico nao pode ser unclassified'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=WRITABILITY_CONSUMER_CONTRACT_STALE\)' -Message 'delegador canonico nao pode ser stale'

    # Raiz diferente de $SharedSkillsRoot -> unclassified.
    $rootVariant = $canonicalSetupAudit.Replace('$enginePath = Join-Path $SharedSkillsRoot', '$enginePath = Join-Path $outraRaiz')
    Set-Content -LiteralPath $setupAuditStandardPath -Value $rootVariant -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'raiz diferente deve ser unclassified'

    # Redirecionamento de stdout: > e *> descartam; 2>&1 e permitido.
    $callLine = '& $enginePath -KbRoot $KbRoot -GateWrapperPath $GateWrapperPath -MetadataWrapperTestPath $MetadataWrapperTestPath -AsJson:$AsJson'
    foreach ($redirection in @(' > $null', ' *> $null', ' 1>&2')) {
        $variant = $canonicalSetupAudit.Replace($callLine, $callLine + $redirection)
        Set-Content -LiteralPath $setupAuditStandardPath -Value $variant -Encoding utf8NoBOM
        $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
            ForEach-Object { $_.ToString() }) -join ' '
        Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message "redirecionamento $redirection deve ser unclassified"
    }

    $variant = $canonicalSetupAudit.Replace($callLine, $callLine + ' 2>&1')
    Set-Content -LiteralPath $setupAuditStandardPath -Value $variant -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message '2>&1 nao pode ser unclassified'

    # Copia local do motor na pasta scripts do wrapper -> unclassified.
    Set-Content -LiteralPath $setupAuditStandardPath -Value $canonicalSetupAudit -Encoding utf8NoBOM
    $localEngine = Join-Path $scriptsPath 'Test-XpzSetupAudit.ps1'
    Set-Content -LiteralPath $localEngine -Value '# fixture local' -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'copia local do motor deve ser unclassified'
    Remove-Item -LiteralPath $localEngine -Force

    # Hibrido com delegacao valida continua direto (stale sem contrato).
    Set-Content -LiteralPath $setupAuditStandardPath -Value ($canonicalSetupAudit + "`n`$gateRaw = 'GATE_OK'`n") -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-Contains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=WRITABILITY_CONSUMER_CONTRACT_STALE\)' -Message 'hibrido com delegacao deve continuar stale'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'hibrido nao pode virar unclassified'

    # $gateRaw em comentario + GATE_OK na ajuda nao e consumo direto.
    $commentVariant = $moldText.Replace(
        '$enginePath = Join-Path $SharedSkillsRoot',
        "# `$gateRaw aparece apenas em comentario.`n`$enginePath = Join-Path `$SharedSkillsRoot")
    Set-Content -LiteralPath (Join-Path $examplesPath 'Test-KbSetupAudit.example.ps1') -Value $commentVariant -Encoding utf8NoBOM
    Set-Content -LiteralPath $setupAuditStandardPath -Value $commentVariant -Encoding utf8NoBOM
    $output = (& $inventoryScriptPath -KbParallelRoot $kbRoot -SkillsExamplesPath $examplesPath 2>&1 |
        ForEach-Object { $_.ToString() }) -join ' '
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=WRITABILITY_CONSUMER_CONTRACT_STALE\)' -Message 'gateRaw em comentario nao pode ser stale'
    Assert-NotContains -Text $output -Pattern 'Test-DemoKbSetupAudit\.ps1\(reason=writability_consumer_contract_unclassified' -Message 'gateRaw em comentario nao pode ser unclassified'

    Write-Output 'WRAPPER_INVENTORY_SELFTEST_OK'
} finally {
    if ($tempRoot.StartsWith([System.IO.Path]::GetTempPath(), [System.StringComparison]::OrdinalIgnoreCase) -and
        (Test-Path -LiteralPath $tempRoot -PathType Container)) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
