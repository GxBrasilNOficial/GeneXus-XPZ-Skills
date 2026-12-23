#requires -Version 7.4

<#
.SYNOPSIS
  Self-test do helper XpzWrapperEngineParamSupport.ps1 — check forwards_unknown_engine_param +
  comment-based help (Get-XpzHelpSurfaceFinding). (O check de diff de superficie wrapper->molde
  `surface_mismatch`/`INVENTORY_SURFACE_ADVISORY` e coberto por Test-XpzWrapperInventorySelfTest.ps1.)

.DESCRIPTION
  Cria wrappers de fixture (apenas PARSEADOS, nunca executados) e os confronta com:
    - motores REAIS do repo (Sync-GeneXusXpzToXml.ps1) via EnginesRoot = scripts/ do auditor;
    - motores SINTETICOS (simple/advanced/parse-broken/adversarial) numa pasta temp.
  Inclui casos de UNIDADE do comment-based help (H1..H18): flag orfa em advanced, alias, prefixo
  ambiguo/nao-ambiguo (de nome E de alias), CommonParameters, outro script, simple, sem param()/dynamicparam,
  formas de parse, Join-Path, .PARAMETER orfao, ajuda invisivel, -AlternateSelfLeaf, paridade de molde,
  dedup e secao .EXAMPLE que nao parseia (pulada, sem finding).
  Inclui H19..H52 do consumidor de gravabilidade (Get-XpzWritabilityConsumerFinding): delegador
  com/sem contrato, motor ausente/parse-error, direto stale/compliant, gateRaw/GATE_OK parciais,
  raiz diferente, redirecionamento (>/*>/1>&2/2>&1), atribuicao, pipeline, copia local, wrapper
  parse-error, comentario/ajuda, not-consumer, caminho interpolado sem gate, chamada dinamica
  extra ao mesmo motor, dot-source ao mesmo motor/outro destino (literal e por variavel), escopo
  da deduplicacao de engine-unavailable, molde real, forma parcial de cobertura, variavel de match
  alternativa, variavel divergente no fallback, comentario puro, fallback comentado, extracao do
  aviso e verificacao do contrato no motor real do repositorio.
  Inclui a matriz W* de Test-XpzImportRealWithoutWatcher (import_real_without_watcher): acusa so
  quando nenhum par de watcher/escape e possivel; valor desconhecido nunca acusa. A mesma regra e
  confrontada com o binder real em combinacoes geradas de splat, argumento explicito e escritas.
  Sentinela final: XPZ_WRAPPER_ENGINE_PARAM_SELFTEST_OK.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $PSCommandPath
. (Join-Path $scriptDir 'XpzWrapperEngineParamSupport.ps1')
# Fonte unica de encoding UTF-8 sem BOM (norma de reuso; ver 09-inventario, Utf8NoBomEncodingSupport.ps1).
. (Join-Path $scriptDir 'Utf8NoBomEncodingSupport.ps1')

$utf8 = Get-Utf8NoBomEncoding
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-engineparam-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
$wrapDir = Join-Path $tempRoot 'wrappers'
$synthEngines = Join-Path $tempRoot 'synthscripts'
[void](New-Item -ItemType Directory -Path $wrapDir -Force)
[void](New-Item -ItemType Directory -Path $synthEngines -Force)

function New-Fixture {
    param([string]$Dir, [string]$Name, [string]$Content)
    $p = Join-Path $Dir $Name
    [System.IO.File]::WriteAllText($p, $Content, $utf8)
    return $p
}

function Assert-Signal {
    param([object]$Finding, [string]$Reason, [string]$DetailLike, [string]$Message)
    $hit = @($Finding.Signals | Where-Object { $_.Reason -eq $Reason -and $_.Detail -like $DetailLike })
    if ($hit.Count -eq 0) {
        throw "ASSERT_FAILED: $Message | esperado sinal $Reason '$DetailLike'; obtido=$(($Finding.Signals | ForEach-Object { $_.Reason + ':' + $_.Detail }) -join ', ')"
    }
}

function Assert-NoSignalReason {
    param([object]$Finding, [string]$Reason, [string]$Message)
    $hit = @($Finding.Signals | Where-Object { $_.Reason -eq $Reason })
    if ($hit.Count -gt 0) {
        throw "ASSERT_FAILED: $Message | nao esperava $Reason; obtido=$(($hit | ForEach-Object { $_.Reason + ':' + $_.Detail }) -join ', ')"
    }
}

function Assert-Eq {
    param([object]$Actual, [object]$Expected, [string]$Message)
    if ([string]$Actual -ne [string]$Expected) { throw "ASSERT_FAILED: $Message | esperado=$Expected obtido=$Actual" }
}

function Assert-Consumer {
    param(
        [object]$Finding,
        [string]$Classification,
        [string]$Channel,
        [string]$Reason,
        [bool]$EmitFinding,
        [string]$Message
    )
    if ([string]$Finding.Classification -ne $Classification) {
        throw "ASSERT_FAILED: $Message | Classification esperado=$Classification obtido=$($Finding.Classification)"
    }
    if ([string]$Finding.Channel -ne $Channel) {
        throw "ASSERT_FAILED: $Message | Channel esperado=$Channel obtido=$($Finding.Channel)"
    }
    if ([string]$Finding.Reason -ne $Reason) {
        throw "ASSERT_FAILED: $Message | Reason esperado=$Reason obtido=$($Finding.Reason)"
    }
    if ([bool]$Finding.EmitFinding -ne $EmitFinding) {
        throw "ASSERT_FAILED: $Message | EmitFinding esperado=$EmitFinding obtido=$($Finding.EmitFinding)"
    }
}

try {
    # EnginesRoot real = scripts/ do auditor (onde vivem Sync-GeneXusXpzToXml.ps1 etc.)
    $realEngines = $scriptDir

    # 1. FALHA: repassa parametro inexistente a motor advanced real (Sync).
    $f = New-Fixture $wrapDir 'fail-unknown.ps1' @'
param([string]$InputPath)
$e = Join-Path $SharedSkillsRoot 'scripts\Sync-GeneXusXpzToXml.ps1'
& $e -InputPath $InputPath -BogusParam $x
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-Signal $r 'forwards_unknown_engine_param' '*-BogusParam -> Sync-GeneXusXpzToXml.ps1*' 'parametro inexistente em motor advanced deve sinalizar'
    Assert-Eq $r.AuditedSiteCount 1 'site advanced auditado deve contar 1'

    # 2. PASSA: so parametros declarados.
    $f = New-Fixture $wrapDir 'pass-valid.ps1' @'
param([string]$InputPath)
$e = Join-Path $SharedSkillsRoot 'scripts\Sync-GeneXusXpzToXml.ps1'
& $e -InputPath $InputPath -DestinationRoot $d
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-NoSignalReason $r 'forwards_unknown_engine_param' 'so parametros validos nao pode sinalizar'
    Assert-Eq $r.AuditedSiteCount 1 'site valido ainda conta como auditado'

    # 3. Join-Path aninhado.
    $f = New-Fixture $wrapDir 'nested.ps1' @'
$e = Join-Path $S (Join-Path 'scripts' 'Sync-GeneXusXpzToXml.ps1')
& $e -BogusNested $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-Signal $r 'forwards_unknown_engine_param' '*-BogusNested -> Sync-GeneXusXpzToXml.ps1*' 'forma aninhada deve resolver e sinalizar'

    # 4. Irmao local (sem segmento 'scripts') -> fora de escopo.
    $f = New-Fixture $wrapDir 'local-sibling.ps1' @'
$e = Join-Path $PSScriptRoot 'Rebuild-KbIntelligenceIndex.ps1'
& $e -Anything $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-NoSignalReason $r 'forwards_unknown_engine_param' 'irmao local nao pode sinalizar'
    Assert-Eq $r.AuditedSiteCount 0 'irmao local nao e auditado'

    # 5. Raiz renomeada ($MyBase) com leaf valido -> auditado normalmente (GAP-2 fix).
    $f = New-Fixture $wrapDir 'renamed-root.ps1' @'
$MyBase = 'C:\qualquer\GeneXus-XPZ-Skills'
$e = Join-Path $MyBase 'scripts\Sync-GeneXusXpzToXml.ps1'
& $e -BogusRenamed $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-Signal $r 'forwards_unknown_engine_param' '*-BogusRenamed -> Sync-GeneXusXpzToXml.ps1*' 'raiz renomeada com leaf valido deve ser auditada'

    # 6. shared_engine_unresolved: leaf inexistente sob expressao com 'scripts'.
    $f = New-Fixture $wrapDir 'unresolved.ps1' @'
$e = Join-Path $S 'scripts\NonExistentEngine-xyz.ps1'
& $e -Foo $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-Signal $r 'shared_engine_unresolved' 'NonExistentEngine-xyz.ps1' 'leaf inexistente deve virar shared_engine_unresolved'

    # 7. Splat com chave inexistente.
    $f = New-Fixture $wrapDir 'splat-bad.ps1' @'
$e = Join-Path $S 'scripts\Sync-GeneXusXpzToXml.ps1'
$p = @{ InputPath = $x; BogusKey = $z }
& $e @p
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-Signal $r 'forwards_unknown_engine_param' '*-BogusKey -> Sync-GeneXusXpzToXml.ps1*' 'chave de splat inexistente deve sinalizar'

    # 8. Splat com .Remove -> site pulado (mutacao nao-rastreavel).
    $f = New-Fixture $wrapDir 'splat-remove.ps1' @'
$e = Join-Path $S 'scripts\Sync-GeneXusXpzToXml.ps1'
$p = @{ InputPath = $x; BogusKey = $z }
$p.Remove('BogusKey')
& $e @p
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-NoSignalReason $r 'forwards_unknown_engine_param' 'splat com .Remove deve pular o site'
    Assert-Eq $r.AuditedSiteCount 0 'site com splat mutado nao e auditado'

    # 9. Forma com dois-pontos -Param:$v (nome extraido).
    $f = New-Fixture $wrapDir 'colon.ps1' @'
param([switch]$AsJson)
$e = Join-Path $S 'scripts\Sync-GeneXusXpzToXml.ps1'
& $e -InputPath $x -BogusColon:$AsJson
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $realEngines
    Assert-Signal $r 'forwards_unknown_engine_param' '*-BogusColon -> Sync-GeneXusXpzToXml.ps1*' 'forma -Param:$v deve extrair o nome'

    # --- Motores SINTETICOS (EnginesRoot temp) ---

    [void](New-Fixture $synthEngines 'SimpleEngine.ps1' "param([string]`$X)`n`"ok`"")
    [void](New-Fixture $synthEngines 'AdvancedEngine.ps1' "[CmdletBinding()]`nparam([string]`$X)`n`"ok`"")
    [void](New-Fixture $synthEngines 'AdversarialSimpleEngine.ps1' "param([switch]`$Verbose,[switch]`$Debug,[switch]`$ErrorAction,[switch]`$WarningAction,[switch]`$OutBuffer,[string]`$X)`n`"ok`"")
    [void](New-Fixture $synthEngines 'BrokenEngine.ps1' "[CmdletBinding()]`nparam([string]`$X`n`"oops")

    # 10. Motor SIMPLE -> pulado mesmo repassando -Foo.
    $f = New-Fixture $wrapDir 'use-simple.ps1' @'
$e = Join-Path $S 'scripts\SimpleEngine.ps1'
& $e -Foo $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $synthEngines
    Assert-NoSignalReason $r 'forwards_unknown_engine_param' 'motor SIMPLE e permissivo: nao auditar'
    Assert-Eq $r.AuditedSiteCount 0 'motor SIMPLE nao conta como auditado'

    # 11. Motor SIMPLE adversarial (declara Verbose/Debug/... literais) -> ainda pulado.
    $f = New-Fixture $wrapDir 'use-adversarial.ps1' @'
$e = Join-Path $S 'scripts\AdversarialSimpleEngine.ps1'
& $e -Foo $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $synthEngines
    Assert-NoSignalReason $r 'forwards_unknown_engine_param' 'SIMPLE com nomes CommonParameter literais ainda e SIMPLE'
    Assert-Eq $r.AuditedSiteCount 0 'adversarial SIMPLE nao e auditado'

    # 12. Motor ADVANCED sintetico -> sinaliza -Foo.
    $f = New-Fixture $wrapDir 'use-advanced.ps1' @'
$e = Join-Path $S 'scripts\AdvancedEngine.ps1'
& $e -Foo $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $synthEngines
    Assert-Signal $r 'forwards_unknown_engine_param' '*-Foo -> AdvancedEngine.ps1*' 'motor advanced com -Foo inexistente deve sinalizar'

    # 13. Motor parse-broken -> engine_unresolved_or_unparseable (diagnostico), nao crash.
    $f = New-Fixture $wrapDir 'use-broken.ps1' @'
$e = Join-Path $S 'scripts\BrokenEngine.ps1'
& $e -Foo $y
'@
    $r = Get-XpzWrapperEngineParamFinding -WrapperPath $f -EnginesRoot $synthEngines
    $diag = @($r.EngineDiagnostics | Where-Object { $_.Reason -eq 'engine_unresolved_or_unparseable' -and $_.Detail -eq 'BrokenEngine.ps1' })
    if ($diag.Count -eq 0) { throw "ASSERT_FAILED: motor parse-broken deve gerar engine_unresolved_or_unparseable" }
    Assert-NoSignalReason $r 'forwards_unknown_engine_param' 'motor quebrado nao pode gerar sinal de parametro'

    # --- Comment-based help (Get-XpzHelpSurfaceFinding) ---
    function Get-HelpReasons { param($Items) return ((@($Items | ForEach-Object { [string]$_.Reason }) -join ',')) }
    function Assert-HelpFinding {
        param([object]$Finding, [string]$Block, [string]$Adv, [string]$Message)
        $b = Get-HelpReasons $Finding.Blocking
        $a = Get-HelpReasons $Finding.Advisory
        if ($b -ne $Block) { throw "ASSERT_FAILED: $Message | blocking esperado=[$Block] obtido=[$b]" }
        if ($a -ne $Adv) { throw "ASSERT_FAILED: $Message | advisory esperado=[$Adv] obtido=[$a]" }
    }

    # H1 flag orfa em script advanced -> bloqueio
    $f = New-Fixture $wrapDir 'h1.ps1' @'
#requires -Version 7.4

<#
.SYNOPSIS
H1 unica.
.EXAMPLE
.\h1.ps1 -AsJson
#>
[CmdletBinding()]
param([string]$InputPath)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) 'help_example_undeclared_param:-AsJson' '' 'H1 flag orfa advanced'

    # H2 [Alias] usado no .EXAMPLE -> nao acusa
    $f = New-Fixture $wrapDir 'h2.ps1' @'
<#
.SYNOPSIS
H2 unica.
.EXAMPLE
.\h2.ps1 -Foo value
#>
[CmdletBinding()]
param([Alias('Foo')][string]$Bar)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H2 alias aceito'

    # H3 prefixo nao-ambiguo aceito; prefixo ambiguo acusa
    $f = New-Fixture $wrapDir 'h3.ps1' @'
<#
.SYNOPSIS
H3 unica.
.EXAMPLE
.\h3.ps1 -Alf x
.\h3.ps1 -Al x
#>
[CmdletBinding()]
param([string]$Alfa, [string]$Alto)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) 'help_example_undeclared_param:-Al' '' 'H3 prefixo ambiguo acusa, nao-ambiguo nao'

    # H4 CommonParameters aceitos
    $f = New-Fixture $wrapDir 'h4.ps1' @'
<#
.SYNOPSIS
H4 unica.
.EXAMPLE
.\h4.ps1 -Verbose -ErrorVariable ev
#>
[CmdletBinding()]
param([string]$X)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H4 common params aceitos'

    # H5 invocacao de OUTRO script nao acusa
    $f = New-Fixture $wrapDir 'h5.ps1' @'
<#
.SYNOPSIS
H5 unica.
.EXAMPLE
.\Other-Script.ps1 -AsJson
#>
[CmdletBinding()]
param([string]$X)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H5 outro script ignorado'

    # H6 script simple com flag desconhecida -> advisory, nao bloqueio
    $f = New-Fixture $wrapDir 'h6.ps1' @'
<#
.SYNOPSIS
H6 unica.
.EXAMPLE
.\h6.ps1 -Whatever
#>
param([string]$InputPath)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' 'help_example_unknown_flag_simple_script:-Whatever' 'H6 simple -> advisory'

    # H7 sem param() de topo -> exemplo pulado
    $f = New-Fixture $wrapDir 'h7.ps1' @'
<#
.SYNOPSIS
H7 unica.
.EXAMPLE
.\h7.ps1 -X
#>
Write-Output 'x'
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H7 sem param() de topo pulado'

    # H8 dynamicparam -> exemplo pulado
    $f = New-Fixture $wrapDir 'h8.ps1' @'
<#
.SYNOPSIS
H8 unica.
.EXAMPLE
.\h8.ps1 -X
#>
[CmdletBinding()]
param([string]$Y)
dynamicparam { }
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H8 dynamicparam pulado'

    # H9 formas de parse: ; crase -Param:$v comentario # Tipo:Nome
    $f = New-Fixture $wrapDir 'h9.ps1' @'
<#
.SYNOPSIS
H9 unica.
.EXAMPLE
.\h9.ps1 -Good1:$v
.\h9.ps1 -Good2 a -Good3 b; .\h9.ps1 -Bad1
# comentario aqui
.\h9.ps1 -Good4 'Proc:X'
.\h9.ps1 `
    -Good5 x
.\h9.ps1 -Bad2
#>
[CmdletBinding()]
param([string]$Good1,[string]$Good2,[string]$Good3,[string]$Good4,[string]$Good5)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) 'help_example_undeclared_param:-Bad1,help_example_undeclared_param:-Bad2' '' 'H9 parse de .EXAMPLE'

    # H10 invocacao via & (Join-Path ... '<leaf>.ps1')
    $f = New-Fixture $wrapDir 'h10.ps1' @'
<#
.SYNOPSIS
H10 unica.
.EXAMPLE
& (Join-Path $PSScriptRoot 'h10.ps1') -BogusJoin
#>
[CmdletBinding()]
param([string]$X)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) 'help_example_undeclared_param:-BogusJoin' '' 'H10 Join-Path self'

    # H11 .PARAMETER sem $x -> help_parameter_orphan
    $f = New-Fixture $wrapDir 'h11.ps1' @'
<#
.SYNOPSIS
H11 unica.
.PARAMETER Ghost
Descreve ghost.
.EXAMPLE
.\h11.ps1 -Ok x
#>
[CmdletBinding()]
param([string]$Ok)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' 'help_parameter_orphan:-Ghost' 'H11 param orphan'

    # H12 ajuda invisivel (#requires colado) -> help_invisible
    $f = New-Fixture $wrapDir 'h12.ps1' @'
#requires -Version 7.4
<#
.SYNOPSIS
H12 invisivel unica.
#>
[CmdletBinding()]
param([string]$Ok)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' 'help_invisible' 'H12 ajuda invisivel'

    # H13 -AlternateSelfLeaf reconhece o nome generico do molde; terceiro script continua fora
    $f = New-Fixture $wrapDir 'h13.ps1' @'
<#
.SYNOPSIS
H13 unica.
.EXAMPLE
.\Generic-Molde.ps1 -BogusAlt
.\Third-Party.ps1 -AlsoBogus
#>
[CmdletBinding()]
param([string]$Ok)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f -AlternateSelfLeaf @('Generic-Molde.ps1')) 'help_example_undeclared_param:-BogusAlt' '' 'H13 alternate self leaf'

    # H14 sinopse com crase -> nao falsear invisibilidade (guarda IndexOf vs -like)
    $f = New-Fixture $wrapDir 'h14.ps1' @'
<#
.SYNOPSIS
H14 sinopse com `crase` unica.
.EXAMPLE
.\h14.ps1 -Ok x
#>
[CmdletBinding()]
param([string]$Ok)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H14 crase na sinopse'

    # H15 paridade de molde: suprime bloqueio identico e reporta o defeito do molde como diagnostico
    $molde = New-Fixture $wrapDir 'h15.example.ps1' @'
<#
.SYNOPSIS
H15 molde unica.
.EXAMPLE
.\h15.ps1 -AsJson
#>
[CmdletBinding()]
param([string]$Ok)
'@
    $local = New-Fixture $wrapDir 'h15.ps1' @'
<#
.SYNOPSIS
H15 unica.
.EXAMPLE
.\h15.ps1 -AsJson
#>
[CmdletBinding()]
param([string]$Ok)
'@
    $r = Get-XpzHelpSurfaceFinding -WrapperPath $local -MoldePath $molde -AlternateSelfLeaf @('h15.ps1')
    Assert-HelpFinding $r '' '' 'H15 paridade suprime bloqueio identico'
    $diag = @($r.EngineDiagnostics | Where-Object { $_.Reason -eq 'help_molde_help_example_undeclared_param:-AsJson' })
    if ($diag.Count -eq 0) { throw 'ASSERT_FAILED: H15 defeito do molde deve virar INVENTORY_ENGINE_DIAGNOSTIC help_molde_...' }

    # H16 dedup: a MESMA flag orfa em dois .EXAMPLE nao pode duplicar o achado
    $f = New-Fixture $wrapDir 'h16.ps1' @'
<#
.SYNOPSIS
H16 unica.
.EXAMPLE
.\h16.ps1 -AsJson
.EXAMPLE
.\h16.ps1 -AsJson -Verbose
#>
[CmdletBinding()]
param([string]$Ok)
'@
    $r = Get-XpzHelpSurfaceFinding -WrapperPath $f
    if (@($r.Blocking).Count -ne 1) { throw ("ASSERT_FAILED: H16 dedup esperado 1 blocking; obtido={0} ({1})" -f @($r.Blocking).Count, (Get-HelpReasons $r.Blocking)) }

    # H17 alias por PREFIXO: -Fo para o alias Foo nao pode bloquear (PowerShell liga prefixo de alias)
    $f = New-Fixture $wrapDir 'h17.ps1' @'
<#
.SYNOPSIS
H17 unica.
.EXAMPLE
.\h17.ps1 -Fo value
#>
[CmdletBinding()]
param([Alias('Foo')][string]$Bar)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H17 prefixo de alias aceito'

    # H18 secao .EXAMPLE que NAO parseia -> pulada (sem finding), conforme o plano (conservador)
    $f = New-Fixture $wrapDir 'h18.ps1' @'
<#
.SYNOPSIS
H18 unica.
.EXAMPLE
.\h18.ps1 -Bogus (
#>
[CmdletBinding()]
param([string]$Ok)
'@
    Assert-HelpFinding (Get-XpzHelpSurfaceFinding -WrapperPath $f) '' '' 'H18 secao que nao parseia e pulada'

    # ============================================================================
    # H19..H52 consumidor do contrato de cobertura de gravabilidade
    # ============================================================================
    $consumerCall = '& $enginePath -KbRoot $KbRoot -GateWrapperPath $GateWrapperPath'
    $consumerWrapper = @'
#requires -Version 7.4
param([string]$KbRoot, [string]$GateWrapperPath)
$enginePath = Join-Path $SharedSkillsRoot 'scripts\Test-XpzSetupAudit.ps1'
& $enginePath -KbRoot $KbRoot -GateWrapperPath $GateWrapperPath
'@
    $engineWithContract = @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param()
# writability_coverage
'@
    $engineWithoutContract = @'
param()
'@
    $engineFixture = New-Fixture $synthEngines 'Test-XpzSetupAudit.ps1' $engineWithContract

    $f = New-Fixture $wrapDir 'h19.ps1' $consumerWrapper
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'delegated-compliant' 'none' '' $false 'H19 delegador com contrato'

    $engineFixture = New-Fixture $synthEngines 'Test-XpzSetupAudit.ps1' $engineWithoutContract
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'delegated-engine-without-contract' 'engine-diagnostic' 'writability_consumer_contract_engine_without_contract' $true 'H20 motor sem contrato'

    Remove-Item -LiteralPath $engineFixture -Force
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'engine-unavailable' 'engine-diagnostic' 'writability_consumer_contract_engine_unavailable' $true 'H21 motor ausente'

    $engineFixture = New-Fixture $synthEngines 'Test-XpzSetupAudit.ps1' 'param('
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'engine-unavailable' 'engine-diagnostic' 'writability_consumer_contract_engine_unavailable' $true 'H22 motor com parse-error'

    $engineFixture = New-Fixture $synthEngines 'Test-XpzSetupAudit.ps1' $engineWithContract

    $f = New-Fixture $wrapDir 'h23.ps1' ($consumerWrapper + "`n`$gateRaw = 'GATE_OK'`n")
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'direct-stale' 'customized' 'WRITABILITY_CONSUMER_CONTRACT_STALE' $true 'H23 hibrido com delegacao continua direto'

    $f = New-Fixture $wrapDir 'h24.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param([string]$gateRaw)
$coverageMatch = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
$writabilityCoverage = 'unknown'
$gateStatus = if ($gateRaw -match '\bGATE_OK\b') { 'OK' } else { 'PENDENTE' }
if ($coverageMatch.Success -and $coverageMatch.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) {
    $writabilityCoverage = $coverageMatch.Groups['value'].Value
} else {
    $gateStatus = 'PENDENTE'
}
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'direct-compliant' 'none' '' $false 'H24 consumidor direto com contrato'

    $f = New-Fixture $wrapDir 'h42.ps1' ("# WRITABILITY_COVERAGE_CONTRACT_V1`n# writability_coverage`n" + $consumerWrapper + "`n`$gateRaw = 'GATE_OK'`n")
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H42 marcadores apenas em comentarios nao provam consumo direto'

    $f = New-Fixture $wrapDir 'h25.ps1' ($consumerWrapper + "`n`$gateRaw = 'x'`n")
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H25 gateRaw sozinho'

    $f = New-Fixture $wrapDir 'h26.ps1' ($consumerWrapper + "`n`$gateOk = 'GATE_OK'`n")
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H26 GATE_OK sozinho'

    $f = New-Fixture $wrapDir 'h27.ps1' $consumerWrapper.Replace('$SharedSkillsRoot', '$outraRaiz')
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H27 raiz diferente'

    $f = New-Fixture $wrapDir 'h28.ps1' $consumerWrapper.Replace($consumerCall, $consumerCall + ' > $null')
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H28 stdout > null'

    $f = New-Fixture $wrapDir 'h29.ps1' $consumerWrapper.Replace($consumerCall, $consumerCall + ' *> $null')
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H29 stdout *> null'

    $f = New-Fixture $wrapDir 'h30.ps1' $consumerWrapper.Replace($consumerCall, $consumerCall + ' 2>&1')
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'delegated-compliant' 'none' '' $false 'H30 2>&1 permitido'

    $f = New-Fixture $wrapDir 'h31.ps1' $consumerWrapper.Replace($consumerCall, '$x = ' + $consumerCall)
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H31 atribuicao'

    $f = New-Fixture $wrapDir 'h32.ps1' $consumerWrapper.Replace($consumerCall, $consumerCall + ' | Out-Null')
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H32 pipeline'

    $localCopy = New-Fixture $wrapDir 'Test-XpzSetupAudit.ps1' $engineWithContract
    $f = New-Fixture $wrapDir 'h33.ps1' $consumerWrapper
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H33 copia local'
    Remove-Item -LiteralPath $localCopy -Force

    $f = New-Fixture $wrapDir 'h34.ps1' 'param('
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H34 wrapper parse-error'

    $f = New-Fixture $wrapDir 'h35.ps1' @'
#requires -Version 7.4
<#
.SYNOPSIS
H35 delegador com GATE_OK apenas na ajuda.
.EXAMPLE
.\h35.ps1 -GateWrapperPath x
GATE_OK
#>
param([string]$KbRoot, [string]$GateWrapperPath)
# $gateRaw aparece apenas em comentario.
$enginePath = Join-Path $SharedSkillsRoot 'scripts\Test-XpzSetupAudit.ps1'
& $enginePath -KbRoot $KbRoot -GateWrapperPath $GateWrapperPath
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'delegated-compliant' 'none' '' $false 'H35 ajuda nao e codigo'

    $f = New-Fixture $wrapDir 'h36.ps1' @'
#requires -Version 7.4
param([string]$X)
Write-Output $X
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'not-consumer' 'none' '' $false 'H36 sem sinal'

    # H37 dedup de engine-unavailable: so o sinal do leaf de setup suprime.
    $otherSignal = [pscustomobject]@{
        Signals = @(@{ Reason = 'shared_engine_unresolved'; Detail = 'Other.ps1' })
        EngineDiagnostics = @()
    }
    if (Test-XpzWritabilityEngineSignalForSetup -EngineParamFinding $otherSignal) {
        throw 'ASSERT_FAILED: H37 sinal de outro motor nao pode suprimir engine-unavailable'
    }
    $setupSignal = [pscustomobject]@{
        Signals = @(@{ Reason = 'shared_engine_unresolved'; Detail = 'Test-XpzSetupAudit.ps1' })
        EngineDiagnostics = @()
    }
    if (-not (Test-XpzWritabilityEngineSignalForSetup -EngineParamFinding $setupSignal)) {
        throw 'ASSERT_FAILED: H37 sinal do motor de setup deve permitir a deduplicacao'
    }
    $otherDiag = [pscustomobject]@{
        Signals = @()
        EngineDiagnostics = @(@{ Reason = 'engine_unresolved_or_unparseable'; Detail = 'Other.ps1' })
    }
    if (Test-XpzWritabilityEngineSignalForSetup -EngineParamFinding $otherDiag) {
        throw 'ASSERT_FAILED: H37 diagnostico de outro motor nao pode suprimir engine-unavailable'
    }
    $setupDiag = [pscustomobject]@{
        Signals = @()
        EngineDiagnostics = @(@{ Reason = 'engine_unresolved_or_unparseable'; Detail = 'Test-XpzSetupAudit.ps1' })
    }
    if (-not (Test-XpzWritabilityEngineSignalForSetup -EngineParamFinding $setupDiag)) {
        throw 'ASSERT_FAILED: H37 diagnostico do motor de setup deve permitir a deduplicacao'
    }
    if (Test-XpzWritabilityEngineSignalForSetup -EngineParamFinding $null) {
        throw 'ASSERT_FAILED: H37 ausencia de finding nao pode suprimir engine-unavailable'
    }

    # H38 1>&2 redireciona stdout para stderr -> nao pode ser delegado conforme.
    $f = New-Fixture $wrapDir 'h38.ps1' $consumerWrapper.Replace($consumerCall, $consumerCall + ' 1>&2')
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H38 1>&2 rejeitado'

    # H39 o motor real do repositorio ainda contem o contrato de cobertura.
    $realEnginePath = Join-Path $scriptDir 'Test-XpzSetupAudit.ps1'
    $realEngineText = [System.IO.File]::ReadAllText($realEnginePath)
    if ($realEngineText -notmatch 'WRITABILITY_COVERAGE_CONTRACT_V1' -or
        $realEngineText -notmatch 'writability_coverage') {
        throw 'ASSERT_FAILED: H39 motor real perdeu o contrato de cobertura'
    }

    # H40 chamada ao motor por caminho interpolado, sem gate, nao pode sair limpa.
    $f = New-Fixture $wrapDir 'h40.ps1' @'
#requires -Version 7.4
param([string]$KbRoot)
& "$SharedSkillsRoot\scripts\Test-XpzSetupAudit.ps1" -KbRoot $KbRoot
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H40 caminho interpolado sem gate'

    # H41 chamada valida + chamada interpolada ao mesmo motor com redirecionamento.
    $f = New-Fixture $wrapDir 'h41.ps1' @'
#requires -Version 7.4
param([string]$KbRoot, [string]$GateWrapperPath)
$enginePath = Join-Path $SharedSkillsRoot 'scripts\Test-XpzSetupAudit.ps1'
& $enginePath -KbRoot $KbRoot -GateWrapperPath $GateWrapperPath
& "$SharedSkillsRoot\scripts\Test-XpzSetupAudit.ps1" -KbRoot $KbRoot > $null
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H41 chamada dinamica extra ao mesmo motor'

    # H43 dot-source ao mesmo motor, sem gate, nao pode sair como not-consumer.
    $f = New-Fixture $wrapDir 'h43.ps1' @'
#requires -Version 7.4
param([string]$KbRoot)
. (Join-Path $SharedSkillsRoot 'scripts\Test-XpzSetupAudit.ps1') -KbRoot $KbRoot
'@
    $finding = Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines
    Assert-Consumer $finding 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H43 dot-source ao mesmo motor'
    if ([string]$finding.Detail -ne 'dot-sourced-setup-call') {
        throw "ASSERT_FAILED: H43 dot-source ao mesmo motor | Detail esperado=dot-sourced-setup-call obtido=$($finding.Detail)"
    }

    # H44 dot-source a outro destino nao torna o wrapper consumidor do motor.
    $f = New-Fixture $wrapDir 'h44.ps1' @'
#requires -Version 7.4
. (Join-Path $PSScriptRoot 'Common.ps1')
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'not-consumer' 'none' '' $false 'H44 dot-source a outro destino'

    # H45 dot-source por variavel resolvida por Join-Path: mesma classificacao de H43.
    $f = New-Fixture $wrapDir 'h45.ps1' @'
#requires -Version 7.4
param([string]$KbRoot)
$enginePath = Join-Path $SharedSkillsRoot 'scripts\Test-XpzSetupAudit.ps1'
. $enginePath -KbRoot $KbRoot
'@
    $finding = Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines
    Assert-Consumer $finding 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H45 dot-source por variavel'
    if ([string]$finding.Detail -ne 'dot-sourced-setup-call') {
        throw "ASSERT_FAILED: H45 dot-source por variavel | Detail esperado=dot-sourced-setup-call obtido=$($finding.Detail)"
    }

    # H46 o molde real continua reconhecido como delegador puro.
    $realMoldPath = Join-Path $scriptDir '../xpz-kb-parallel-setup/examples/Test-KbSetupAudit.example.ps1'
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $realMoldPath -EnginesRoot $scriptDir) 'delegated-compliant' 'none' '' $false 'H46 molde real delegador'

    # H47 forma parcial de cobertura (sem validacao dos valores e sem o fallback canonico) nao prova consumo direto.
    $f = New-Fixture $wrapDir 'h47.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param([string]$gateRaw)
$coverage = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)').Groups['value'].Value
$gateStatus = if ($gateRaw -match '\bGATE_OK\b' -and $coverage) { 'OK' } else { 'PENDENTE' }
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H47 forma parcial de cobertura'

    # H48 o nome da variavel do match nao importa: a forma canonica continua valida.
    $f = New-Fixture $wrapDir 'h48.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param([string]$gateRaw)
$writabilityCoverageMatch = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
$writabilityCoverage = 'unknown'
$gateStatus = if ($gateRaw -match '\bGATE_OK\b') { 'OK' } else { 'PENDENTE' }
if ($writabilityCoverageMatch.Success -and $writabilityCoverageMatch.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) {
    $writabilityCoverage = $writabilityCoverageMatch.Groups['value'].Value
} else {
    $gateStatus = 'PENDENTE'
}
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'direct-compliant' 'none' '' $false 'H48 variavel de match alternativa'

    # H49 extracao e fallback com variaveis diferentes nao provam consumo direto.
    $f = New-Fixture $wrapDir 'h49.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param([string]$gateRaw)
$raw = 'GATE_OK'
$m = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
$gateStatus = 'OK'
if ($outro.Success -and $outro.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) { } else { $gateStatus = 'PENDENTE' }
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H49 variavel divergente no fallback'

    # H50 arquivo so com marcadores em comentario nao e consumidor.
    $f = New-Fixture $wrapDir 'h50.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
# writability_coverage
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'not-consumer' 'none' '' $false 'H50 comentario puro nao e consumidor'

    # H51 fallback comentado nao e atribuicao executavel de PENDENTE.
    $f = New-Fixture $wrapDir 'h51.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param([string]$gateRaw)
$raw = 'GATE_OK'
$m = [regex]::Match($gateRaw, 'writability_coverage\s*[:=]\s*(?<value>\S+)')
$gateStatus = 'OK'
if ($m.Success -and $m.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) { } else { # $gateStatus = 'PENDENTE'
}
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H51 fallback comentado'

    # H52 padrao de writability_coverage_warning nao prova extracao da cobertura.
    $f = New-Fixture $wrapDir 'h52.ps1' @'
# WRITABILITY_COVERAGE_CONTRACT_V1
param([string]$gateRaw)
$raw = 'GATE_OK'
$m = [regex]::Match($gateRaw, 'writability_coverage_warning\s*[:=]\s*(?<value>\S+)')
$gateStatus = 'OK'
if ($m.Success -and $m.Groups['value'].Value -in @('complete-in-model', 'partial', 'invalid')) { } else { $gateStatus = 'PENDENTE' }
'@
    Assert-Consumer (Get-XpzWritabilityConsumerFinding -WrapperPath $f -EnginesRoot $synthEngines) 'unclassified' 'engine-diagnostic' 'writability_consumer_contract_unclassified' $true 'H52 extracao do aviso'

    # W1.. matriz de import_real_without_watcher: (acusa, rotulo, corpo). $t = motor de import.
    $importCases = @(
        , @($true, 'sem nenhum par', '& $t -InputPath ''x''')
        , @($true, 'StartWatcher literal com escape e sem log', '& $t -StartWatcher -AllowWithoutWatcher -WithoutWatcherReason ''r''')
        , @($true, 'StartWatcher:$true com escape e sem log', '& $t -StartWatcher:$true -AllowWithoutWatcher -WithoutWatcherReason ''r''')
        , @($true, 'switch dinamico sem log nem escape', '& $t -StartWatcher:$w')
        , @($true, 'chave atribuida apos a chamada', '$p = @{ StartWatcher = $true }; & $t @p; $p.MonitorLogPath = ''m''')
        , @($true, 'chave sobrescrita por nulo', '$p = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; $p.MonitorLogPath = $null; & $t @p')
        , @($true, 'log sem valor', '& $t -MonitorLogPath -StartWatcher')
        , @($true, 'primeira volta do laco', '$p = @{ InputPath = ''x'' }; foreach ($i in 1..2) { & $t @p; $p.StartWatcher = $true; $p.MonitorLogPath = ''m'' }')
        , @($false, '+= null preserva', '$p = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; $p.MonitorLogPath += $null; & $t @p')
        , @($false, '+= vazio por indice preserva', '$p = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; $p[''MonitorLogPath''] += ''''; & $t @p')
        , @($false, '??= null preserva', '$p = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; $p.MonitorLogPath ??= $null; & $t @p')
        , @($true, '+= null sobre ausente continua ausente', '$p = @{ StartWatcher = $true }; $p.MonitorLogPath += $null; & $t @p')
        , @($false, '+= em variavel', '$m = ''m''; $m += $null; & $t -StartWatcher -MonitorLogPath $m')
        , @($false, 'switch por funcao com escape', 'function F { $false }; & $t -StartWatcher:(F) -AllowWithoutWatcher -WithoutWatcherReason ''r''')
        , @($false, 'switch por variavel com escape', '& $t -StartWatcher:$w -AllowWithoutWatcher -WithoutWatcherReason ''r''')
        , @($false, 'switch numerico com escape', '& $t -StartWatcher:0 -AllowWithoutWatcher -WithoutWatcherReason ''r''')
        , @($false, 'switch dinamico em splat com escape', '$p = @{ StartWatcher = (F); AllowWithoutWatcher = $true; WithoutWatcherReason = ''r'' }; & $t @p')
        , @($false, 'StartWatcher condicional com escape', '$p = @{ AllowWithoutWatcher = $true; WithoutWatcherReason = ''r'' }; if ($w) { $p.StartWatcher = $true; $p.MonitorLogPath = ''m'' }; & $t @p')
        , @($false, 'desligamento condicional', '$p = @{ StartWatcher = $true; AllowWithoutWatcher = $true; WithoutWatcherReason = ''r'' }; if ($w) { $p.StartWatcher = $false }; & $t @p')
        , @($false, 'variavel solta nula nao e rastreada', '$m = $null; & $t -StartWatcher -MonitorLogPath $m')
        , @($false, 'Set-Variable', '$m = $null; Set-Variable m ''x''; & $t -StartWatcher -MonitorLogPath $m')
        , @($false, 'OutVariable', '$m = $null; Get-X -OutVariable m; & $t -StartWatcher -MonitorLogPath $m')
        , @($false, 'escrita com escopo em funcao', '$p = @{ InputPath = ''x'' }; function G { $script:p.StartWatcher = $true }; G; & $t @p')
        , @($false, 'splat trocado por Set-Variable', '$p = @{ InputPath = ''x'' }; Set-Variable -Name p -Value $q; & $t @p')
        , @($false, 'splat trocado por dot-source', '$p = @{ InputPath = ''x'' }; . ./cfg.ps1; & $t @p')
        , @($false, 'dois splats', '$p = @{ InputPath = ''x'' }; $q = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; & $t @p @q')
        , @($false, 'splat de lista', '$a = @(''-StartWatcher'', ''-MonitorLogPath'', ''m''); & $t @a')
        , @($false, 'pwsh -File com lista', '$a = @(''-StartWatcher'', ''-MonitorLogPath'', ''m''); pwsh -File $t $a')
        , @($false, 'pwsh -File com texto', 'pwsh -File $t ''-StartWatcher'' ''-MonitorLogPath'' ''m''')
        , @($true, 'pwsh -File sem watcher', 'pwsh -NoProfile -File $t -InputPath ''x''')
        , @($false, 'nomes abreviados', '& $t -StartW -MonitorL ''m''')
        , @($false, 'Remove condicional', '$p = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; if ($w) { $p.Remove(''StartWatcher'') }; & $t @p')
        , @($false, 'ternario', '& $t -StartWatcher -MonitorLogPath ($w ? ''a'' : ''b'')')
        , @($false, 'chaves em try', '$p = @{ InputPath = ''x'' }; try { $p.StartWatcher = $true; $p.MonitorLogPath = ''m'' } catch { }; & $t @p')
        , @($false, 'nulo em expressao condicional', '$p = @{ StartWatcher = $true; MonitorLogPath = ''m'' }; $w && ($p.MonitorLogPath = $null); & $t @p')
    )
    foreach ($importCase in $importCases) {
        $f = New-Fixture $wrapDir 'w-import.ps1' ("`$t = Join-Path `$SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImport.ps1'`n" + $importCase[2])
        $flagged = Test-XpzImportRealWithoutWatcher -WrapperPath $f
        if ($flagged -ne $importCase[0]) { throw "ASSERT_FAILED: import sem watcher ($($importCase[1])): esperado=$($importCase[0]) obtido=$flagged" }
    }

    # Comparacao com o binder real: cada chamada e analisada pelo inventario e tambem executada
    # contra uma funcao com os mesmos parametros, que aplica a regra do gate do motor.
    $oracle = {
        [CmdletBinding()]
        param([string]$InputPath, [switch]$StartWatcher, [string]$MonitorLogPath, [switch]$AllowWithoutWatcher, [string]$WithoutWatcherReason)
        if ($StartWatcher) { return -not [string]::IsNullOrWhiteSpace($MonitorLogPath) }
        return $AllowWithoutWatcher -and -not [string]::IsNullOrWhiteSpace($WithoutWatcherReason)
    }
    $enginePrefix = "`$t = Join-Path `$SharedSkillsRoot 'scripts/Invoke-GeneXusXpzImport.ps1'`n"
    function Test-ImportCallAgainstBinder {
        param([string]$Body, [bool]$Exact = $true)
        $path = New-Fixture $wrapDir 'w-binder.ps1' ($enginePrefix + $Body)
        $flagged = Test-XpzImportRealWithoutWatcher -WrapperPath $path
        $complete = [bool](& ([scriptblock]::Create("param(`$t)`nSet-StrictMode -Off`n" + $Body)) $oracle)
        if ($flagged -and $complete) { throw "ASSERT_FAILED: falso positivo frente ao binder: $Body" }
        if ($Exact -and -not $flagged -and -not $complete) { throw "ASSERT_FAILED: chamada incompleta aceita frente ao binder: $Body" }
    }

    $literals = @{ StartWatcher = @('$true', '$false'); MonitorLogPath = @("'m'", "''"); AllowWithoutWatcher = @('$true', '$false'); WithoutWatcherReason = @("'r'", '$null') }
    $splatPart = { param($name, $choice) if ($choice -gt 0) { "$name = $($literals[$name][$choice - 1])" } }
    $explicitPart = { param($name, $choice) if ($choice -gt 0) { "-${name}:$($literals[$name][$choice - 1])" } }
    $binderCases = 0
    foreach ($pair in @(@('StartWatcher', 'MonitorLogPath', 'AllowWithoutWatcher', 'WithoutWatcherReason'), @('AllowWithoutWatcher', 'WithoutWatcherReason', 'StartWatcher', 'MonitorLogPath'))) {
        # 3^4 escolhas (omitido/ligado/desligado) no par em foco x 3 situacoes do outro par.
        foreach ($code in 0..80) {
            $a = $code % 3; $b = [Math]::Floor($code / 3) % 3; $c = [Math]::Floor($code / 9) % 3; $d = [Math]::Floor($code / 27) % 3
            foreach ($other in 0..2) {
                $inSplat = @((& $splatPart $pair[0] $a), (& $splatPart $pair[1] $b)) + @(if ($other -eq 1) { (& $splatPart $pair[2] 1), (& $splatPart $pair[3] 1) })
                $inCall = @((& $explicitPart $pair[0] $c), (& $explicitPart $pair[1] $d)) + @(if ($other -eq 2) { (& $explicitPart $pair[2] 1), (& $explicitPart $pair[3] 1) })
                $hash = '$p = @{ ' + (@($inSplat | Where-Object { $_ }) -join '; ') + ' }; '
                $arguments = @($inCall | Where-Object { $_ }) -join ' '
                $call = if ($code % 2) { "& `$t @p $arguments" } else { "& `$t $arguments @p" }
                Test-ImportCallAgainstBinder -Body ($hash + $call)
                $binderCases++
            }
        }
    }
    # Escritas sucessivas na chave do splat: nunca acusar o que o binder completa.
    $writeOps = @("= 'm'", '= $null', "= ''", "+= 'x'", '+= $null', "??= 'x'", '??= $null')
    foreach ($seed in @('', "; MonitorLogPath = 'm'", '; MonitorLogPath = $null')) {
        foreach ($first in $writeOps) {
            foreach ($second in $writeOps) {
                $exact = $second.StartsWith('= ') -or ($first.StartsWith('= ') -and $second.EndsWith('$null'))
                Test-ImportCallAgainstBinder -Exact $exact -Body "`$p = @{ StartWatcher = `$true$seed }; `$p.MonitorLogPath $first; `$p['MonitorLogPath'] $second; & `$t @p"
                $binderCases++
            }
        }
    }
    if ($binderCases -lt 600) { throw "ASSERT_FAILED: comparacao com o binder executou so $binderCases casos" }

    Write-Output 'XPZ_WRAPPER_ENGINE_PARAM_SELFTEST_OK'
} finally {
    if ($tempRoot.StartsWith([System.IO.Path]::GetTempPath(), [System.StringComparison]::OrdinalIgnoreCase) -and
        (Test-Path -LiteralPath $tempRoot -PathType Container)) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
