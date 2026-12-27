#requires -Version 7.4

<#
.SYNOPSIS
  Self-test do orquestrador Invoke-XpzKbParallelPrePushPhase1.ps1 (Fase 1 mecanica
  da rotina pre-push de pasta paralela de KB). Sentinela:
  XPZ_KB_PREPUSH_PHASE1_SELFTEST_OK.

.DESCRIPTION
  Monta repos git de fixture com wrappers locais STUB de K8/K9 e exercita a
  consolidacao pushReadiness e os caminhos de contrato:
    1. READY        - repo limpo + stubs verdes + -SkipFetch -> ready (exit 0).
    2. K8 red       - estado bloqueante do setup-audit -> blocked.
    3. K9 block     - status BLOCK do index gate -> blocked.
    3b-3f. K9 mask  - sourceMaskDegraded ausente/inconsistente/tipo invalido bloqueia; true+aviso passa.
    4. wrapper none - sem wrapper de setup-audit -> K8 block (resolvedBy none).
    5. ambiguous    - 2 wrappers de setup-audit sem config -> K8 block.
    6. BaseRef inv. - ref inexistente -> unknown -> blocked.
    7. commitsBehind- BaseRef a frente do HEAD -> G1 block -> blocked.
    8. fetch fail   - sem -SkipFetch e sem remote -> G0 unknown -> blocked.
    9. G5 broken    - .ps1 local com erro de parse -> G5 block -> blocked.
   10. K11 fires    - acervo com antipattern not-not no diff -> blocked.
   11. G4 acervo     - whitespace no acervo -> warn.
   12. G4 front add  - whitespace em XML novo/adicionado da frente -> warn + -AsText legivel.
   13. G4 front nonXML - whitespace em nao-XML novo/adicionado da frente -> block.
   14. G4 front mod  - whitespace em XML rastreado/modificado da frente -> block.
   15. G4 other      - whitespace fora de acervo/frente -> block.
   16. G4 path a/b   - caminho real iniciando por a/b nao e reclassificado.
   17. G4 unknown    - saida nao parseavel de git diff --check permanece unknown.
   18. closure none  - sem registro de fechamento -> detected=false; baseSha/headSha completos.
   19. closure range - registro no intervalo -> detected; trecho do registro nao vaza no G4.
   20. closure tree  - registro so na arvore -> detected; pushReadiness so pelo G3.
   21. G4 ctx closure - trecho do registro na forma 'texto:numero: texto' nao vaza nem infla a contagem.
   22. G4 ctx acervo - trecho do acervo nessa forma continua warn; caminho iniciado por '+' continua achado.
   23. closure regex - closureRecordPattern invalido ou vazio -> padrao da casa + patternWarning.
   24. closure type  - closureRecordPattern de tipo nao texto -> idem 23; chave ausente nao avisa; regex valida propria vale.
   25. closure ren   - registro renomeado na arvore -> detected pelo caminho de origem.
   26. refs drift    - HEAD ou BaseRef muda durante a execucao -> G0 unknown -> blocked; hashes do inicio.
   27. base ABA      - BaseRef movida e restaurada durante a execucao -> G1 segue o hash capturado.
   28. base ausente  - BaseRef que so existe durante os gates -> baseSha nulo -> G0 unknown -> blocked.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'XpzKbPrePushSelfTestSupport.ps1')

$orch = Join-Path $PSScriptRoot 'Invoke-XpzKbParallelPrePushPhase1.ps1'
$repos = [System.Collections.Generic.List[string]]::new()

$stubGreenAudit = @'
param([switch]$AsJson)
'{"estado_operacional_sugerido":"materializado_e_indice_validado"}'
'@
$stubRedAudit = @'
param([switch]$AsJson)
'{"estado_operacional_sugerido":"auditoria_incompleta"}'
'@
$stubOkIndex = @'
param([switch]$AsJson)
'{"status":"OK","sourceMaskDegraded":false,"sourceMaskDegradedWarning":null}'
'@
$stubBlockIndex = @'
param([switch]$AsJson)
'{"status":"BLOCK","reason":"fixture block"}'
'@
$stubOldIndex = @'
param([switch]$AsJson)
'{"status":"OK"}'
'@
$stubMaskedIndex = @'
param([switch]$AsJson)
'{"status":"OK","sourceMaskDegraded":true,"sourceMaskDegradedWarning":"cobertura parcial de fixture"}'
'@
$stubMaskedNoWarningIndex = @'
param([switch]$AsJson)
'{"status":"OK","sourceMaskDegraded":true}'
'@
$stubMaskedInconsistentIndex = @'
param([switch]$AsJson)
'{"status":"OK","sourceMaskDegraded":false,"sourceMaskDegradedWarning":"aviso indevido"}'
'@
$stubMaskedWrongTypeIndex = @'
param([switch]$AsJson)
'{"status":"OK","sourceMaskDegraded":"false"}'
'@

function Assert-True {
  param([bool]$Cond, [string]$Message)
  if (-not $Cond) { throw "FALHA: $Message" }
}

function New-OrchBase {
  # Repo com stubs verdes de K8/K9 commitados; retorna { Root, Base }.
  $root = New-XpzPrePushSelfTestRepo -Slug 'orch'; $repos.Add($root)
  Set-XpzPrePushSelfTestFile -Root $root -RelPath 'scripts/Test-FixKbSetupAudit.ps1' -Content $stubGreenAudit
  Set-XpzPrePushSelfTestFile -Root $root -RelPath 'scripts/Test-FixKbIndexGate.ps1'  -Content $stubOkIndex
  Set-XpzPrePushSelfTestFile -Root $root -RelPath 'README.md' -Content "fixture`n"
  $base = New-XpzPrePushSelfTestCommit -Root $root -Message 'base + stubs verdes'
  return [pscustomobject]@{ Root = $root; Base = $base }
}

function Invoke-Orch {
  param([string]$Root, [string]$BaseRef, [switch]$NoSkipFetch, [switch]$AsText)
  $a = @('-RepoRoot', $Root, '-BaseRef', $BaseRef)
  if (-not $NoSkipFetch) { $a += '-SkipFetch' }
  if ($AsText) { $a += '-AsText' }
  return Invoke-XpzSelfTestScript -ScriptPath $orch -ScriptArgs $a
}

try {
  # --- 1: READY ---
  $r1 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r1.Root -RelPath 'README.md' -Content "fixture v2`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r1.Root -Message '1: neutro')
  $o1 = Invoke-Orch -Root $r1.Root -BaseRef $r1.Base
  Assert-True ($o1.exit -eq 0) "1: exit 0 esperado; obtido $($o1.exit). stdout=$($o1.stdout)"
  Assert-True ($o1.json.pushReadiness -eq 'ready') "1: pushReadiness ready esperado; obtido $($o1.json.pushReadiness)"
  Assert-True ($null -eq (@($o1.json.gates | Where-Object { $_.id -eq 'K8' })[0]).detail) '1: K8 ok nao deveria trazer detail.'
  Assert-True ($null -ne $o1.json.skillsBase -and [string]$o1.json.skillsBase.headSha -match '^([0-9a-f]{40,64})?$') "1: skillsBase esperado; obtido $($o1.json.skillsBase | ConvertTo-Json -Compress)"

  # --- 1b: K8 warn -> detail so com as linhas que nao estao OK, sem lista fixa de chaves ---
  $r1b = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r1b.Root -RelPath 'scripts/Test-FixKbSetupAudit.ps1' -Content @'
param([switch]$AsJson)
'{"sync/materializacao":"OK","sync/materializacao.evidencia":"EVID-OK","chave/nova":"COLISAO","chave/nova.evidencia":"EVID-NOVA","chave/nova.aviso":"AVISO-NOVO","wrappers/inventario":["INVENTORY_GAPS: Falta.ps1","INVENTORY_OK"],"setup_contract_signature_hash":"HASH-X","estado_operacional_sugerido":"atualizacao_metodologica_pendente"}'
'@
  [void](New-XpzPrePushSelfTestCommit -Root $r1b.Root -Message '1b: setup-audit pendente')
  $o1b = Invoke-Orch -Root $r1b.Root -BaseRef $r1b.Base
  $k8_1b = @($o1b.json.gates | Where-Object { $_.id -eq 'K8' })[0]
  Assert-True ($k8_1b.status -eq 'warn' -and (@($k8_1b.detail) -join '|') -eq 'chave/nova: COLISAO -- EVID-NOVA|chave/nova.aviso: AVISO-NOVO|wrappers/inventario: INVENTORY_GAPS: Falta.ps1') "1b: detail do K8 inesperado: $(@($k8_1b.detail) -join '|')"

  # --- 2: K8 red -> blocked ---
  $r2 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r2.Root -RelPath 'scripts/Test-FixKbSetupAudit.ps1' -Content $stubRedAudit
  [void](New-XpzPrePushSelfTestCommit -Root $r2.Root -Message '2: setup-audit vermelho')
  $o2 = Invoke-Orch -Root $r2.Root -BaseRef $r2.Base
  Assert-True ($o2.json.pushReadiness -eq 'blocked') "2: blocked esperado; obtido $($o2.json.pushReadiness)"
  Assert-True ((@($o2.json.gates | Where-Object { $_.id -eq 'K8' })[0]).status -eq 'block') "2: K8 block esperado"

  # --- 3: K9 block -> blocked ---
  $r3 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r3.Root -RelPath 'scripts/Test-FixKbIndexGate.ps1' -Content $stubBlockIndex
  [void](New-XpzPrePushSelfTestCommit -Root $r3.Root -Message '3: index gate block')
  $o3 = Invoke-Orch -Root $r3.Root -BaseRef $r3.Base
  Assert-True ($o3.json.pushReadiness -eq 'blocked') "3: blocked esperado; obtido $($o3.json.pushReadiness)"
  Assert-True ((@($o3.json.gates | Where-Object { $_.id -eq 'K9' })[0]).status -eq 'block') "3: K9 block esperado"

  # --- 3b: K9 antigo sem sourceMaskDegraded -> block de contrato ---
  $r3b = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r3b.Root -RelPath 'scripts/Test-FixKbIndexGate.ps1' -Content $stubOldIndex
  [void](New-XpzPrePushSelfTestCommit -Root $r3b.Root -Message '3b: index gate antigo')
  $o3b = Invoke-Orch -Root $r3b.Root -BaseRef $r3b.Base
  $k9_3b = @($o3b.json.gates | Where-Object { $_.id -eq 'K9' })[0]
  Assert-True ($o3b.json.pushReadiness -eq 'blocked') "3b: blocked esperado; obtido $($o3b.json.pushReadiness)"
  Assert-True ($k9_3b.status -eq 'block') "3b: K9 block esperado"
  Assert-True ([string]$k9_3b.message -match 'sourceMaskDegraded') "3b: mensagem deveria citar sourceMaskDegraded; obtido $($k9_3b.message)"

  # --- 3c: K9 com mascara degradada e aviso -> ok com aviso ---
  $r3c = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r3c.Root -RelPath 'scripts/Test-FixKbIndexGate.ps1' -Content $stubMaskedIndex
  [void](New-XpzPrePushSelfTestCommit -Root $r3c.Root -Message '3c: index gate com mascara degradada')
  $o3c = Invoke-Orch -Root $r3c.Root -BaseRef $r3c.Base
  $k9_3c = @($o3c.json.gates | Where-Object { $_.id -eq 'K9' })[0]
  Assert-True ($k9_3c.status -eq 'ok') "3c: K9 ok esperado; obtido $($k9_3c.status)"
  Assert-True ([string]$k9_3c.message -match 'cobertura parcial de mascara') "3c: mensagem deveria citar cobertura parcial; obtido $($k9_3c.message)"

  # --- 3d: K9 com mascara degradada sem aviso -> block ---
  $r3d = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r3d.Root -RelPath 'scripts/Test-FixKbIndexGate.ps1' -Content $stubMaskedNoWarningIndex
  [void](New-XpzPrePushSelfTestCommit -Root $r3d.Root -Message '3d: index gate sem aviso')
  $o3d = Invoke-Orch -Root $r3d.Root -BaseRef $r3d.Base
  $k9_3d = @($o3d.json.gates | Where-Object { $_.id -eq 'K9' })[0]
  Assert-True ($o3d.json.pushReadiness -eq 'blocked') "3d: blocked esperado; obtido $($o3d.json.pushReadiness)"
  Assert-True ([string]$k9_3d.message -match 'sem sourceMaskDegradedWarning') "3d: mensagem deveria citar aviso ausente; obtido $($k9_3d.message)"

  # --- 3e: K9 com estado inconsistente -> block ---
  $r3e = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r3e.Root -RelPath 'scripts/Test-FixKbIndexGate.ps1' -Content $stubMaskedInconsistentIndex
  [void](New-XpzPrePushSelfTestCommit -Root $r3e.Root -Message '3e: index gate inconsistente')
  $o3e = Invoke-Orch -Root $r3e.Root -BaseRef $r3e.Base
  $k9_3e = @($o3e.json.gates | Where-Object { $_.id -eq 'K9' })[0]
  Assert-True ($o3e.json.pushReadiness -eq 'blocked') "3e: blocked esperado; obtido $($o3e.json.pushReadiness)"
  Assert-True ([string]$k9_3e.message -match 'inconsistente') "3e: mensagem deveria citar estado inconsistente; obtido $($k9_3e.message)"

  # --- 3f: tipo invalido de sourceMaskDegraded -> block ---
  $r3f = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r3f.Root -RelPath 'scripts/Test-FixKbIndexGate.ps1' -Content $stubMaskedWrongTypeIndex
  [void](New-XpzPrePushSelfTestCommit -Root $r3f.Root -Message '3f: index gate tipo invalido')
  $o3f = Invoke-Orch -Root $r3f.Root -BaseRef $r3f.Base
  $k9_3f = @($o3f.json.gates | Where-Object { $_.id -eq 'K9' })[0]
  Assert-True ($o3f.json.pushReadiness -eq 'blocked') "3f: blocked esperado; obtido $($o3f.json.pushReadiness)"
  Assert-True ([string]$k9_3f.message -match 'sourceMaskDegraded') "3f: mensagem deveria citar sourceMaskDegraded; obtido $($k9_3f.message)"

  # --- 4: wrapper none -> K8 block ---
  $r4 = New-OrchBase
  Remove-XpzPrePushSelfTestPath -Root $r4.Root -RelPath 'scripts/Test-FixKbSetupAudit.ps1'
  [void](New-XpzPrePushSelfTestCommit -Root $r4.Root -Message '4: sem setup-audit')
  $o4 = Invoke-Orch -Root $r4.Root -BaseRef $r4.Base
  Assert-True ($o4.json.pushReadiness -eq 'blocked') "4: blocked esperado; obtido $($o4.json.pushReadiness)"
  Assert-True ((@($o4.json.gates | Where-Object { $_.id -eq 'K8' })[0]).status -eq 'block') "4: K8 block (none) esperado"

  # --- 5: ambiguous -> K8 block ---
  $r5 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r5.Root -RelPath 'scripts/Test-OutroKbSetupAudit.ps1' -Content $stubGreenAudit
  [void](New-XpzPrePushSelfTestCommit -Root $r5.Root -Message '5: dois setup-audit')
  $o5 = Invoke-Orch -Root $r5.Root -BaseRef $r5.Base
  Assert-True ($o5.json.pushReadiness -eq 'blocked') "5: blocked esperado; obtido $($o5.json.pushReadiness)"
  Assert-True ((@($o5.json.gates | Where-Object { $_.id -eq 'K8' })[0]).status -eq 'block') "5: K8 block (ambiguous) esperado"

  # --- 6: BaseRef inexistente -> blocked (unknown) ---
  $r6 = New-OrchBase
  $o6 = Invoke-Orch -Root $r6.Root -BaseRef 'ref-que-nao-existe'
  Assert-True ($o6.json.pushReadiness -eq 'blocked') "6: blocked esperado; obtido $($o6.json.pushReadiness)"
  Assert-True (@($o6.json.gates | Where-Object { $_.status -eq 'unknown' }).Count -gt 0) "6: ao menos um gate unknown esperado"

  # --- 7: commitsBehind -> G1 block ---
  $r7 = New-OrchBase
  & git -C $r7.Root checkout -q -b ahead 2>$null
  Set-XpzPrePushSelfTestFile -Root $r7.Root -RelPath 'README.md' -Content "ahead`n"
  $aheadSha = New-XpzPrePushSelfTestCommit -Root $r7.Root -Message '7: commit a frente'
  & git -C $r7.Root checkout -q main 2>$null
  $o7 = Invoke-Orch -Root $r7.Root -BaseRef $aheadSha
  Assert-True ($o7.json.pushReadiness -eq 'blocked') "7: blocked esperado; obtido $($o7.json.pushReadiness)"
  Assert-True ((@($o7.json.gates | Where-Object { $_.id -eq 'G1' })[0]).status -eq 'block') "7: G1 block (commitsBehind) esperado"

  # --- 8: fetch fail (sem -SkipFetch, sem remote) -> G0 unknown ---
  $r8 = New-OrchBase
  $o8 = Invoke-Orch -Root $r8.Root -BaseRef $r8.Base -NoSkipFetch
  Assert-True ($o8.json.pushReadiness -eq 'blocked') "8: blocked esperado; obtido $($o8.json.pushReadiness)"
  Assert-True ((@($o8.json.gates | Where-Object { $_.id -eq 'G0' })[0]).status -eq 'unknown') "8: G0 unknown (fetch fail) esperado"
  Assert-True (@((@($o8.json.gates | Where-Object { $_.id -eq 'G0' })[0]).detail).Count -gt 0 -and (@($o8.json.gates | Where-Object { $_.id -eq 'G0' })[0]).detail) "8: G0 deveria trazer a mensagem do Git em detail"

  # --- 8b: credencial na URL do remoto nao vaza no detail nem na saida ---
  & git -C $r8.Root remote add origin 'https://usuario:segredo-de-teste@127.0.0.1:1/x.git' 2>$null
  $o8b = Invoke-Orch -Root $r8.Root -BaseRef $r8.Base -NoSkipFetch
  $g8b = @($o8b.json.gates | Where-Object { $_.id -eq 'G0' })[0]
  Assert-True ($g8b.status -eq 'unknown') "8b: G0 unknown esperado"
  Assert-True ((@($g8b.detail) -join ' ') -match '127\.0\.0\.1') "8b: detail deveria trazer o erro do Git com o host"
  Assert-True (($o8b.json | ConvertTo-Json -Depth 12) -notmatch 'segredo-de-teste') "8b: credencial da URL vazou na saida"

  # --- 9: G5 broken -> block ---
  $r9 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r9.Root -RelPath 'scripts/Quebrado.ps1' -Content "function {`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r9.Root -Message '9: ps1 quebrado')
  $o9 = Invoke-Orch -Root $r9.Root -BaseRef $r9.Base
  Assert-True ($o9.json.pushReadiness -eq 'blocked') "9: blocked esperado; obtido $($o9.json.pushReadiness)"
  Assert-True ((@($o9.json.gates | Where-Object { $_.id -eq 'G5' })[0]).status -eq 'block') "9: G5 block esperado"

  # --- 10: K11 fires -> blocked ---
  $r10 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r10.Root -RelPath 'ObjetosDaKbEmXml/Procedure/Bug.xml' -Content '<Object type="Procedure" name="Bug"><Source>if (not not Cliente.IsNull()) msg(1) endif</Source></Object>'
  [void](New-XpzPrePushSelfTestCommit -Root $r10.Root -Message '10: antipattern')
  $o10 = Invoke-Orch -Root $r10.Root -BaseRef $r10.Base
  Assert-True ($o10.json.pushReadiness -eq 'blocked') "10: blocked esperado; obtido $($o10.json.pushReadiness)"
  Assert-True ((@($o10.json.gates | Where-Object { $_.id -eq 'K11' })[0]).status -eq 'block') "10: K11 block esperado"

  # --- 11: G4 whitespace no acervo -> warn ---
  $r11 = New-OrchBase
  & git -C $r11.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r11.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r11.Root -RelPath 'ObjetosDaKbEmXml/Procedure/Objeto.xml' -Content "<Object>`n  <Source>ok</Source>  `n</Object>`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r11.Root -Message '11: whitespace acervo')
  $o11 = Invoke-Orch -Root $r11.Root -BaseRef $r11.Base
  $g4_11 = (@($o11.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o11.exit -eq 2) "11: exit 2 esperado por warn; obtido $($o11.exit). stdout=$($o11.stdout)"
  Assert-True ($g4_11.status -eq 'warn') "11: G4 warn esperado; obtido $($g4_11.status)"
  $g4_11WarnDetails = @($g4_11.detail | Where-Object { $_.path -eq 'ObjetosDaKbEmXml/Procedure/Objeto.xml' -and $_.classification -eq 'warn' })
  Assert-True ($g4_11WarnDetails.Count -gt 0) '11: G4 deveria classificar path de acervo como warn.'

  # --- 12: G4 whitespace em XML novo/adicionado na frente, com acento e espaco -> warn ---
  $r12 = New-OrchBase
  & git -C $r12.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r12.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r12.Root -RelPath 'ObjetosGeradosParaImportacaoNaKbNoGenexus/Frente Acento/Objeto Açao.xml' -Content "<Object>`n  <Source>ok</Source>  `n</Object>`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r12.Root -Message '12: whitespace frente adicionada')
  $o12 = Invoke-Orch -Root $r12.Root -BaseRef $r12.Base
  $g4_12 = (@($o12.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o12.exit -eq 2) "12: exit 2 esperado por warn; obtido $($o12.exit). stdout=$($o12.stdout)"
  Assert-True ($g4_12.status -eq 'warn') "12: G4 warn esperado; obtido $($g4_12.status)"
  $g4_12WarnDetails = @($g4_12.detail | Where-Object { $_.path -eq 'ObjetosGeradosParaImportacaoNaKbNoGenexus/Frente Acento/Objeto Açao.xml' -and $_.classification -eq 'warn' })
  Assert-True ($g4_12WarnDetails.Count -gt 0) '12: path com acento/espaco em arquivo adicionado da frente deveria ser warn, nao block.'
  $o12Text = Invoke-Orch -Root $r12.Root -BaseRef $r12.Base -AsText
  Assert-True ($o12Text.exit -eq 2) "12: -AsText deveria preservar exit 2; obtido $($o12Text.exit). stdout=$($o12Text.stdout)"
  Assert-True ($o12Text.stdout -match 'ObjetosGeradosParaImportacaoNaKbNoGenexus/Frente Acento/Objeto Açao\.xml:\d+: trailing whitespace\. \[classification=warn\]') '12: -AsText deveria renderizar detalhe G4 estruturado como path:linha: mensagem [classification=warn].'
  Assert-True ($o12Text.stdout -notmatch '@\{|path=|classification=warn;') '12: -AsText nao deveria vazar renderizacao bruta de PSCustomObject.'

  # --- 13: G4 whitespace em arquivo nao-XML novo/adicionado na frente -> block ---
  $r13 = New-OrchBase
  & git -C $r13.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r13.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r13.Root -RelPath 'ObjetosGeradosParaImportacaoNaKbNoGenexus/Frente/README.md' -Content "nota com espaco  `n"
  [void](New-XpzPrePushSelfTestCommit -Root $r13.Root -Message '13: whitespace frente nao xml adicionada')
  $o13 = Invoke-Orch -Root $r13.Root -BaseRef $r13.Base
  $g4_13 = (@($o13.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o13.json.pushReadiness -eq 'blocked') "13: blocked esperado; obtido $($o13.json.pushReadiness)"
  Assert-True ($g4_13.status -eq 'block') "13: G4 block esperado para arquivo nao-XML adicionado; obtido $($g4_13.status)"

  # --- 14: G4 whitespace em XML rastreado/modificado da frente -> block ---
  $r14 = New-OrchBase
  & git -C $r14.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r14.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r14.Root -RelPath 'ObjetosGeradosParaImportacaoNaKbNoGenexus/Frente/Objeto.xml' -Content "<Object>`n  <Source>base</Source>`n</Object>`n"
  $r14Base2 = New-XpzPrePushSelfTestCommit -Root $r14.Root -Message '14: base frente'
  Set-XpzPrePushSelfTestFile -Root $r14.Root -RelPath 'ObjetosGeradosParaImportacaoNaKbNoGenexus/Frente/Objeto.xml' -Content "<Object>`n  <Source>modificado</Source>  `n</Object>`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r14.Root -Message '14: whitespace frente rastreada')
  $o14 = Invoke-Orch -Root $r14.Root -BaseRef $r14Base2
  $g4_14 = (@($o14.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o14.json.pushReadiness -eq 'blocked') "14: blocked esperado; obtido $($o14.json.pushReadiness)"
  Assert-True ($g4_14.status -eq 'block') "14: G4 block esperado; obtido $($g4_14.status)"

  # --- 15: G4 whitespace fora do acervo/frente -> block ---
  $r15 = New-OrchBase
  & git -C $r15.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r15.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r15.Root -RelPath 'docs/Nota.txt' -Content "linha com espaco  `n"
  [void](New-XpzPrePushSelfTestCommit -Root $r15.Root -Message '15: whitespace fora')
  $o15 = Invoke-Orch -Root $r15.Root -BaseRef $r15.Base
  $g4_15 = (@($o15.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o15.json.pushReadiness -eq 'blocked') "15: blocked esperado; obtido $($o15.json.pushReadiness)"
  Assert-True ($g4_15.status -eq 'block') "15: G4 block esperado; obtido $($g4_15.status)"

  # --- 16: G4 nao remove a/b de caminho real ---
  $r16 = New-OrchBase
  & git -C $r16.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r16.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r16.Root -RelPath 'a/b/ObjetosDaKbEmXml/Procedure/Objeto.xml' -Content "<Object>`n  <Source>ok</Source>  `n</Object>`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r16.Root -Message '16: caminho real a b')
  $o16 = Invoke-Orch -Root $r16.Root -BaseRef $r16.Base
  $g4_16 = (@($o16.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o16.json.pushReadiness -eq 'blocked') "16: blocked esperado; obtido $($o16.json.pushReadiness)"
  Assert-True ($g4_16.status -eq 'block') "16: G4 block esperado para path real a/b; obtido $($g4_16.status)"
  $g4_16Details = @($g4_16.detail | Where-Object { $_.path -eq 'a/b/ObjetosDaKbEmXml/Procedure/Objeto.xml' -and $_.classification -eq 'block' })
  Assert-True ($g4_16Details.Count -gt 0) '16: path real a/b/... nao deve virar acervo por normalizacao.'

  # --- 17: G4 preserva unknown quando so ha linhas nao parseaveis ---
  $r17 = New-OrchBase
  $o17 = Invoke-Orch -Root $r17.Root -BaseRef 'refs/heads/inexistente'
  $g4_17 = (@($o17.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($g4_17.status -eq 'unknown') "17: G4 unknown esperado; obtido $($g4_17.status)"
  $g4_17UnparsedDetails = @($g4_17.detail | Where-Object { $_.classification -eq 'unparsed' })
  Assert-True ($g4_17UnparsedDetails.Count -gt 0) '17: G4 deveria preservar linha nao parseada como detalhe unparsed.'

  # --- 18: sem registro de fechamento -> closureReview nao detectado + hashes completos ---
  $o18 = $o1
  Assert-True ($o18.json.closureReview.detected -eq $false) "18: closureReview.detected false esperado; obtido $($o18.json.closureReview.detected)"
  Assert-True ($null -eq $o18.json.closureReview.nextStep) '18: nextStep deveria ser nulo sem fechamento detectado.'
  $r1Head = ((& git -C $r1.Root rev-parse HEAD) | Out-String).Trim()
  Assert-True ($o18.json.baseSha -eq $r1.Base) "18: baseSha deveria ser o hash completo da BaseRef; obtido $($o18.json.baseSha)"
  Assert-True ($o18.json.headSha -eq $r1Head) "18: headSha deveria ser o hash completo do HEAD; obtido $($o18.json.headSha)"

  # --- 19: registro de fechamento no intervalo, com whitespace -> detectado; trecho nao vaza ---
  $r19 = New-OrchBase
  & git -C $r19.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r19.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r19.Root -RelPath 'Revisoes/Revisao-Fechamento-9999-Perguntas-e-Respostas.md' -Content "# Registro`nCONCLUSAO-SECRETA-FIXTURE  `n"
  [void](New-XpzPrePushSelfTestCommit -Root $r19.Root -Message '19: registro de fechamento no intervalo')
  $o19 = Invoke-Orch -Root $r19.Root -BaseRef $r19.Base
  Assert-True ($o19.json.closureReview.detected -eq $true) "19: closureReview.detected true esperado; obtido $($o19.json.closureReview.detected)"
  Assert-True (@($o19.json.closureReview.recordsInRange) -contains 'Revisoes/Revisao-Fechamento-9999-Perguntas-e-Respostas.md') '19: registro deveria aparecer em recordsInRange.'
  Assert-True ([string]$o19.json.closureReview.nextStep -match 'fechamento-de-versao\.md') '19: nextStep deveria apontar o roteiro de fechamento.'
  Assert-True ([string]$o19.json.closureReview.nextStep -match 'Invoke-XpzKbClosurePass\.ps1 Status' -and [string]$o19.json.closureReview.nextStep -notmatch 'delta inteiro|por inteiro') '19: nextStep deveria mandar usar o caderno, sem exigir leitura do delta inteiro.'
  Assert-True ($o19.stdout -notmatch 'CONCLUSAO-SECRETA-FIXTURE') '19: conteudo do registro de fechamento nao pode vazar no JSON (G4 detail).'
  $o19Text = Invoke-Orch -Root $r19.Root -BaseRef $r19.Base -AsText
  Assert-True ($o19Text.stdout -notmatch 'CONCLUSAO-SECRETA-FIXTURE') '19: conteudo do registro de fechamento nao pode vazar no -AsText.'
  Assert-True ($o19Text.stdout -match 'Fechamento de versao: DETECTADO') '19: -AsText deveria anunciar fechamento detectado.'

  # --- 20: registro de fechamento so na arvore (untracked) -> detectado; pushReadiness inalterado alem do G3 ---
  $r20 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r20.Root -RelPath 'README.md' -Content "fixture v2`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r20.Root -Message '20: neutro')
  Set-XpzPrePushSelfTestFile -Root $r20.Root -RelPath 'Revisoes/Revisao-Fechamento-9999-Perguntas-e-Respostas.md' -Content "# Registro pendente`n"
  $o20 = Invoke-Orch -Root $r20.Root -BaseRef $r20.Base
  Assert-True ($o20.json.closureReview.detected -eq $true) "20: closureReview.detected true esperado; obtido $($o20.json.closureReview.detected)"
  Assert-True (@($o20.json.closureReview.recordsInWorkingTree) -contains 'Revisoes/Revisao-Fechamento-9999-Perguntas-e-Respostas.md') '20: registro deveria aparecer em recordsInWorkingTree.'
  Assert-True ($o20.json.pushReadiness -eq 'warn') "20: pushReadiness warn (so G3) esperado; obtido $($o20.json.pushReadiness)"

  # --- 20b: registro pendente sem commits a revisar -> nextStep manda parar, sem abrir passada ---
  $head20 = ((& git -C $r20.Root rev-parse HEAD) | Out-String).Trim()
  Assert-True ([string]$o20.json.closureReview.nextStep -match 'pergunta literal indicada pelo caderno') '20: a pergunta final deveria ser a do caderno.'
  Assert-True ([string]$o20.json.closureReview.nextStep -match 'Open -Phase1JsonPath') '20b: com commits, nextStep deveria mandar abrir a passada.'
  $o20b = Invoke-Orch -Root $r20.Root -BaseRef $head20
  $next20b = [string]$o20b.json.closureReview.nextStep
  Assert-True ($o20b.json.commitsAhead -eq 0 -and $next20b -match 'Intervalo sem commits' -and $next20b -match 'Invoke-XpzKbClosurePass\.ps1 Status' -and $next20b -notmatch 'Open -Phase1JsonPath|pergunta literal') "20b: nextStep de intervalo vazio esperado; obtido $next20b"

  # --- 20c: base ilegivel -> o zero nao e tratado como intervalo vazio ---
  $o20c = Invoke-Orch -Root $r20.Root -BaseRef 'refs/heads/inexistente'
  $next20c = [string]$o20c.json.closureReview.nextStep
  Assert-True ($o20c.json.commitsAhead -eq 0 -and $next20c -match 'nao e confiavel' -and $next20c -notmatch 'Intervalo sem commits|Open -Phase1JsonPath|pergunta literal') "20c: nextStep de contagem nao confiavel esperado; obtido $next20c"

  # --- 21: contexto do registro com forma de achado ('texto:numero: texto') ---
  $closureRel = 'Revisoes/Revisao-Fechamento-9999-Perguntas-e-Respostas.md'
  $closureLeakContent = "VAZOU-1 simples `n- 14:30: VAZOU-2 hora `nProc.xml:120: VAZOU-3 citacao `n"
  $r21 = New-OrchBase
  & git -C $r21.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r21.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r21.Root -RelPath $closureRel -Content $closureLeakContent
  [void](New-XpzPrePushSelfTestCommit -Root $r21.Root -Message '21: registro com horario e citacao')
  $o21 = Invoke-Orch -Root $r21.Root -BaseRef $r21.Base
  $g4_21 = (@($o21.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($o21.stdout -notmatch 'VAZOU') '21: conteudo do registro nao pode vazar no JSON.'
  Assert-True ($g4_21.message -match '^3 whitespace') "21: contagem 3 esperada; obtido $($g4_21.message)"
  $o21Text = Invoke-Orch -Root $r21.Root -BaseRef $r21.Base -AsText
  Assert-True ($o21Text.stdout -notmatch 'VAZOU') '21: conteudo do registro nao pode vazar no -AsText.'

  # --- 22: contexto do acervo com forma de achado -> segue warn; caminho '+...' segue achado ---
  $r22 = New-OrchBase
  & git -C $r22.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r22.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r22.Root -RelPath 'ObjetosDaKbEmXml/Procedure/Objeto.xml' -Content "<Object>`nmsg:10: texto `n</Object>`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r22.Root -Message '22: contexto do acervo')
  $o22 = Invoke-Orch -Root $r22.Root -BaseRef $r22.Base
  $g4_22 = (@($o22.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($g4_22.status -eq 'warn') "22: G4 warn esperado; obtido $($g4_22.status)"
  Assert-True ($g4_22.message -match '^1 whitespace') "22: contagem 1 esperada; obtido $($g4_22.message)"
  Set-XpzPrePushSelfTestFile -Root $r22.Root -RelPath '+nota.txt' -Content "linha `n"
  [void](New-XpzPrePushSelfTestCommit -Root $r22.Root -Message '22: caminho iniciado por +')
  $o22b = Invoke-Orch -Root $r22.Root -BaseRef $r22.Base
  $g4_22b = (@($o22b.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($g4_22b.status -eq 'block') "22: G4 block esperado para '+nota.txt'; obtido $($g4_22b.status)"
  Assert-True (@($g4_22b.detail | Where-Object { $_.path -eq '+nota.txt' }).Count -eq 1) "22: '+nota.txt' deveria ser achado."

  # --- 23: closureRecordPattern invalido/vazio -> padrao da casa + aviso; nada vaza ---
  Assert-True ($null -eq $o21.json.closureReview.patternWarning) '23: patternWarning deveria ser nulo sem config.'
  foreach ($badPattern in @('(abc', '')) {
    $r23 = New-OrchBase
    & git -C $r23.Root config core.whitespace blank-at-eol 2>$null
    & git -C $r23.Root config core.autocrlf false 2>$null
    $cfg23 = @{ layerTokens = @{ closureRecordPattern = $badPattern } } | ConvertTo-Json
    Set-XpzPrePushSelfTestFile -Root $r23.Root -RelPath 'kb-parallel-pre-push.config.json' -Content $cfg23
    Set-XpzPrePushSelfTestFile -Root $r23.Root -RelPath $closureRel -Content $closureLeakContent
    [void](New-XpzPrePushSelfTestCommit -Root $r23.Root -Message '23: padrao ruim')
    $o23 = Invoke-Orch -Root $r23.Root -BaseRef $r23.Base
    Assert-True (-not [string]::IsNullOrWhiteSpace([string]$o23.json.closureReview.patternWarning)) "23: patternWarning esperado para '$badPattern'."
    Assert-True (@($o23.json.closureReview.recordsInRange).Count -eq 1) "23: so o registro deveria casar com '$badPattern'."
    Assert-True ($o23.stdout -notmatch 'VAZOU') "23: conteudo vazou com padrao '$badPattern'."
    $o23Text = Invoke-Orch -Root $r23.Root -BaseRef $r23.Base -AsText
    Assert-True ($o23Text.stdout -match 'AVISO: layerTokens\.closureRecordPattern') "23: -AsText deveria avisar para '$badPattern'."
  }

  # --- 24: valor explicito de tipo nao texto -> padrao da casa + aviso; ausente nao avisa; regex propria vale ---
  $cases24 = @(
    @{ Json = '{"layerTokens":{"closureRecordPattern":null}}'; Warn = $true },
    @{ Json = '{"layerTokens":{"closureRecordPattern":[]}}'; Warn = $true },
    @{ Json = '{"layerTokens":{"closureRecordPattern":{"a":1}}}'; Warn = $true },
    @{ Json = '{"layerTokens":{"closureRecordPattern":5}}'; Warn = $true },
    @{ Json = '{"layerTokens":{"closureRecordPattern":true}}'; Warn = $true },
    @{ Json = '{"layerTokens":{"acervoDirName":"ObjetosDaKbEmXml"}}'; Warn = $false },
    @{ Json = '{"layerTokens":null}'; Warn = $false },
    @{ Json = '{"layerTokens":{"closureRecordPattern":"(?i)^Revisoes/"}}'; Warn = $false }
  )
  $r24 = New-OrchBase
  & git -C $r24.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r24.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r24.Root -RelPath $closureRel -Content $closureLeakContent
  [void](New-XpzPrePushSelfTestCommit -Root $r24.Root -Message '24: registro')
  foreach ($c24 in $cases24) {
    Set-XpzPrePushSelfTestFile -Root $r24.Root -RelPath 'kb-parallel-pre-push.config.json' -Content $c24.Json
    $o24 = Invoke-Orch -Root $r24.Root -BaseRef $r24.Base
    $hasWarn24 = -not [string]::IsNullOrWhiteSpace([string]$o24.json.closureReview.patternWarning)
    Assert-True ($hasWarn24 -eq $c24.Warn) "24: patternWarning=$($c24.Warn) esperado para $($c24.Json)."
    Assert-True ($o24.json.closureReview.detected -eq $true) "24: detected true esperado para $($c24.Json)."
    Assert-True ($o24.stdout -notmatch 'VAZOU') "24: conteudo vazou com $($c24.Json)."
  }
  Assert-True ($o24.json.closureReview.recordPattern -eq '(?i)^Revisoes/') '24: regex valida propria deveria ser usada.'

  # --- 25: registro renomeado na arvore -> detectado pelo caminho de origem ---
  $r25 = New-OrchBase
  Set-XpzPrePushSelfTestFile -Root $r25.Root -RelPath $closureRel -Content "a`nb`nc`nd`n"
  $r25Head = New-XpzPrePushSelfTestCommit -Root $r25.Root -Message '25: registro commitado'
  & git -C $r25.Root mv $closureRel 'Nota.md' 2>$null
  $o25 = Invoke-Orch -Root $r25.Root -BaseRef $r25Head
  Assert-True ($o25.json.closureReview.detected -eq $true) '25: renome na arvore deveria ser detectado pela origem.'
  Assert-True (@($o25.json.closureReview.recordsInWorkingTree) -contains $closureRel) '25: caminho de origem esperado em recordsInWorkingTree.'
  Assert-True ($o25.json.pushReadiness -eq 'warn') "25: pushReadiness warn (so G3) esperado; obtido $($o25.json.pushReadiness)"

  # --- 25b: registro renomeado e commitado para nome fora do padrao, com whitespace -> detectado pela origem; trecho nao vaza ---
  $r25b = New-OrchBase
  & git -C $r25b.Root config core.whitespace blank-at-eol 2>$null
  & git -C $r25b.Root config core.autocrlf false 2>$null
  Set-XpzPrePushSelfTestFile -Root $r25b.Root -RelPath $closureRel -Content "# Registro`n"
  $base25b = New-XpzPrePushSelfTestCommit -Root $r25b.Root -Message '25b: registro base'
  Remove-XpzPrePushSelfTestPath -Root $r25b.Root -RelPath $closureRel
  Set-XpzPrePushSelfTestFile -Root $r25b.Root -RelPath 'Notas/Registro.md' -Content "# Registro`nCONCLUSAO-SECRETA-RENOME  `n"
  [void](New-XpzPrePushSelfTestCommit -Root $r25b.Root -Message '25b: registro renomeado para nome fora do padrao')
  $o25b = Invoke-Orch -Root $r25b.Root -BaseRef $base25b
  Assert-True ($o25b.json.closureReview.detected -eq $true) "25b: closureReview.detected true esperado; obtido $($o25b.json.closureReview.detected)"
  Assert-True (@($o25b.json.closureReview.recordsInRange) -contains $closureRel) '25b: caminho de origem do renome deveria aparecer em recordsInRange.'
  Assert-True ($o25b.stdout -notmatch 'CONCLUSAO-SECRETA-RENOME') '25b: conteudo do registro renomeado nao pode vazar no JSON (G4 detail).'
  $o25bText = Invoke-Orch -Root $r25b.Root -BaseRef $base25b -AsText
  Assert-True ($o25bText.stdout -notmatch 'CONCLUSAO-SECRETA-RENOME') '25b: conteudo do registro renomeado nao pode vazar no -AsText.'

  # --- 25c: registro renomeado + XML do acervo com whitespace -> contexto do XML preservado; registro e arquivo nao XML do acervo seguem omitidos ---
  Set-XpzPrePushSelfTestFile -Root $r25b.Root -RelPath 'ObjetosDaKbEmXml/Procedure/Objeto.xml' -Content "<Object>`nCONTEXTO-DO-ACERVO `n</Object>`n"
  Set-XpzPrePushSelfTestFile -Root $r25b.Root -RelPath 'ObjetosDaKbEmXml/Nota.md' -Content "CONCLUSAO-SECRETA-RENOME `n"
  [void](New-XpzPrePushSelfTestCommit -Root $r25b.Root -Message '25c: acervo com whitespace')
  $o25c = Invoke-Orch -Root $r25b.Root -BaseRef $base25b
  $g4_25c = (@($o25c.json.gates | Where-Object { $_.id -eq 'G4' })[0])
  Assert-True ($g4_25c.message -match '^1 whitespace' -and $g4_25c.status -eq 'block') "25c: bloqueio por 1 achado fora do acervo esperado; obtido $($g4_25c.status) $($g4_25c.message)"
  Assert-True (@($g4_25c.detail | Where-Object { $_.message -match 'CONTEXTO-DO-ACERVO' }).Count -eq 1) '25c: contexto do XML do acervo deveria ser preservado.'
  Assert-True ($o25c.stdout -notmatch 'CONCLUSAO-SECRETA-RENOME') '25c: conteudo fora de XML do acervo nao pode vazar no JSON.'

  # --- 26: HEAD/BaseRef movido durante a execucao (stub do K8 move a ref) -> G0 unknown ---
  foreach ($drift26 in @('commit --allow-empty -q -m drift', 'branch -f base-movel HEAD')) {
    $r26 = New-OrchBase
    $stub26 = "param([switch]`$AsJson)`n[void](& git -C (Split-Path -Parent `$PSScriptRoot) $drift26 2>&1)`n'{`"estado_operacional_sugerido`":`"materializado_e_indice_validado`"}'`n"
    Set-XpzPrePushSelfTestFile -Root $r26.Root -RelPath 'scripts/Test-FixKbSetupAudit.ps1' -Content $stub26
    $r26Head = New-XpzPrePushSelfTestCommit -Root $r26.Root -Message '26: stub que move ref'
    & git -C $r26.Root branch base-movel $r26.Base 2>$null
    $o26 = Invoke-Orch -Root $r26.Root -BaseRef 'base-movel'
    $g0_26 = @($o26.json.gates | Where-Object { $_.id -eq 'G0' })
    Assert-True ($g0_26.Count -eq 1 -and $g0_26[0].status -eq 'unknown') "26: G0 unknown esperado com '$drift26'."
    Assert-True ($o26.json.pushReadiness -eq 'blocked' -and $o26.exit -eq 1) "26: blocked esperado com '$drift26'."
    Assert-True ($o26.json.headSha -eq $r26Head -and $o26.json.baseSha -eq $r26.Base) "26: hashes do inicio esperados com '$drift26'."
  }
  # --- 26b: intervalo vazio e HEAD movido durante a execucao -> contagem nao confiavel ---
  & git -C $r26.Root checkout -q --detach $r26Head 2>$null
  Set-XpzPrePushSelfTestFile -Root $r26.Root -RelPath 'scripts/Test-FixKbSetupAudit.ps1' -Content ($stub26.Replace($drift26, 'commit --allow-empty -q -m drift'))
  Set-XpzPrePushSelfTestFile -Root $r26.Root -RelPath $closureRel -Content "# Registro pendente`n"
  $o26b = Invoke-Orch -Root $r26.Root -BaseRef $r26Head
  Assert-True ($o26b.json.commitsAhead -eq 0 -and [string]$o26b.json.closureReview.nextStep -match 'nao e confiavel') "26b: nextStep de contagem nao confiavel esperado; obtido $($o26b.json.closureReview.nextStep)"
  Assert-True (@($o1.json.gates | Where-Object { $_.id -eq 'G0' }).Count -eq 0) '26: sem mudanca de ref, nao deve haver gate G0.'

  # --- 27: BaseRef movida so durante cada rev-list/diff e restaurada em seguida ---
  $r27 = New-OrchBase
  $r27New = New-XpzPrePushSelfTestCommit -Root $r27.Root -Message '27: base nova'
  & git -C $r27.Root branch base-aba $r27New 2>$null
  & git -C $r27.Root checkout -q --detach $r27.Base 2>$null
  [void](New-XpzPrePushSelfTestCommit -Root $r27.Root -Message '27: HEAD atras da base')
  $driverDir27 = Join-Path ([System.IO.Path]::GetTempPath()) ("xpz-prepush-aba-{0}" -f ([guid]::NewGuid().ToString('N')))
  $repos.Add($driverDir27)
  Set-XpzPrePushSelfTestFile -Root $driverDir27 -RelPath 'driver.ps1' -Content @'
param([string]$Engine, [string]$Repo, [string]$Old, [string]$New)
$global:abaGit = @(Get-Command git -CommandType Application)[0].Source
$global:abaRepo = $Repo; $global:abaOld = $Old; $global:abaNew = $New
function global:git {
  $move = "$args" -match ' (rev-list|diff) '
  if ($move) { & $global:abaGit -C $global:abaRepo branch -f base-aba $global:abaOld 2>$null | Out-Null }
  & $global:abaGit @args
  $code = $LASTEXITCODE
  if ($move) { & $global:abaGit -C $global:abaRepo branch -f base-aba $global:abaNew 2>$null | Out-Null }
  $global:LASTEXITCODE = $code
}
& $Engine -RepoRoot $Repo -BaseRef 'base-aba' -SkipFetch
exit $LASTEXITCODE
'@
  $o27 = Invoke-XpzSelfTestScript -ScriptPath (Join-Path $driverDir27 'driver.ps1') -ScriptArgs @('-Engine', $orch, '-Repo', $r27.Root, '-Old', $r27.Base, '-New', $r27New)
  Assert-True ($o27.json.baseSha -eq $r27New) "27: baseSha da base nova esperado; obtido $($o27.json.baseSha)"
  Assert-True ($o27.json.commitsBehind -eq 1) "27: commitsBehind=1 esperado pelo hash capturado; obtido $($o27.json.commitsBehind)"
  Assert-True ((@($o27.json.gates | Where-Object { $_.id -eq 'G1' })[0]).status -eq 'block') '27: G1 block esperado.'
  Assert-True ($o27.json.range -eq 'base-aba..HEAD') "27: range de saida deve continuar simbolico; obtido $($o27.json.range)"

  # --- 28: BaseRef ausente no inicio, criada so durante cada rev-list/diff ---
  $r28 = New-OrchBase
  [void](New-XpzPrePushSelfTestCommit -Root $r28.Root -Message '28: neutro')
  Set-XpzPrePushSelfTestFile -Root $driverDir27 -RelPath 'driver28.ps1' -Content @'
param([string]$Engine, [string]$Repo, [string]$Sha)
$global:bornGit = @(Get-Command git -CommandType Application)[0].Source
$global:bornRepo = $Repo; $global:bornSha = $Sha
function global:git {
  $move = "$args" -match ' (rev-list|diff) '
  if ($move) { & $global:bornGit -C $global:bornRepo branch -f base-nasce $global:bornSha 2>$null | Out-Null }
  & $global:bornGit @args
  $code = $LASTEXITCODE
  if ($move) { & $global:bornGit -C $global:bornRepo branch -D base-nasce 2>$null | Out-Null }
  $global:LASTEXITCODE = $code
}
& $Engine -RepoRoot $Repo -BaseRef 'base-nasce' -SkipFetch
exit $LASTEXITCODE
'@
  $o28 = Invoke-XpzSelfTestScript -ScriptPath (Join-Path $driverDir27 'driver28.ps1') -ScriptArgs @('-Engine', $orch, '-Repo', $r28.Root, '-Sha', $r28.Base)
  Assert-True ((@($o28.json.gates | Where-Object { $_.id -eq 'G1' })[0]).status -eq 'ok') '28: a fixture deveria fazer a ref resolver durante o G1.'
  Assert-True ($null -eq $o28.json.baseSha) "28: baseSha nulo esperado; obtido $($o28.json.baseSha)"
  Assert-True (@($o28.json.gates | Where-Object { $_.id -eq 'G0' -and $_.status -eq 'unknown' }).Count -eq 1) '28: G0 unknown esperado.'
  Assert-True ($o28.json.pushReadiness -eq 'blocked' -and $o28.exit -eq 1) "28: blocked esperado; obtido $($o28.json.pushReadiness)"

  'XPZ_KB_PREPUSH_PHASE1_SELFTEST_OK'
}
finally {
  foreach ($r in $repos) { Remove-Item -LiteralPath $r -Recurse -Force -ErrorAction SilentlyContinue }
}

exit 0
