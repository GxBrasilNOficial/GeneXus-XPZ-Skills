#requires -Version 7.4

<#
.SYNOPSIS
  Self-test de Invoke-XpzKbClosurePass.ps1 (caderno da primeira passada do fechamento
  de versão de pasta paralela de KB). Sentinela: XPZ_KB_CLOSURE_PASS_SELFTEST_OK.

.DESCRIPTION
  Monta repositórios Git de fixture e cobre:
    1. Ordem e barreira - código antes de documentos, pendências e planos no fim;
       registro de fechamento e renome dele nunca exibidos.
    2. Cobertura - toda linha alterada aparece em algum trecho, inclusive em Sub, arquivo
       novo, linha única e texto extraído maiores que um trecho; Sub, Event e corpo vêm inteiros.
    3. Record - recusa código faltante, estudo incompleto, estudo antes do último trecho e
       parecer com mudança aberta; Next repete até gravar; binário só extraído segue pendente.
    4. Três Status sem gravação param; a contagem zera com continue e com gravação.
    5. Parecer - gravado por partes, reapresentado só com o código igual; só registro
       alterado não o invalida; confronto e suspeitas ficam no caderno.
    6. Importação - só do trecho idêntico; as mudanças novas vêm antes e uma confirmação só, com
       justificativa, vale para todos; após o parecer, só com autorização.
    7. Alteração local em arquivo do delta e registro removido sem destino são avisados.
    8. Mudança dada como impossível só vira estudada percorrendo todos os trechos; estudo
       compartilhado não se perde quando a dona dele vira impossível ou é extraída de novo.
    9. Duas passadas abertas saem com Open -Replace; caderno ilegível é recusado com o caminho;
       o comando mostrado pelo Next traz os códigos entre aspas.
   10. Record devolve o trecho seguinte, igual ao do Next; nota vai por -Text; código estudado
       sem consulta fora do caderno é avisado e sai no parecer.
   11. Conteúdo repetido - cópia, versão nova e ZIP trazem o par e só a diferença; código e
       XML vêm inteiros; registro de fechamento nunca serve de par; par em ciclo é recusado;
       dentro de ZIP, registro sai só pelo nome.
   12. Planilha - lida pelo próprio caderno, inteira ou só com as células mudadas, com riscado
       marcado; texto trazido de fora e par que não é planilha são recusados.
   13. Comparação de binário que não reduz o texto é recusada; com -Text, é aceita.
   14. A confirmação e o Status do confronto entregam as seções do roteiro, e o próximo passo
       lembra que o texto do registro precisa de ok próprio.
   15. PDF - lido pelo próprio caderno, com o riscado marcado; escaneado manda perguntar ao
       responsável; o que ele não lê vem de fora, com aviso de que o riscado não aparece.
       Sem Python ou sem pdfplumber, a leitura não é testada e o self-test avisa.
   16. Versão sem registro - o verdict-final exige o caminho esperado, troca a pergunta e libera
       as decisões sem confronto; registro de outra versão não conta; dúvidas abertas voltam no
       verdict-final; dúvida em código sem caso real é avisada; se o código mudar durante as
       decisões, dá para reler o gravado e encerrar com a limitação, e o close pede o commit.
   17. Passada substituída durante as decisões - as anotações passam para a nova, mesmo com
       outra no meio, só aparecem depois da confirmação e saem da lista ao serem regravadas;
       a pergunta diz que o registro já foi consultado; passada encerrada não as repassa.
   18. Travas - verdict-final recusado sem percorrer todas as partes dos estudos; close recusado
       com dúvida do parecer sem resultado gravado, e aceito quando o código mudou.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'XpzKbPrePushSelfTestSupport.ps1')

$engine = Join-Path $PSScriptRoot 'Invoke-XpzKbClosurePass.ps1'
$repos = [System.Collections.Generic.List[string]]::new()
$recordPattern = '(?i)^Revisoes/Revisao-Fechamento-[^/]+-Perguntas-e-Respostas\.md$'
$recordRel = 'Revisoes/Revisao-Fechamento-9999-Perguntas-e-Respostas.md'
$oldRecordRel = 'Revisoes/Revisao-Fechamento-9998-Perguntas-e-Respostas.md'
$question = 'Posso agora consultar o registro anterior e confrontar as decisões com esta primeira passada?'
$seenRecordQuestion = 'O registro desta versão já foi consultado na passada anterior. Posso agora retomar as decisões dela e confrontá-las com este parecer?'
$noRecordQuestion = 'Não há registro anterior desta versão. Posso seguir para as decisões desta primeira passada e, no fim, propor o texto do registro?'

function Assert-True {
  param([bool]$Cond, [string]$Message)
  if (-not $Cond) { throw "FALHA: $Message" }
}
function Invoke-Pass {
  param([string]$Root, [string]$Command, [string[]]$Rest = @())
  $r = Invoke-XpzSelfTestScript -ScriptPath $engine -ScriptArgs (@($Command, '-RepoRoot', $Root) + $Rest)
  # Record seguido de trecho: o JSON é a primeira linha.
  if ($null -eq $r.json -and $r.stdout.StartsWith('{')) { $r.json = $r.stdout.Split("`n")[0] | ConvertFrom-Json }
  return $r
}
function Assert-Refused {
  param($Result, [string]$Pattern, [string]$Message)
  Assert-True ($Result.exit -eq 1 -and $null -ne $Result.json -and $Result.json.status -eq 'refused' -and $Result.json.reason -match $Pattern) "$Message; obtido exit=$($Result.exit) $($Result.stdout)"
}
function Write-Input {
  # Entradas do Record ficam em Temp/, ignorada pelo Git na fixture.
  param([string]$Root, [string]$Name, [string]$Content)
  Set-XpzPrePushSelfTestFile -Root $Root -RelPath "Temp/$Name" -Content $Content
  return (Join-Path $Root "Temp/$Name")
}
function Write-Phase1 {
  param([string]$Root, [string]$BaseRef)
  $j = [ordered]@{
    baseRef = $BaseRef
    baseSha = ([string](& git -C $Root rev-parse $BaseRef)).Trim()
    headSha = ([string](& git -C $Root rev-parse HEAD)).Trim()
    gates = @(@{ id = 'G4'; detail = 'DETALHE-DE-GATE' })
    closureReview = @{ recordPattern = $recordPattern; recordsInRange = @() }
  }
  return Write-Input $Root 'fase1.json' ($j | ConvertTo-Json -Depth 5)
}
function Read-Piece {
  param([string]$Stdout)
  $h = [regex]::Match($Stdout, 'mudança (M\d+) de (\d+) \| trecho (\d+) de (\d+)')
  Assert-True $h.Success "cabeçalho de trecho esperado; obtido: $Stdout"
  $codes = @([regex]::Matches($Stdout, '(?m)^\[CÓDIGO \d: ([0-9a-f]{4})\]') | ForEach-Object { $_.Groups[1].Value })
  Assert-True ($codes.Count -eq 3) 'três códigos esperados no trecho.'
  return [pscustomobject]@{
    id = $h.Groups[1].Value; part = $h.Groups[3].Value; parts = $h.Groups[4].Value; codes = $codes
    path = [regex]::Match($Stdout, '(?m)^arquivo: (.+?) \[').Groups[1].Value
    unit = [regex]::Match($Stdout, '(?m)^unidade: (.+?)\r?$').Groups[1].Value
    text = $Stdout
  }
}
function Write-StruckPdf {
  # PDF mínimo de uma página; o traço passa sobre $Middle quando $Strike.
  param([string]$Path, [string]$Middle, [bool]$Strike)
  $ops = [System.Collections.Generic.List[string]]::new()
  if ($Middle) {
    foreach ($n in 1..40) { $ops.Add("BT /F1 10 Tf 50 $(800 - 15 * $n) Td (Art. $n $(if ($n -eq 2) { "$Middle em vigor" } else { 'texto oficial' })) Tj ET") }
    # Sublinhado em "Art. 3": abaixo da linha de base, não é riscado.
    # Uma anotação só risca o fim de "Art. 7" e o começo de "Art. 8".
    # Courier 10: cada letra ocupa 6 pontos; "Art. 2 " tem 7 letras.
    if ($Strike) { $ops.Add("$(50 + 7 * 6) 772.5 $($Middle.Length * 6) 0.5 re f"); $ops.Add("50 753.5 36 0.5 re f") }
  }
  $stream = $ops -join "`n"
  $objects = @(
    '<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [3 0 R] /Count 1 >>'
    ('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >>' + $(if ($Strike) { ' /Annots [<< /Type /Annot /Subtype /StrikeOut /Rect [50 723 86 735] >> << /Type /Annot /Subtype /StrikeOut /Rect [50 677 170 705] /QuadPoints [92 705 170 705 92 693 170 693 50 690 86 690 50 678 86 678] >> << /Type /Annot /Subtype /Link /Rect [0 0 9 9] /Contents <FEFF006> >> << /Type /Annot /Subtype /Link /Rect [0 0 9 9] /A << /S /URI /URI <FFFE69> >> >>]' }) + ' >>')
    "<< /Length $($stream.Length) >>`nstream`n$stream`nendstream", '<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>')
  $body = "%PDF-1.4`n"; $offsets = @()
  for ($i = 0; $i -lt $objects.Count; $i++) { $offsets += $body.Length; $body += "$($i + 1) 0 obj`n$($objects[$i])`nendobj`n" }
  $at = $body.Length
  $body += "xref`n0 6`n0000000000 65535 f `n" + (($offsets | ForEach-Object { '{0:d10} 00000 n ' -f $_ }) -join "`n") + "`ntrailer << /Size 6 /Root 1 0 R >>`nstartxref`n$at`n%%EOF`n"
  [System.IO.File]::WriteAllBytes($Path, [System.Text.Encoding]::ASCII.GetBytes($body))
}
# O mesmo Python que o caderno usa; sem ele, só a leitura de PDF fica sem teste.
. (Join-Path $PSScriptRoot 'GeneXusPythonPrerequisite.ps1')
$python = Get-GeneXusPythonExecutable
$hasPdfReader = $false
if ($null -ne $python) { & $python.Source -c 'import pdfplumber' 2>$null; $hasPdfReader = $LASTEXITCODE -eq 0 }

function Write-Workbook {
  # Planilha mínima: linhas de texto; um valor que começa com ~ sai riscado.
  param([string]$Path, [string]$Sheet, [object[]]$Rows)
  $main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'; $rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
  $n = 0
  $data = -join @(foreach ($row in $Rows) {
      $n++; $c = 0
      "<row r=`"$n`">"
      foreach ($v in $row) { $letter = [char](65 + $c); $c++; "<c r=`"$letter$n`" t=`"inlineStr`"><is>$(if ($v.StartsWith('~')) { "<r><rPr><strike/></rPr><t>$($v.Substring(1))</t></r>" } else { "<t>$v</t>" })</is></c>" }
      '</row>'
    })
  $zip = [System.IO.Compression.ZipFile]::Open($Path, 'Create')
  try {
    foreach ($part in @(
        @('xl/workbook.xml', "<workbook xmlns=`"$main`" xmlns:r=`"$rel`"><sheets><sheet name=`"$Sheet`" sheetId=`"1`" r:id=`"rId1`"/></sheets></workbook>"),
        @('xl/_rels/workbook.xml.rels', '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>'),
        @('xl/worksheets/sheet1.xml', "<worksheet xmlns=`"$main`"><sheetData>$data</sheetData></worksheet>"))) {
      $writer = [System.IO.StreamWriter]::new($zip.CreateEntry($part[0]).Open())
      try { $writer.Write($part[1]) } finally { $writer.Dispose() }
    }
  } finally { $zip.Dispose() }
}
function Write-Zip {
  param([string]$Path, [System.Collections.IDictionary]$Entries)
  Remove-Item -LiteralPath $Path -ErrorAction SilentlyContinue
  $zip = [System.IO.Compression.ZipFile]::Open($Path, 'Create')
  try {
    foreach ($name in $Entries.Keys) {
      $writer = [System.IO.StreamWriter]::new($zip.CreateEntry($name).Open())
      try { $writer.Write($Entries[$name]) } finally { $writer.Dispose() }
    }
  } finally { $zip.Dispose() }
}
function Read-AllStudies {
  # Percorre a visão de estudos inteira, como o verdict-final exige.
  param([string]$Root)
  for ($n = 1; $n -le 50; $n++) {
    $r = Invoke-Pass $Root 'Next' @('-View', 'studies', '-Part', "$n")
    Assert-True ($r.exit -eq 0) "parte $n dos estudos deveria sair: $($r.stdout)"
    if ($r.stdout -notmatch '(?m)^=== continua: ') { return $n }
  }
  throw 'FALHA: a visão de estudos não terminou.'
}
function New-Study {
  param([string]$Root, [string]$What = 'mudou', [string]$Consulted = '["busca por chamadores: nada encontrado"]')
  return Write-Input $Root 'estudo.json' "{`"whatChanged`":`"$What`",`"why`":`"motivo`",`"whoIsAffected`":`"ninguém`",`"whatCouldBreak`":`"nada`",`"consulted`":$Consulted}"
}
function Complete-Piece {
  # Grava o trecho corrente: notas, ou estudo no último.
  param([string]$Root, $Piece, [string]$StudyPath)
  $common = @('-Id', $Piece.id, '-Part', $Piece.part, '-Codes', ($Piece.codes -join ','))
  if ($Piece.part -ne $Piece.parts) { $r = Invoke-Pass $Root 'Record' (@('-Kind', 'notes', '-InputPath', (Write-Input $Root 'nota.md' "nota do trecho $($Piece.part)")) + $common) }
  else { $r = Invoke-Pass $Root 'Record' (@('-Kind', 'study', '-InputPath', $StudyPath) + $common) }
  Assert-True ($r.exit -eq 0) "gravação de $($Piece.id)/$($Piece.part) falhou: $($r.stdout)"
  return $r
}
function Join-Segments {
  # Tira a moldura dos trechos e reúne as linhas divididas (marca '>>').
  param([string]$Value)
  $plain = [regex]::Replace($Value, '(?m)^(=== |arquivo: |unidade: |notas dos trechos|gravar: |campos do estudo: |se for versão nova|\[CÓDIGO ).*\r?\n?', '')
  return [regex]::Replace($plain, '(\r?\n)+.{5}>> ', '')
}

try {
  # ---------- Fixture principal ----------
  $root = New-XpzPrePushSelfTestRepo -Slug 'closure'; $repos.Add($root)
  $code = 'c44bd5ff-f918-415b-98e6-aca44fed84fa'
  $longSub = (1..500 | ForEach-Object { "    // linha estavel $_ da rotina longa" }) -join "`r`n"
  $longSubNew = (1..500 | ForEach-Object { if ($_ % 100 -eq 0) { "    // LINHA-NOVA-$_ da rotina longa" } else { "    // linha estavel $_ da rotina longa" } }) -join "`r`n"
  $template = "<Object lastUpdate=`"{0}`" name=`"Painel`">`r`n  <Part type=`"d24a58ad`">`r`n    <Source><![CDATA[<GxMultiForm {1}/>]]></Source>`r`n  </Part>`r`n  <Part type=`"$code`">`r`n    <Source><![CDATA[Event Start`r`n    &A = {2}`r`n    // fim do Start`r`nEndEvent`r`n`r`nSub 'Intocada'`r`n    &I = 1`r`nEndsub`r`n`r`nSub 'Longa'`r`n{3}`r`nEndSub`r`n]]></Source>`r`n  </Part>`r`n  <Part type=`"528d1c06`">`r`n    <Source><![CDATA[for each`r`n    // corpo distante`r`n    {4}`r`nendfor`r`n]]></Source>`r`n  </Part>`r`n</Object>`r`n"
  $layoutOld = 'x' * 14000
  $layoutNew = ('x' * 9000) + 'LAYOUT-NOVO' + ('x' * 5000)
  Set-XpzPrePushSelfTestFile $root '.gitignore' "Temp/`n"
  Set-XpzPrePushSelfTestFile $root 'ObjetosDaKbEmXml/WebPanel/Painel Ação.xml' ($template -f '2026-01-01', $layoutOld, '1', $longSub, 'CORPO-VELHO')
  Set-XpzPrePushSelfTestFile $root 'ObjetosDaKbEmXml/Procedure/Removida.xml' "<Object>`nREMOVIDA-1`n</Object>`n"
  Set-XpzPrePushSelfTestFile $root 'APENDENCIAS.md' "base`n"
  Set-XpzPrePushSelfTestFile $root $oldRecordRel (((1..20 | ForEach-Object { "SEGREDO-ANTIGO $_" }) -join "`n") + "`n")
  [System.IO.File]::WriteAllBytes((Join-Path $root 'planilha.xlsx'), [byte[]](1, 0, 2))
  $base = New-XpzPrePushSelfTestCommit -Root $root -Message 'base'
  & git -C $root branch base-ref $base

  Set-XpzPrePushSelfTestFile $root 'ObjetosDaKbEmXml/WebPanel/Painel Ação.xml' ($template -f '2026-02-02', $layoutNew, '22222', $longSubNew, 'CORPO-NOVO')
  Remove-XpzPrePushSelfTestPath $root 'ObjetosDaKbEmXml/Procedure/Removida.xml'
  Set-XpzPrePushSelfTestFile $root 'ObjetosDaKbEmXml/Procedure/Nova.xml' (((1..500 | ForEach-Object { "<Linha>NOVA-$_-</Linha>" }) -join "`n") + "`n")
  Set-XpzPrePushSelfTestFile $root 'APENDENCIAS.md' "base`nPENDENCIA-1`n"
  Set-XpzPrePushSelfTestFile $root 'Guia.md' "GUIA-1`n"
  [System.IO.File]::WriteAllBytes((Join-Path $root 'planilha.xlsx'), [byte[]](1, 0, 3))
  Set-XpzPrePushSelfTestFile $root $recordRel "SEGREDO-NOVO`n"
  Remove-XpzPrePushSelfTestPath $root $oldRecordRel
  Set-XpzPrePushSelfTestFile $root 'Notas/Anotacoes.md' (((1..21 | ForEach-Object { "SEGREDO-ANTIGO $_" }) -join "`n") + "`n")
  $head = New-XpzPrePushSelfTestCommit -Root $root -Message 'delta'

  # ---------- Sem passada, Open e aviso de alteração local ----------
  $s0 = Invoke-Pass $root 'Status'
  Assert-True ($s0.json.openPass -eq $false -and $s0.json.nextStep -match 'Fase 1') 'Status sem passada deveria mandar rodar a Fase 1.'
  Assert-Refused (Invoke-Pass $root 'Next') 'nenhuma passada aberta' 'Next sem passada'
  Add-Content -LiteralPath (Join-Path $root 'Guia.md') -Value 'local'
  $o = Invoke-Pass $root 'Open' @('-Phase1JsonPath', (Write-Phase1 $root 'base-ref'))
  Assert-True ($o.exit -eq 0) "Open deveria funcionar: $($o.stdout)"
  Assert-True (($o.json.warnings -join ' ') -match 'alteração local: Guia\.md') 'Open deveria avisar alteração local em arquivo do delta.'
  Assert-True (@($o.json.recordsByNameOnly) -contains 'Notas/Anotacoes.md' -and @($o.json.recordsByNameOnly) -contains $recordRel) 'renome do registro deveria entrar só pelo nome.'
  Assert-True ($o.json.binariesWithoutText -eq 1) 'um binário sem texto esperado.'
  & git -C $root checkout -q -- Guia.md
  Assert-Refused (Invoke-Pass $root 'Open' @('-Phase1JsonPath', (Write-Phase1 $root 'base-ref'))) 'já existe passada aberta' 'segunda passada sem -Replace'
  $passDir = Join-Path $root "Temp/xpz-pre-push/fechamento/$($o.json.passId)"
  Assert-True ([System.IO.File]::ReadAllText((Join-Path $passDir 'caderno.json')) -notmatch 'DETALHE-DE-GATE') 'detalhe de gate não pode entrar no caderno.'

  # ---------- Next repete; Record recusa ----------
  $n1 = Invoke-Pass $root 'Next'
  $n1b = Invoke-Pass $root 'Next'
  Assert-True ($n1.stdout -eq $n1b.stdout) 'Next sem gravação deveria devolver o mesmo trecho.'
  $p = Read-Piece $n1.stdout
  $study = New-Study $root
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-part', '-InputPath', $study)) 'sem estudo' 'parecer com mudança aberta'
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-final')) 'sem estudo' 'conclusão do parecer com mudança aberta'

  # ---------- Percurso completo ----------
  $seen = [System.Collections.Generic.List[object]]::new()
  $testedLong = $false; $testedIncomplete = $false; $testedBinary = $false; $subText = ''
  for ($guard = 0; $guard -lt 200; $guard++) {
    $n = Invoke-Pass $root 'Next'
    if ($n.stdout -match 'todas as mudanças têm estudo') {
      Assert-True ($n.stdout -match 'memória com decisões da versão em revisão, declarar no parecer') 'ao fechar o parecer, o próximo passo deveria lembrar da memória carregada.'
      break
    }
    $p = Read-Piece $n.stdout
    Assert-True ($n.stdout.Length -lt 16000) "trecho grande demais: $($n.stdout.Length)"
    if ($p.path -eq 'planilha.xlsx' -and -not $testedBinary) {
      $testedBinary = $true
      Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'study', '-Id', $p.id, '-Part', '1', '-Codes', ($p.codes -join ','), '-InputPath', $study)) 'sem texto extraído' 'estudo de binário sem extração'
      $new = Write-Input $root 'novo.txt' ((1..500 | ForEach-Object { "EXTRAIDA-$_- celula" }) -join "`n")
      Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new)) 'OldInputPath' 'binário modificado sem versão anterior'
      $pairArgs = @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new, '-OldInputPath', (Write-Input $root 'velho.txt' 'ANTERIOR-1'))
      Assert-Refused (Invoke-Pass $root 'Record' $pairArgs) 'não reduz o texto' 'comparação sem proveito deveria ser recusada, não entregue inteira'
      $x = Invoke-Pass $root 'Record' ($pairArgs + @('-Text', 'documentos muito diferentes'))
      Assert-True ($x.exit -eq 0 -and $x.json.changes.pending -gt 0) 'extração deveria ser aceita.'
      $again = Read-Piece (Invoke-Pass $root 'Next').stdout
      Assert-True ($again.id -eq $p.id -and [int]$again.parts -gt 1) 'binário só extraído deveria continuar pendente, agora em trechos.'
      continue
    }
    $seen.Add($p)
    $ok = @('-Id', $p.id, '-Part', $p.part, '-InputPath', $study)
    if ($seen.Count -eq 1) {
      foreach ($bad in @("$($p.codes[0]),$($p.codes[1])", "$($p.codes[0]),$($p.codes[2])", "$($p.codes[1]),$($p.codes[2])", 'zzzz,zzzz,zzzz')) {
        Assert-Refused (Invoke-Pass $root 'Record' (@('-Kind', $(if ($p.part -eq $p.parts) { 'study' } else { 'notes' }), '-Codes', $bad) + $ok)) 'códigos não conferem' "código faltante ($bad)"
      }
    }
    if (-not $testedLong -and $p.parts -ne '1') {
      $testedLong = $true
      Assert-Refused (Invoke-Pass $root 'Record' (@('-Kind', 'study', '-Codes', ($p.codes -join ',')) + $ok)) 'gravar notas neste' 'estudo antes do último trecho'
    }
    if (-not $testedIncomplete -and $p.part -eq $p.parts) {
      $testedIncomplete = $true
      $half = Write-Input $root 'meio.json' '{"whatChanged":"x","why":" ","whoIsAffected":"y","whatCouldBreak":"z"}'
      Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'study', '-Id', $p.id, '-Part', $p.part, '-Codes', ($p.codes -join ','), '-InputPath', $half)) 'falta: why, consulted' 'estudo incompleto'
    }
    if ($p.unit -match "Sub 'Longa'") { $subText += $n.stdout }
    [void](Complete-Piece $root $p $study)
  }
  $all = Join-Segments (@($seen | ForEach-Object { $_.text }) -join "`n")
  Assert-True ($all -notmatch 'SEGREDO') 'conteúdo de registro de fechamento, ou de renome dele, não pode aparecer.'
  $units = @($seen | Where-Object { $_.path -like '*Painel*' } | ForEach-Object { $_.unit } | Select-Object -Unique)
  Assert-True (@($units | Where-Object { $_ -match '^Event Start ' }).Count -eq 1 -and @($units | Where-Object { $_ -match "^Sub 'Longa' " }).Count -eq 1 -and @($units | Where-Object { $_ -match '^corpo ' }).Count -eq 1 -and $units -contains 'restante do arquivo') "unidades inesperadas: $($units -join ' / ')"
  Assert-True (@($units | Where-Object { $_ -match 'Intocada' }).Count -eq 0) 'Sub não alterada não é mudança.'
  foreach ($k in 1..500) { Assert-True ($subText -match "(estavel|NOVA-)\s?$k da rotina") "Sub maior que um trecho deveria vir inteira; faltou a linha $k." }
  Assert-True ($all -match 'corpo distante' -and $all -match 'fim do Start') 'corpo e Event deveriam vir inteiros, com as linhas não alteradas.'
  foreach ($token in @('&A = 1', '&A = 22222', 'CORPO-VELHO', 'CORPO-NOVO', 'lastUpdate="2026-01-01"', 'lastUpdate="2026-02-02"', 'REMOVIDA-1', 'PENDENCIA-1', 'GUIA-1', 'ANTERIOR-1', "<GxMultiForm $layoutOld/>", "<GxMultiForm $layoutNew/>")) {
    Assert-True ($all.Contains($token)) "linha alterada ausente dos trechos: $($token.Substring(0, [Math]::Min(40, $token.Length)))"
  }
  foreach ($k in 1..5) { Assert-True ($all.Contains("LINHA-NOVA-$($k * 100) ")) "linha nova $k da Sub ausente." }
  foreach ($k in 1..500) { Assert-True ($all.Contains("NOVA-$k-<")) "linha $k do arquivo novo ausente." }
  foreach ($k in 1..500) { Assert-True ($all.Contains("EXTRAIDA-$k-")) "linha $k do texto extraído ausente." }
  $order = @($seen | ForEach-Object { $_.path } | Select-Object -Unique)
  Assert-True (($order[-3..-1] -join '|') -eq 'planilha.xlsx|Guia.md|APENDENCIAS.md') "código antes de documentos e pendências no fim; obtido $($order -join '|')"
  Assert-True ($testedLong -and $testedIncomplete -and $testedBinary) 'a fixture deveria exercitar trecho longo, estudo incompleto e binário.'

  # ---------- Mesmo estudo ----------
  $re = Read-Piece (Invoke-Pass $root 'Next' @('-Id', 'M001')).stdout
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'study', '-Id', 'M001', '-Part', '1', '-Codes', ($re.codes -join ','), '-SameAs', 'M001')) 'outra mudança' '-SameAs da própria mudança'
  $same = Invoke-Pass $root 'Record' @('-Kind', 'study', '-Id', 'M001', '-Part', '1', '-Codes', ($re.codes -join ','), '-SameAs', 'M002')
  Assert-True ($same.exit -eq 0) "-SameAs deveria ser aceito: $($same.stdout)"
  Assert-True ((Invoke-Pass $root 'Next' @('-View', 'studies')).stdout -match 'mesmo estudo: M001') 'a visão de estudos deveria agrupar o mesmo estudo.'

  # ---------- Três Status sem gravação ----------
  Assert-True (-not (Invoke-Pass $root 'Status').json.stop) 'primeiro Status não para.'
  Assert-True (-not (Invoke-Pass $root 'Status').json.stop) 'segundo Status não para.'
  $s3 = Invoke-Pass $root 'Status'
  Assert-True ($s3.json.stop -and $s3.json.nextStep -match '^parar') 'terceiro Status sem gravação deveria parar.'
  Assert-True ((Invoke-Pass $root 'Status').json.stop) 'sem resposta do responsável, continua parado.'
  [void](Invoke-Pass $root 'Record' @('-Kind', 'continue', '-Text', 'pode continuar'))
  Assert-True (-not (Invoke-Pass $root 'Status').json.stop) 'continue deveria zerar a contagem.'
  [void](Invoke-Pass $root 'Status')
  # Estudo longo: a visão de estudos passa de uma parte, e só a primeira já foi entregue.
  $long = Invoke-Pass $root 'Record' @('-Kind', 'study', '-Id', 'M001', '-Part', '1', '-Codes', ($re.codes -join ','), '-InputPath', (New-Study $root ('LONGO ' * 1500)))
  Assert-True ($long.exit -eq 0 -and $long.json.changes.pending -eq 0) "regravar o estudo não deveria reabrir a mudança: $($long.stdout)"
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-final')) 'nenhuma parte' 'parecer sem partes'
  $v1 = Invoke-Pass $root 'Record' @('-Kind', 'verdict-part', '-Text', 'Cruzamentos', '-InputPath', (Write-Input $root 'parte.md' 'PARTE-UM do parecer'))
  Assert-True ($v1.exit -eq 0) "parte do parecer deveria ser aceita: $($v1.stdout)"
  $s4 = (Invoke-Pass $root 'Status').json
  Assert-True (-not $s4.stop -and $s4.statusWithoutRecord -eq 1 -and $s4.verdictParts -eq 1) 'gravação nova deveria zerar a contagem e a parte constar no Status.'

  # ---------- Parecer, reapresentação e confronto ----------
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'confront')) 'não foi concluído' 'confronto antes do parecer'
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel)) 'falta percorrer a\(s\) parte\(s\) 2' 'parecer com só a parte 1 dos estudos entregue'
  Assert-True ($v1.json.nextStep -match 'falta\(m\) a\(s\) parte\(s\) 2') "o próximo passo deveria dizer as partes que faltam: $($v1.json.nextStep)"
  Assert-True ((Read-AllStudies $root) -gt 1) 'a fixture deveria ter estudos em mais de uma parte.'
  Assert-True ((Invoke-Pass $root 'Status').json.nextStep -match 'estudos já percorridos') 'com tudo lido, o Status não deveria mandar percorrer de novo.'
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-final')) 'exige -RecordName' 'parecer sem o caminho do registro'
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-final', '-RecordName', '../fora.md')) 'inválido' 'registro fora da raiz'
  $vf = Invoke-Pass $root 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel)
  Assert-True ($vf.exit -eq 0 -and $vf.json.expectedRecord.exists -and @($vf.json.openDoubts).Count -eq 0) "parecer deveria ser concluído: $($vf.stdout)"
  $s5 = Invoke-Pass $root 'Status'
  Assert-True ($s5.json.verdictComplete -and $s5.json.nextStep -match '^reapresentar') 'com parecer pronto, Status manda reapresentar.'
  $v = (Invoke-Pass $root 'Next' @('-View', 'verdict')).stdout
  Assert-True ($v.Contains('PARTE-UM') -and $v.Contains($question) -and -not $v.Contains($noRecordQuestion) -and $v -match 'pode continuar') 'parecer reapresentado com partes, continuação e pergunta literal.'

  Set-XpzPrePushSelfTestFile $root $recordRel "SEGREDO-NOVO`nmais`n"
  $headRecord = New-XpzPrePushSelfTestCommit -Root $root -Message 'só registro'
  $s6 = (Invoke-Pass $root 'Status').json
  Assert-True ($s6.version -eq 'recordsOnly' -and $s6.nextStep -match '^reapresentar') "só registro alterado não invalida o parecer; obtido $($s6.version)"

  Set-XpzPrePushSelfTestFile $root 'Guia.md' "GUIA-1`nGUIA-2`n"
  [void](New-XpzPrePushSelfTestCommit -Root $root -Message 'código mudou')
  $s7 = (Invoke-Pass $root 'Status').json
  Assert-True ($s7.version -eq 'codeChanged' -and $s7.nextStep -notmatch 'reapresentar o parecer gravado' -and $s7.nextStep -match 'ImportAuthorized') 'código mudado não reapresenta o parecer e pede autorização para importar.'
  Assert-Refused (Invoke-Pass $root 'Next' @('-View', 'verdict')) 'código mudou' 'parecer com código mudado'
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'confront')) 'código mudou' 'confronto com código mudado'

  # ---------- Importação só do trecho idêntico ----------
  $p1b = Write-Phase1 $root 'base-ref'
  Assert-Refused (Invoke-Pass $root 'Open' @('-Phase1JsonPath', $p1b, '-Replace', '-ImportFrom', $o.json.passId)) 'autorização' 'importação após o parecer sem autorização'
  $o2 = Invoke-Pass $root 'Open' @('-Phase1JsonPath', $p1b, '-Replace', '-ImportFrom', $o.json.passId, '-ImportAuthorized')
  Assert-True ($o2.exit -eq 0 -and $o2.json.importedToConfirm -eq $o2.json.changes - 1) "só a mudança de Guia.md deveria ficar sem estudo: $($o2.stdout)"
  Assert-True ($o2.json.binariesWithoutText -eq 0) 'extração de binário idêntico deveria ser aproveitada.'
  $studiedNew = @()
  for ($guard = 0; $guard -lt 50; $guard++) {
    $n = Invoke-Pass $root 'Next'
    if ($n.stdout -match 'todas as mudanças têm estudo') { break }
    if ($n.stdout -match 'estudos aproveitados a conferir') {
      Assert-True ($n.stdout -match '- Guia\.md \[[AM]\]: nesta passada, M\d+' -and $n.stdout -notmatch 'SEGREDO' -and $n.stdout -notmatch [regex]::Escape("- $recordRel [")) "a lista deveria trazer o arquivo mudado e não o registro: $($n.stdout)"
      $one = [regex]::Match($n.stdout, '(?s)Estudos a confirmar:.*?- (M\d+) ').Groups[1].Value
      Assert-True ((Invoke-Pass $root 'Next' @('-View', 'studies', '-Id', $one)).stdout -match '(?s)aproveitado, a conferir.*O que mudou:') 'o estudo aproveitado deveria poder ser visto antes de confirmar.'
      Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'confirm-study', '-Id', $one, '-Text', 'x')) 'sem -Id' 'confirmação individual'
      Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'confirm-study')) 'exige -Text' 'confirmação sem justificativa'
      $r = Invoke-Pass $root 'Record' @('-Kind', 'confirm-study', '-Text', 'SÓ O GUIA MUDOU')
      Assert-True ($r.exit -eq 0 -and $r.json.changes.pending -eq 0) "uma confirmação deveria bastar: $($r.stdout)"
    } else { $p = Read-Piece $n.stdout
      Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'confirm-study', '-Text', 'x')) 'nova\(s\) a estudar' 'confirmação antes da mudança nova'; $studiedNew += $p.path; [void](Complete-Piece $root $p (New-Study $root 'guia' '[]')) }
  }
  Assert-True (($studiedNew -join '|') -eq 'Guia.md') "só Guia.md deveria exigir estudo novo; obtido $($studiedNew -join '|')"

  [void](Invoke-Pass $root 'Record' @('-Kind', 'verdict-part', '-InputPath', (Write-Input $root 'parte.md' 'SEGUNDO PARECER')))
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel)) 'falta percorrer' 'passada nova sem reler os estudos'
  [void](Read-AllStudies $root)
  [void](Invoke-Pass $root 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel))
  $v2 = (Invoke-Pass $root 'Next' @('-View', 'verdict')).stdout
  Assert-True ($v2 -match 'Conferência: SÓ O GUIA MUDOU') 'a justificativa da conferência deveria sair no parecer.'
  Assert-True ($v2 -match 'sem consulta externa:' -and $v2 -match '(?m)^  - M\d+ Guia\.md') 'mudança sem consulta externa deveria constar no parecer.'
  Assert-Refused (Invoke-Pass $root 'Record' @('-Kind', 'suspicion', '-Text', 's1', '-InputPath', $study)) 'não foi confirmado' 'suspeita antes da confirmação'
  $cf = Invoke-Pass $root 'Record' @('-Kind', 'confront', '-Text', 'sim')
  Assert-True ($cf.json.nextStep -match 'reproduzidas abaixo' -and $cf.stdout -match '(?m)^## Confrontar com o registro anterior' -and $cf.stdout -match 'Registrar e encerrar\.' -and $cf.stdout -match '(?m)^## Registrar as decisões' -and $cf.stdout -match 'Correções, limpeza da Fase 2a' -and $cf.stdout -notmatch '(?m)^## (?!Confrontar|Registrar)') 'a confirmação deveria entregar só as seções do confronto e do registro.'
  Assert-True ([System.Text.Encoding]::UTF8.GetByteCount($cf.stdout) -lt 9900) 'a entrega das seções deveria caber na saída das ferramentas.'
  [void](Invoke-Pass $root 'Record' @('-Kind', 'suspicion', '-Text', 'rodada 1: assunto', '-InputPath', (Write-Input $root 'sus.md' 'respondida')))
  # Regravar com o mesmo -Text substitui: é assim que a resposta do responsável entra na dúvida.
  [void](Invoke-Pass $root 'Record' @('-Kind', 'suspicion', '-Text', 'rodada 1: assunto', '-InputPath', (Write-Input $root 'sus.md' 'RESPOSTA DO RESPONSÁVEL')))
  $sv = (Invoke-Pass $root 'Next' @('-View', 'suspicions')).stdout
  Assert-True ($sv -match 'RESPOSTA DO RESPONSÁVEL' -and $sv -notmatch 'respondida') 'a dúvida regravada deveria substituir a anterior.'
  $s8out = Invoke-Pass $root 'Status'; $s8 = $s8out.json
  Assert-True ($s8out.stdout -match '(?m)^## Confrontar com o registro anterior' -and $s8out.stdout -match '(?m)^## Registrar as decisões') 'Status com o confronto em andamento deveria entregar as seções.'
  Assert-True ($s8.confrontConfirmed -and $s8.suspicionsRecorded -eq 1 -and $s8.nextStep -match 'seguir o confronto' -and $s8.nextStep -match 'uma pergunta por vez' -and $s8.nextStep -match 'já está em andamento' -and $s8.nextStep -notmatch 'antes de abrir o registro' -and $s8.nextStep -match 'mostrar antes o texto proposto') 'confirmação e suspeita deveriam ficar no caderno.'
  Assert-True ((Invoke-Pass $root 'Record' @('-Kind', 'close', '-Text', 'confronto concluído')).exit -eq 0) 'encerramento deveria ser aceito.'
  Assert-True (-not (Invoke-Pass $root 'Status').json.openPass) 'depois do encerramento, nenhuma passada aberta.'

  # ---------- Registro removido sem destino identificado ----------
  $r2 = New-XpzPrePushSelfTestRepo -Slug 'closure2'; $repos.Add($r2)
  Set-XpzPrePushSelfTestFile $r2 '.gitignore' "Temp/`n"
  Set-XpzPrePushSelfTestFile $r2 $recordRel "SEGREDO`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r2 -Message 'base')
  & git -C $r2 branch base-ref
  Remove-XpzPrePushSelfTestPath $r2 $recordRel
  Set-XpzPrePushSelfTestFile $r2 'Outro.md' "texto SEGREDO bem diferente`ne maior`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r2 -Message 'removido')
  $p2 = Write-Phase1 $r2 'base-ref'
  $o3 = Invoke-Pass $r2 'Open' @('-Phase1JsonPath', $p2)
  Assert-True (($o3.json.warnings -join ' ') -match 'só pelo nome.*Outro\.md') "destino duvidoso deveria ser perguntado pelo nome: $($o3.stdout)"
  $o4 = Invoke-Pass $r2 'Open' @('-Phase1JsonPath', $p2, '-Replace', '-RecordName', 'Outro.md')
  Assert-True ($o4.json.changes -eq 0 -and @($o4.json.recordsByNameOnly) -contains 'Outro.md') 'registro apontado pelo responsável deveria entrar só pelo nome.'

  # ---------- Duas passadas abertas e caderno ilegível ----------
  $nbPath = Join-Path $r2 "Temp/xpz-pre-push/fechamento/$($o3.json.passId)/caderno.json"
  $reopened = [System.IO.File]::ReadAllText($nbPath) | ConvertFrom-Json -AsHashtable
  $reopened.closedAt = $null
  [System.IO.File]::WriteAllText($nbPath, ($reopened | ConvertTo-Json -Depth 12))
  Assert-Refused (Invoke-Pass $r2 'Status') 'mais de uma passada aberta.*Open -Replace' 'duas passadas abertas'
  Assert-Refused (Invoke-Pass $r2 'Open' @('-Phase1JsonPath', $p2)) 'já existe passada aberta' 'Open sem -Replace com duas abertas'
  $o5 = Invoke-Pass $r2 'Open' @('-Phase1JsonPath', $p2, '-Replace')
  $s9 = (Invoke-Pass $r2 'Status').json
  Assert-True ($o5.exit -eq 0 -and $s9.openPass -and $s9.passId -eq $o5.json.passId) "Open -Replace deveria encerrar todas as abertas: $($o5.stdout)"
  Assert-True ((Invoke-Pass $r2 'Next').stdout -match '-Codes "<') 'o comando mostrado pelo Next deveria trazer os códigos entre aspas.'
  [System.IO.File]::WriteAllText($nbPath, '{cortado')
  Assert-Refused (Invoke-Pass $r2 'Status') "caderno ilegível: .*$($o3.json.passId)" 'caderno ilegível'

  # ---------- Impossibilidade torna o parecer parcial ----------
  $r3 = New-XpzPrePushSelfTestRepo -Slug 'closure3'; $repos.Add($r3)
  Set-XpzPrePushSelfTestFile $r3 '.gitignore' "Temp/`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r3 -Message 'base')
  & git -C $r3 branch base-ref
  [System.IO.File]::WriteAllBytes((Join-Path $r3 'dados.bin'), [byte[]](0, 1, 2))
  [void](New-XpzPrePushSelfTestCommit -Root $r3 -Message 'binário')
  [void](Invoke-Pass $r3 'Open' @('-Phase1JsonPath', (Write-Phase1 $r3 'base-ref')))
  Assert-Refused (Invoke-Pass $r3 'Record' @('-Kind', 'impossible', '-Id', 'M001')) 'motivo concreto' 'impossibilidade sem motivo'
  [void](Invoke-Pass $r3 'Record' @('-Kind', 'impossible', '-Id', 'M001', '-Text', 'nenhuma ferramenta abre o formato'))
  [void](Invoke-Pass $r3 'Record' @('-Kind', 'verdict-part', '-InputPath', (Write-Input $r3 'parte.md' 'x')))
  [void](Invoke-Pass $r3 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel))
  Assert-True ((Invoke-Pass $r3 'Next' @('-View', 'verdict')).stdout -match 'PARCIAL[\s\S]*nenhuma ferramenta abre') 'impossibilidade deveria tornar o parecer parcial, com o motivo.'

  # ---------- Versão sem registro: decisões sem confronto ----------
  $r6 = New-XpzPrePushSelfTestRepo -Slug 'closure6'; $repos.Add($r6)
  Set-XpzPrePushSelfTestFile $r6 '.gitignore' "Temp/`n"
  Set-XpzPrePushSelfTestFile $r6 $oldRecordRel "SEGREDO-DE-OUTRA-VERSAO`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'base')
  & git -C $r6 branch base-ref
  Set-XpzPrePushSelfTestFile $r6 'a.sql' "select 1;`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'delta')
  [void](Invoke-Pass $r6 'Open' @('-Phase1JsonPath', (Write-Phase1 $r6 'base-ref')))
  $doubtJson = '{"whatChanged":"x","why":"y","whoIsAffected":"z","whatCouldBreak":"w","consulted":["busca por chamadores"],"doubts":["DUVIDA-1__"]}'
  $w1 = Complete-Piece $r6 (Read-Piece (Invoke-Pass $r6 'Next').stdout) (Write-Input $r6 'duvida.json' ($doubtJson.Replace('__', ' sem caminho')))
  Assert-True ($w1.json.warning -match 'caso real não confirmado') "dúvida em código sem caso real deveria ser avisada: $($w1.stdout)"
  $w2 = Complete-Piece $r6 (Read-Piece (Invoke-Pass $r6 'Next' @('-Id', 'M001')).stdout) (Write-Input $r6 'duvida.json' ($doubtJson.Replace('__', '; caso real não confirmado')))
  Assert-True ($null -eq $w2.json.PSObject.Properties['warning']) "dúvida com a situação do caso real não pede aviso: $($w2.stdout)"
  [void](Invoke-Pass $r6 'Record' @('-Kind', 'verdict-part', '-InputPath', (Write-Input $r6 'parte.md' "PARTE-R6`n`n$question")))
  [void](Read-AllStudies $r6)
  $f6 = Invoke-Pass $r6 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel)
  Assert-True ($f6.exit -eq 0 -and -not $f6.json.expectedRecord.exists -and (@($f6.json.expectedRecord.otherRecords) -join '|') -eq $oldRecordRel) "registro de outra versão não conta como o da versão em revisão: $($f6.stdout)"
  Assert-True (@($f6.json.openDoubts).Count -eq 1 -and $f6.json.openDoubts[0] -match 'M001 a\.sql: DUVIDA-1' -and $f6.json.nextStep -match '^conferir openDoubts') "o verdict-final deveria devolver as dúvidas abertas: $($f6.stdout)"
  $v6 = (Invoke-Pass $r6 'Next' @('-View', 'verdict')).stdout
  Assert-True ($v6.Contains($noRecordQuestion) -and -not $v6.Contains($question) -and $v6 -notmatch 'SEGREDO') "sem registro, só a pergunta alternativa deveria aparecer: $v6"
  $w6 = (Invoke-Pass $r6 'Status').json
  Assert-True ($w6.nextStep.Contains($noRecordQuestion) -and -not $w6.nextStep.Contains($question) -and -not $w6.expectedRecord.existedAtVerdict) 'o Status deveria indicar a pergunta alternativa.'
  $sus6 = @('-Kind', 'suspicion', '-Text', 'rodada 1: a', '-InputPath', (Write-Input $r6 'sus.md' 'DECISAO-1'))
  Assert-Refused (Invoke-Pass $r6 'Record' $sus6) 'não foi confirmado' 'decisão antes da confirmação, sem registro'
  $c6 = Invoke-Pass $r6 'Record' @('-Kind', 'confront', '-Text', 'sim')
  Assert-True ($c6.exit -eq 0 -and $c6.json.nextStep -match 'pular os passos 1 e 3' -and $c6.json.nextStep -notmatch 'comparar cada dúvida' -and $c6.stdout -match 'Registrar e encerrar\.') "a confirmação sem registro deveria entregar o roteiro das decisões: $($c6.stdout)"
  Assert-True ([System.Text.Encoding]::UTF8.GetByteCount($c6.stdout) -lt 9900) 'a entrega das seções sem registro deveria caber na saída das ferramentas.'
  Assert-True ((@($c6.json.doubtsWithoutResult) -join '|') -eq 'M001' -and $c6.json.nextStep -match 'recusado enquanto houver doubtsWithoutResult') "a confirmação deveria dizer que dúvidas faltam: $($c6.json.nextStep)"
  $n6 = Invoke-Pass $r6 'Record' $sus6
  Assert-True ($n6.exit -eq 0 -and (@($n6.json.doubtsWithoutResult) -join '|') -eq 'M001') "decisão sem -Id é aceita, mas não conta para a dúvida: $($n6.stdout)"
  Assert-Refused (Invoke-Pass $r6 'Record' @('-Kind', 'close', '-Text', 'fim')) 'sem resultado gravado em M001' 'encerramento com dúvida sem resultado'
  Assert-Refused (Invoke-Pass $r6 'Record' ($sus6 + @('-Id', 'M999'))) 'não existe' 'decisão de mudança inexistente'
  foreach ($extra in @('-Id', 'M001'), @()) {
    $n6 = Invoke-Pass $r6 'Record' ($sus6 + $extra)
    Assert-True ($n6.exit -eq 0 -and @($n6.json.doubtsWithoutResult).Count -eq 0) "a dúvida citada, e regravada sem -Id, deveria ter resultado: $($n6.stdout)"
  }
  Assert-True (@((Invoke-Pass $r6 'Status').json.doubtsWithoutResult).Count -eq 0) 'o Status não deveria listar dúvida já resolvida.'
  Set-XpzPrePushSelfTestFile $r6 $recordRel "registro novo`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'só o registro novo')
  $t6out = Invoke-Pass $r6 'Status'; $t6 = $t6out.json
  Assert-True ($t6.version -eq 'recordsOnly' -and $t6.nextStep -match 'pular os passos 1 e 3' -and $t6.nextStep -match 'Record -Kind close' -and $t6out.stdout -match '(?m)^## Registrar as decisões') "registro criado na revisão não muda a etapa: $($t6out.stdout)"
  Assert-True ((Invoke-Pass $r6 'Record' @('-Kind', 'verdict-final')).json.expectedRecord.exists -eq $false) 'depois da confirmação, o registro criado pela revisão não vira registro anterior.'
  Set-XpzPrePushSelfTestFile $r6 'a.sql' "select 2;`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'correção no meio')
  $m6 = (Invoke-Pass $r6 'Status').json
  Assert-True ($m6.version -eq 'codeChanged' -and $m6.nextStep -match 'Record -Kind close' -and $m6.nextStep -match 'ImportAuthorized' -and $m6.nextStep -match 'não reapresentar') "código mudado nas decisões deveria mostrar as duas saídas: $($m6.nextStep)"
  $o6 = (Invoke-Pass $r6 'Next' @('-View', 'verdict')).stdout
  Assert-True ($o6 -match 'PARTE-R6' -and $o6 -match 'só para consulta' -and -not $o6.Contains($noRecordQuestion) -and -not $o6.Contains($question)) "o parecer antigo sai só para consulta, sem pergunta: $o6"
  Assert-True ((Invoke-Pass $r6 'Next' @('-View', 'suspicions')).stdout -match 'DECISAO-1') 'as decisões gravadas deveriam continuar legíveis.'
  Assert-Refused (Invoke-Pass $r6 'Next' @('-View', 'studies')) 'código mudou' 'estudos com código mudado'
  Assert-Refused (Invoke-Pass $r6 'Record' $sus6) 'código mudou' 'decisão nova com código mudado'
  $z6 = Invoke-Pass $r6 'Record' @('-Kind', 'close', '-Text', 'encerrada com limitação')
  Assert-True ($z6.exit -eq 0 -and $z6.json.nextStep -match 'autorização para o commit' -and $z6.json.nextStep -match 'não declara a versão fechada') "o encerramento deveria mandar pedir o commit: $($z6.stdout)"
  $e6 = (Invoke-Pass $r6 'Status').json
  Assert-True (-not $e6.openPass -and $e6.nextStep -match 'não pede passada nova' -and $e6.nextStep -notmatch 'pergunta literal') "depois do encerramento, o Status não deveria puxar passada nova: $($e6.nextStep)"

  # ---------- Decisões da passada substituída vão para a nova ----------
  $r9 = New-XpzPrePushSelfTestRepo -Slug 'closure9'; $repos.Add($r9)
  Set-XpzPrePushSelfTestFile $r9 '.gitignore' "Temp/`n"
  Set-XpzPrePushSelfTestFile $r9 $recordRel "registro`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r9 -Message 'base')
  & git -C $r9 branch base-ref
  Set-XpzPrePushSelfTestFile $r9 'a.sql' "select 1;`n"
  # Muda b.sql, abre passada (aproveitando a anterior, se houver) e vai até o parecer.
  $toVerdict = {
    param([string]$Content, [string]$From)
    Set-XpzPrePushSelfTestFile $r9 'b.sql' "$Content`n"
    [void](New-XpzPrePushSelfTestCommit -Root $r9 -Message $Content)
    $more = if ($From) { @('-Replace', '-ImportFrom', $From, '-ImportAuthorized') } else { @() }
    $opened = Invoke-Pass $r9 'Open' (@('-Phase1JsonPath', (Write-Phase1 $r9 'base-ref')) + $more)
    Assert-True ($opened.exit -eq 0) "passada deveria abrir: $($opened.stdout)"
    for ($guard = 0; $guard -lt 10; $guard++) {
      $n = (Invoke-Pass $r9 'Next').stdout
      if ($n -match 'todas as mudanças têm estudo') { break }
      if ($n -match 'estudos aproveitados a conferir') { [void](Invoke-Pass $r9 'Record' @('-Kind', 'confirm-study', '-Text', 'nada afeta')) }
      else { [void](Complete-Piece $r9 (Read-Piece $n) (New-Study $r9 'x' '["busca"]')) }
    }
    [void](Invoke-Pass $r9 'Record' @('-Kind', 'verdict-part', '-InputPath', (Write-Input $r9 'parte.md' "PARTE`n`n$question")))
    [void](Read-AllStudies $r9)
    $final = Invoke-Pass $r9 'Record' @('-Kind', 'verdict-final', '-RecordName', $recordRel)
    Assert-True ($final.exit -eq 0) "parecer deveria ser concluído: $($final.stdout)"
    return $opened.json.passId
  }
  $a9 = & $toVerdict 'select 10;' ''
  Assert-True ((Invoke-Pass $r9 'Next' @('-View', 'verdict')).stdout.Contains($question)) 'sem passada anterior, a pergunta pede para consultar o registro.'
  [void](Invoke-Pass $r9 'Record' @('-Kind', 'confront'))
  foreach ($k in 1, 2) { [void](Invoke-Pass $r9 'Record' @('-Kind', 'suspicion', '-Text', "assunto $k", '-InputPath', (Write-Input $r9 'sus.md' "DECISAO-$k"))) }
  $b9 = & $toVerdict 'select 20;' $a9
  # Esta é substituída antes da confirmação: as anotações têm de atravessá-la.
  $c9 = & $toVerdict 'select 30;' $b9
  $v9 = (Invoke-Pass $r9 'Next' @('-View', 'verdict')).stdout
  Assert-True ($v9.Contains($seenRecordQuestion) -and -not $v9.Contains($question) -and $v9 -match "Decisões da passada $a9.*: 2 anotação" -and $v9 -notmatch 'DECISAO-|assunto 1') "o parecer deveria só contar as anotações e trocar a pergunta: $v9"
  $s9a = Invoke-Pass $r9 'Status'
  Assert-True ($s9a.json.nextStep.Contains($seenRecordQuestion) -and $s9a.stdout -notmatch 'DECISAO-|assunto 1') "antes da confirmação, o Status não mostra as anotações: $($s9a.stdout)"
  Assert-Refused (Invoke-Pass $r9 'Next' @('-View', 'suspicions')) 'não foi confirmado' 'anotações trazidas antes da confirmação'
  $cf9 = Invoke-Pass $r9 'Record' @('-Kind', 'confront')
  Assert-True ($cf9.json.nextStep -match 'pelas 2 anotação' -and [System.Text.Encoding]::UTF8.GetByteCount($cf9.stdout) -lt 9900) "a confirmação deveria mandar reconferir as anotações e caber na saída: $($cf9.json.nextStep)"
  $sv9 = (Invoke-Pass $r9 'Next' @('-View', 'suspicions')).stdout
  Assert-True ($sv9 -match "assunto 1 \[trazida da passada $a9; ainda não" -and $sv9 -match 'DECISAO-1' -and $sv9 -match 'DECISAO-2') "as anotações deveriam vir marcadas com a passada em que nasceram: $sv9"
  [void](Invoke-Pass $r9 'Record' @('-Kind', 'suspicion', '-Text', 'assunto 1', '-InputPath', (Write-Input $r9 'sus.md' 'DECISAO-1 reconferida')))
  $s9b = Invoke-Pass $r9 'Status'
  Assert-True ($s9b.json.suspicionsRecorded -eq 2 -and $s9b.json.suspicionsToReconfirm -eq 1 -and $s9b.json.nextStep -match 'pelas 1 anotação' -and [System.Text.Encoding]::UTF8.GetByteCount($s9b.stdout) -lt 9900) "anotação regravada deixa de estar por reconferir: $($s9b.stdout)"
  [void](Invoke-Pass $r9 'Record' @('-Kind', 'close', '-Text', 'registrada'))
  [void](& $toVerdict 'select 40;' $c9)
  $v9 = (Invoke-Pass $r9 'Next' @('-View', 'verdict')).stdout
  Assert-True ($v9.Contains($seenRecordQuestion) -and $v9 -notmatch 'Decisões da passada') "passada encerrada já tratou as anotações: $v9"
  [void](Invoke-Pass $r9 'Record' @('-Kind', 'confront'))
  Assert-True ((Invoke-Pass $r9 'Status').json.suspicionsRecorded -eq 0) 'passada encerrada não repassa anotações.'

  # ---------- Retomada de impossível e estudo compartilhado ----------
  $r4 = New-XpzPrePushSelfTestRepo -Slug 'closure4'; $repos.Add($r4)
  Set-XpzPrePushSelfTestFile $r4 '.gitignore' "Temp/`n"
  [void](New-XpzPrePushSelfTestCommit -Root $r4 -Message 'base')
  & git -C $r4 branch base-ref
  Set-XpzPrePushSelfTestFile $r4 'a.sql' (((1..500 | ForEach-Object { "select $_ as coluna_longa_da_fixture;" }) -join "`n") + "`n")
  foreach ($f in @('b.sql', 'c.sql')) { Set-XpzPrePushSelfTestFile $r4 $f "$f`n" }
  [System.IO.File]::WriteAllBytes((Join-Path $r4 'z.bin'), [byte[]](0, 1, 2))
  [void](New-XpzPrePushSelfTestCommit -Root $r4 -Message 'delta')
  $p4 = Write-Phase1 $r4 'base-ref'
  $o5 = Invoke-Pass $r4 'Open' @('-Phase1JsonPath', $p4)
  [void](Invoke-Pass $r4 'Record' @('-Kind', 'impossible', '-Id', 'M001', '-Text', 'arquivo inacessível'))
  $st4 = New-Study $r4 'ESTUDO-A'
  $p = Read-Piece (Invoke-Pass $r4 'Next' @('-Id', 'M001')).stdout
  Assert-True ([int]$p.parts -gt 1) 'a fixture deveria ter mudança de vários trechos.'
  Assert-Refused (Invoke-Pass $r4 'Record' @('-Kind', 'study', '-Id', 'M001', '-Part', '1', '-Codes', ($p.codes -join ','), '-InputPath', $st4)) 'gravar notas neste' 'estudo de impossível só com o primeiro trecho'
  foreach ($k in 1..[int]$p.parts) {
    $p = Read-Piece (Invoke-Pass $r4 'Next' @('-Id', 'M001')).stdout
    Assert-True ([int]$p.part -eq $k) "retomada de impossível deveria entregar o trecho $k; obtido $($p.part)"
    $done = Complete-Piece $r4 $p $st4
  }
  Assert-True ($done.json.changes.studied -eq 1 -and $done.json.changes.impossible -eq 0) 'impossível percorrida por inteiro deveria virar estudada.'

  # M004 (binário) é a dona do estudo que M002 e M003 repetem.
  $shared = New-Study $r4 'ESTUDO-COMPARTILHADO'
  foreach ($k in 1..2) { [void](Complete-Piece $r4 (Read-Piece (Invoke-Pass $r4 'Next').stdout) $shared) }
  [void](Invoke-Pass $r4 'Record' @('-Kind', 'extraction', '-Id', 'M004', '-InputPath', (Write-Input $r4 'z.txt' 'texto')))
  [void](Complete-Piece $r4 (Read-Piece (Invoke-Pass $r4 'Next').stdout) $shared)
  foreach ($i in @('M002', 'M003')) {
    $p = Read-Piece (Invoke-Pass $r4 'Next' @('-Id', $i)).stdout
    Assert-True ((Invoke-Pass $r4 'Record' @('-Kind', 'study', '-Id', $i, '-Part', '1', '-Codes', ($p.codes -join ','), '-SameAs', 'M004')).exit -eq 0) "$i deveria repetir o estudo de M004."
  }
  foreach ($case in @('impossible', 'extraction')) {
    [void](Invoke-Pass $r4 'Open' @('-Phase1JsonPath', $p4, '-Replace', '-ImportFrom', $o5.json.passId))
    $rest = if ($case -eq 'impossible') { @('-Text', 'formato ilegível') } else { @('-InputPath', (Write-Input $r4 'z.txt' 'texto refeito')) }
    Assert-True ((Invoke-Pass $r4 'Record' (@('-Kind', $case, '-Id', 'M004') + $rest)).exit -eq 0) "$case da dona do estudo deveria ser aceito."
    for ($guard = 0; $guard -lt 10; $guard++) {
      $n = Invoke-Pass $r4 'Next'
      Assert-True ($n.exit -eq 0) "Next não deveria falhar após $case da dona do estudo: $($n.stdout)"
      if ($n.stdout -match 'todas as mudanças têm estudo') { break }
      if ($n.stdout -match 'estudos aproveitados a conferir') { [void](Invoke-Pass $r4 'Record' @('-Kind', 'confirm-study', '-Text', 'nada mudou')) }
      else { [void](Complete-Piece $r4 (Read-Piece $n.stdout) (New-Study $r4 'ESTUDO-REFEITO')) }
    }
    $v4 = (Invoke-Pass $r4 'Next' @('-View', 'studies')).stdout
    Assert-True ($v4 -match '--- M002 ' -and $v4 -match 'mesmo estudo: M003' -and $v4 -match 'ESTUDO-COMPARTILHADO') "estudo compartilhado deveria continuar visível após ${case}: $v4"
    Assert-True ($v4 -match 'e reconferidos: 3') "só os estudos importados e confirmados contam (${case}): $v4"
  }

  # ---------- Conteúdo repetido e trecho seguinte ----------
  $r5 = New-XpzPrePushSelfTestRepo -Slug 'closure5'; $repos.Add($r5)
  $body = { param($Tag, $Changed) ((1..400 | ForEach-Object { if ($_ -eq 200) { "$Tag linha $Changed" } else { "$Tag linha $_ do texto oficial" } }) -join "`n") + "`n" }
  Set-XpzPrePushSelfTestFile $r5 '.gitignore' "Temp/`n"
  Set-XpzPrePushSelfTestFile $r5 'v1/igual.xsd' (& $body 'IGUAL' 'x')
  Set-XpzPrePushSelfTestFile $r5 'v1/muda.xsd' (& $body 'MUDA' 'ANTES')
  Set-XpzPrePushSelfTestFile $r5 'base.sql' (& $body 'CODIGO' 'x')
  Set-XpzPrePushSelfTestFile $r5 'Objeto.xml' (& $body 'OBJETO' 'x')
  Set-XpzPrePushSelfTestFile $r5 $oldRecordRel (& $body 'SEGREDO' 'x')
  [System.IO.File]::WriteAllBytes((Join-Path $r5 'nota-v1.pdf'), [byte[]](0, 1, 1))
  Write-StruckPdf (Join-Path $r5 'lei-v1.pdf') 'prazo de dez dias' $false
  $sheetRows = @(, @('Codigo', 'Nome', 'Uso', 'Marca', 'Marca')) + @(1..60 | ForEach-Object { , @("C$_", "NOME-$_ do codigo", 'sim', $(if ($_ -eq 20) { 'VIGE' } else { '' }), '') })
  Write-Workbook (Join-Path $r5 'tabela-v1.xlsx') 'Aba v1' $sheetRows
  [void](New-XpzPrePushSelfTestCommit -Root $r5 -Message 'base')
  & git -C $r5 branch base-ref
  # Linha inserida no meio, um valor mudado e um riscado.
  $newRows = @($sheetRows[0..30]) + @(, @('NOVO', 'LINHA-INSERIDA', '~nao')) + @($sheetRows[31..60])
  $newRows[20] = @('C20', $newRows[20][1], 'sim', '', 'VIGE')
  $newRows[50] = @($newRows[50][0], $newRows[50][1], 'MUDOU')
  Write-Workbook (Join-Path $r5 'tabela-v2.xlsx') 'Aba v2' $newRows
  Set-XpzPrePushSelfTestFile $r5 'v2/igual.xsd' (& $body 'IGUAL' 'x')
  Set-XpzPrePushSelfTestFile $r5 'v2/muda.xsd' (& $body 'MUDA' 'DEPOIS')
  Set-XpzPrePushSelfTestFile $r5 'copia.sql' (& $body 'CODIGO' 'y')
  Set-XpzPrePushSelfTestFile $r5 'ObjetoNovo.xml' (& $body 'OBJETO' 'y')
  Set-XpzPrePushSelfTestFile $r5 'Parecido.md' ((& $body 'SEGREDO' 'x').Replace('SEGREDO linha 1 ', 'PROPRIO linha 1 '))
  Write-StruckPdf (Join-Path $r5 'lei-v2.pdf') 'prazo de dez dias' $true
  Write-StruckPdf (Join-Path $r5 'vazio.pdf') '' $false
  foreach ($k in 2..3) { [System.IO.File]::WriteAllBytes((Join-Path $r5 "nota-v$k.pdf"), [byte[]](0, 1, $k)) }
  $zipDir = Join-Path $r5 'Temp/zip'
  Set-XpzPrePushSelfTestFile $r5 'Temp/zip/igual.xsd' (& $body 'IGUAL' 'x').Replace("`n", "`r`n")
  Set-XpzPrePushSelfTestFile $r5 'Temp/zip/leia.txt' "SO-NO-ZIP`n"
  [System.IO.Compression.ZipFile]::CreateFromDirectory($zipDir, (Join-Path $r5 'pacote.zip'))
  [void](New-XpzPrePushSelfTestCommit -Root $r5 -Message 'delta')
  $o6 = Invoke-Pass $r5 'Open' @('-Phase1JsonPath', (Write-Phase1 $r5 'base-ref'))
  Assert-True ($o6.exit -eq 0 -and $o6.json.binariesWithoutText -eq 5) "ZIP lido pelo script não deveria pedir extração: $($o6.stdout)"
  $idOf = @{}
  foreach ($c in (([System.IO.File]::ReadAllText((Join-Path $r5 "Temp/xpz-pre-push/fechamento/$($o6.json.passId)/caderno.json"))) | ConvertFrom-Json).changes) { $idOf[$c.path] = $c.id }
  $texts = @{}
  $current = (Invoke-Pass $r5 'Next').stdout
  $external = New-Study $r5
  $olderSeen = 0
  for ($guard = 0; $guard -lt 40 -and $current -match 'mudança M\d+ de'; $guard++) {
    $p = Read-Piece $current
    $wantOlder = @{ 'lei-v2.pdf' = 'lei-v1.pdf'; 'tabela-v2.xlsx' = 'tabela-v1.xlsx'; 'nota-v2.pdf' = 'nota-v1.pdf'; 'nota-v3.pdf' = 'nota-v2.pdf' }[$p.path]
    if ($current -match 'Record -Kind extraction') {
      if ($wantOlder) { Assert-True ($current -match "-PreviousPath '$([regex]::Escape($wantOlder))'") "$($p.path) deveria indicar $wantOlder como versão anterior: $current"; $olderSeen++ }
      else { Assert-True ($current -notmatch 'a versão anterior deste documento') "$($p.path) não tem versão anterior a indicar: $current" }
    }
    if ($current -match 'o caderno lê o texto' -and $p.path -eq 'vazio.pdf') {
      if ($hasPdfReader) { Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id)) 'escaneado.*Não abrir como imagem: perguntar ao responsável' 'PDF sem texto' }
      $r = Invoke-Pass $r5 'Record' @('-Kind', 'impossible', '-Id', $p.id, '-Text', 'escaneado')
    } elseif ($current -match 'o caderno lê o texto' -and $p.path -eq 'lei-v2.pdf') {
      if ($hasPdfReader) {
        Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', (Write-Input $r5 'n.txt' 'x'))) 'sem -InputPath' 'PDF com texto trazido de fora'
        Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-PreviousPath', 'nota-v1.pdf')) 'não é PDF que o caderno leia' 'par que não é PDF legível'
        $r = Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-PreviousPath', 'lei-v1.pdf')
      } else {
        Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id)) 'pdfplumber' 'PDF sem o leitor instalado'
        $r = Invoke-Pass $r5 'Record' @('-Kind', 'impossible', '-Id', $p.id, '-Text', 'sem leitor')
      }
    } elseif ($current -match 'próprio caderno lê') {
      Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', (Write-Input $r5 'n.txt' 'x'))) 'sem -InputPath' 'planilha com texto trazido de fora'
      Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-PreviousPath', 'nota-v1.pdf')) 'não é planilha' 'par que não é planilha'
      $r = Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id)
      Assert-True ($r.stdout -match 'C40 \| NOME-40 do codigo \| sim') "planilha sem par deveria vir inteira, uma linha por linha: $($r.stdout)"
      $r = Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-PreviousPath', 'tabela-v1.xlsx')
    } elseif ($current -match 'o caderno lê o texto') {
      if ($p.path -eq 'nota-v2.pdf') { Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id)) '-InputPath' 'PDF que o caderno não lê' }
      $new = Write-Input $r5 'n.txt' (& $body 'NOTA' "VALOR-$($p.path)")
      $old = Write-Input $r5 'o.txt' (& $body 'NOTA' 'VALOR-VELHO')
      if ($p.path -eq 'nota-v2.pdf') {
        foreach ($bad in @(@('nao-existe.pdf', 'não encontrado'), @($oldRecordRel, 'registro de fechamento'), @('nota-v2.pdf', 'precisa vir inteiro'))) {
          Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new, '-OldInputPath', $old, '-PreviousPath', $bad[0])) $bad[1] "par inválido ($($bad[0]))"
        }
        Assert-Refused (Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new, '-PreviousPath', 'nota-v1.pdf')) 'exige os dois' 'par sem o texto anterior'
      } else {
        Assert-True ($p.path -eq 'nota-v3.pdf') "extração inesperada: $($p.path)"
      }
      $previous = if ($p.path -eq 'nota-v2.pdf') { 'nota-v3.pdf' } else { 'nota-v2.pdf' }
      $r = Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new, '-OldInputPath', $old, '-PreviousPath', $previous)
      if ($p.path -eq 'nota-v3.pdf') {
        Assert-Refused $r 'precisa vir inteiro' 'par em ciclo'
        $same = Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new, '-OldInputPath', $new, '-PreviousPath', 'nota-v1.pdf')
        Assert-True ($same.stdout -match 'algo que a extração não mostra' -and $same.stdout -notmatch 'só de codificação') "binário com texto igual não deveria afirmar a causa da diferença: $($same.stdout)"
        $r = Invoke-Pass $r5 'Record' @('-Kind', 'extraction', '-Id', $p.id, '-InputPath', $new, '-OldInputPath', $old, '-PreviousPath', 'nota-v1.pdf')
      }
    } else {
      $texts[$p.path] = "$($texts[$p.path])$current"
      $common = @('-Id', $p.id, '-Part', $p.part, '-Codes', ($p.codes -join ','))
      if ($p.part -ne $p.parts) { $r = Invoke-Pass $r5 'Record' (@('-Kind', 'notes', '-Text', "nota curta 'com aspas' $($p.part)") + $common) }
      else {
        $input5 = if ($p.path -eq 'copia.sql') { New-Study $r5 'interno' '["Next M002 trecho único","Estudos M001 e M002","M1234 trecho 2","Estudo M1234","caderno M001","Consultei o caderno."]' } else { $external = New-Study $r5; $external }
        $r = Invoke-Pass $r5 'Record' (@('-Kind', 'study', '-InputPath', $input5) + $common)
        Assert-True (($null -ne $r.json.PSObject.Properties['warning']) -eq ($p.path -eq 'copia.sql')) "aviso de consulta só em código sem consulta externa ($($p.path)): $($r.stdout.Split("`n")[0])"
      }
    }
    Assert-True ($r.exit -eq 0 -and $r.stdout.Length -lt 16000) "gravação de $($p.path) falhou: $($r.stdout)"
    if ($r.stdout -notmatch 'mudança M\d+ de') { $current = $r.stdout; break }
    $current = $r.stdout.Substring($r.stdout.IndexOf('==='))
    if ($guard -lt 4) { Assert-True ($current.Trim() -eq (Invoke-Pass $r5 'Next').stdout.Trim()) 'o trecho devolvido pelo Record deveria ser o do Next.' }
  }
  Assert-True ($current -match 'todas as mudanças têm estudo') "percurso pelo Record deveria chegar ao fim: $current"
  Assert-True ($olderSeen -eq 4) "quatro binários deveriam indicar a versão anterior; obtido $olderSeen"
  $all5 = $texts.Values -join "`n"
  Assert-True ($texts['v2/igual.xsd'] -match 'mesmo conteúdo de v1/igual\.xsd' -and $all5 -notmatch 'IGUAL linha') 'cópia deveria trazer só o nome do par, inclusive dentro do ZIP.'
  Assert-True ($texts['v2/muda.xsd'] -match 'parecido com v1/muda\.xsd' -and $texts['v2/muda.xsd'] -match 'MUDA linha ANTES' -and $texts['v2/muda.xsd'] -match 'MUDA linha DEPOIS' -and $texts['v2/muda.xsd'] -notmatch 'MUDA linha 100 ') 'versão nova deveria trazer só a diferença.'
  Assert-True ($texts['pacote.zip'] -match 'igual\.xsd: mesmo conteúdo de v2/igual\.xsd' -and $texts['pacote.zip'] -match 'SO-NO-ZIP') 'ZIP deveria citar o igual e mostrar o diferente.'
  Assert-True ($texts['copia.sql'] -match 'CODIGO linha 100 ' -and $texts['ObjetoNovo.xml'] -match 'OBJETO linha 100 ') 'código e XML novos deveriam vir inteiros.'
  Assert-True ($texts['Parecido.md'] -match 'SEGREDO linha 100 ' -and $texts['Parecido.md'] -notmatch 'Revisao-Fechamento') 'registro de fechamento não pode servir de par.'
  if ($hasPdfReader) {
    $law = $texts['lei-v2.pdf']
    Assert-True ($law -match '(?m)^\+.*Art\. 2 \[riscado: prazo de dez dias\] em vigor' -and $law -match '(?m)^-.*Art\. 2 prazo de dez dias em vigor' -and $law -match '\[riscado: Art\. 5\] texto oficial' -and $law -match 'Art\. 7 \[riscado: texto oficial\]' -and $law -match '\[riscado: Art\. 8\] texto oficial' -and $law -notmatch 'riscado: Art\. 3' -and $law -notmatch 'Art\. 20 ' -and $law -match 'o que está em \[riscado' -and $law -match 'texto riscado: páginas 1') "PDF deveria trazer só a diferença, com o riscado marcado: $law"
    # Página girada: a anotação acompanha o giro e a origem da página.
    $rotated = Write-Input $r5 'girada.py' @'
import sys
objects = ["<< /Type /Catalog /Pages 2 0 R >>", "", "<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>"]
x0, y0, x1, y1 = 20, 30, 615, 872
turns = {0: ("1 0 0 1", lambda x, y: (x0 + x, y0 + y)), 90: ("0 1 -1 0", lambda x, y: (x1 - y, y0 + x)),
         180: ("-1 0 0 -1", lambda x, y: (x1 - x, y1 - y)), 270: ("0 -1 1 0", lambda x, y: (x0 + y, y1 - x))}
for turn, (matrix, at) in turns.items():
    lines = "".join("BT /F1 10 Tf %s %d %d Tm (%s) Tj ET " % (matrix, *at(50, 500 - 15 * n), t) for n, t in enumerate(("ACIMA giro%d" % turn, "RISCADO vigente", "ABAIXO vigente")))
    lines += "BT /F1 10 Tf %s %d %d Tm (Prazo de 10 dias) Tj ET" % (matrix, *at(50, (x1 - x0 if turn % 180 else y1 - y0) - 20))
    if str(turn) in sys.argv[2:]:
        lines = ""
    quad = " ".join("%d %d" % at(x, y) for x, y in ((50, 494), (92, 494), (50, 482), (92, 482)))
    objects.append("<< /Length %d >> stream\n%s\nendstream" % (len(lines), lines))
    objects.append("<< /Type /Page /Parent 2 0 R /Rotate %d /MediaBox [%d %d %d %d] /Resources << /Font << /F1 3 0 R >> >> /Contents %d 0 R /Annots [<< /Type /Annot /Subtype /StrikeOut /Rect [0 0 9 9] /QuadPoints [%s] >>] >>" % (turn, x0, y0, x1, y1, len(objects), quad))
objects[1] = "<< /Type /Pages /Count 4 /Kids [5 0 R 7 0 R 9 0 R 11 0 R] >>"
body, offsets = "%PDF-1.4\n", []
for n, o in enumerate(objects, 1):
    offsets.append(len(body))
    body += "%d 0 obj %s endobj\n" % (n, o)
end = len(body)
body += "xref\n0 %d\n0000000000 65535 f \n" % (len(objects) + 1) + "".join("%010d 00000 n \n" % o for o in offsets)
open(sys.argv[1], "wb").write((body + "trailer << /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF" % (len(objects) + 1, end)).encode())
'@
    $rotatedPdf = Join-Path $r5 'Temp/girada.pdf'
    & $python.Source -B $rotated $rotatedPdf
    $turned = ((& $python.Source -B -X utf8 (Join-Path $PSScriptRoot 'Read-XpzPdfText.py') $rotatedPdf) | ConvertFrom-Json).text
    Assert-True ($turned.EndsWith(": Prazo de 10 dias]`n" + (-join @(0, 90, 180, 270 | ForEach-Object { "ACIMA giro$_`n[riscado: RISCADO] vigente`nABAIXO vigente`n" }))) -and $turned.Split("`n").Count -eq 14) "anotação em página girada deveria riscar só a palavra marcada: $turned"
    # Rodapé: sai o número da página e o cabeçalho fixo; número solto que não segue as páginas fica.
    $probe = "import importlib,sys; sys.path.insert(0, sys.argv[1]); m = importlib.import_module('Read-XpzPdfText'); pages = [[('NT 2025 v1', .05), ('corpo %d' % i, .5), ('Pag %d / 5' % i, .95), (str(i), .96)] for i in range(1, 6)]; pages[1] += [('55', .9)]; pages[2] += [('3', .9)]; pages[3].insert(0, ('4', .9)); kept, gone = m.without_running_lines(pages); print([[t for t, _ in p] for p in kept], kept[2][-1][1], kept[3][0][1], gone)"
    $kept = [string](& $python.Source -B -c $probe $PSScriptRoot)
    Assert-True ($kept -eq "[['corpo 1'], ['corpo 2', '55'], ['corpo 3', '3'], ['4', 'corpo 4'], ['corpo 5']] 0.9 0.9 ['#', 'NT 2025 v1', 'Pag # / 5']") "rodapé deveria sair sem levar número do texto: $kept"
  } else { 'AVISO: Python ou pdfplumber ausente; a leitura de PDF não foi testada' }
  Assert-True ($texts['nota-v2.pdf'] -match 'não mostra texto riscado' -and $texts['tabela-v2.xlsx'] -notmatch 'não mostra texto riscado') 'o aviso de texto riscado deveria acompanhar só o trecho de documento extraído.'
  Assert-True ($texts['nota-v2.pdf'] -match 'VALOR-VELHO' -and $texts['nota-v2.pdf'] -match 'VALOR-nota-v2' -and $texts['nota-v2.pdf'] -notmatch 'NOTA linha 100 ') 'binário novo com par deveria trazer só a diferença do texto.'
  $sheet = $texts['tabela-v2.xlsx']
  Assert-True ($sheet -match 'C49 \| Uso: MUDOU' -and $sheet -match 'NOVO \| Nome: LINHA-INSERIDA' -and $sheet -match 'C20 \| Marca \(coluna 5\): VIGE' -and $sheet -match '\[riscado: nao\]' -and $sheet -notmatch 'NOME-10 do' -and $sheet -notmatch 'NOME-60 do') "planilha com par deveria trazer só as células mudadas, com riscado marcado: $sheet"
  [void](Invoke-Pass $r5 'Record' @('-Kind', 'verdict-part', '-InputPath', (Write-Input $r5 'parte.md' 'x')))
  $v5 = (Invoke-Pass $r5 'Next' @('-View', 'verdict')).stdout
  Assert-True ($v5 -match "$($idOf['v2/muda.xsd']) v2/muda\.xsd: diferença em relação a v1/muda\.xsd" -and $v5 -match 'pacote\.zip: ZIP com 1' -and $v5 -match 'nota-v2\.pdf: diferença em relação a nota-v3\.pdf') "os pares deveriam sair no parecer: $v5"
  Assert-True ($v5 -match "sem consulta externa:[\s\S]*$($idOf['copia.sql']) copia\.sql" -and $v5 -notmatch 'sem consulta externa:[\s\S]*ObjetoNovo') 'consulta só ao caderno não conta como externa.'

  # ---------- Registro fora do delta, reaproveitamento com par mudado e PDF anterior ilegível ----------
  $r6 = New-XpzPrePushSelfTestRepo -Slug 'closure6'; $repos.Add($r6)
  Set-XpzPrePushSelfTestFile $r6 '.gitignore' "Temp/`n"
  Set-XpzPrePushSelfTestFile $r6 'Atas/velha.md' (& $body 'RESERVADO' 'x')
  [System.IO.File]::WriteAllBytes((Join-Path $r6 'par.bin'), [byte[]](0, 1))
  Write-StruckPdf (Join-Path $r6 'muda.pdf') '' $false
  if ($hasPdfReader) { & $python.Source -B $rotated (Join-Path $r6 'norma-v1.pdf') 270 }
  # Mesma planilha, com a coluna Nome uma posição adiante e sem os comentários.
  $sheet6 = Join-Path $r6 'z-planilha.xlsx'
  Write-Workbook $sheet6 'Aba' (@(, @('Codigo', 'Nome', '')) + @(1..60 | ForEach-Object { , @("C$_", "NOME-$_ do codigo", '') }))
  $zip6 = [System.IO.Compression.ZipFile]::Open($sheet6, 'Update')
  try { [void]$zip6.CreateEntry('xl/comments1.xml') } finally { $zip6.Dispose() }
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'base')
  & git -C $r6 branch base-ref
  Set-XpzPrePushSelfTestFile $r6 'Nova.md' (& $body 'RESERVADO' 'y')
  [System.IO.File]::WriteAllBytes((Join-Path $r6 'novo.bin'), [byte[]](0, 2))
  Write-StruckPdf (Join-Path $r6 'muda.pdf') 'prazo de dez dias' $false
  Remove-Item -LiteralPath $sheet6
  Write-Workbook $sheet6 'Aba' (@(, @('Codigo', '', 'Nome')) + @(1..60 | ForEach-Object { , @("C$_", '', "NOME-$_ do codigo") }))
  if ($hasPdfReader) { & $python.Source -B $rotated (Join-Path $r6 'norma-v2.pdf') }
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'delta')
  $p6 = Write-Phase1 $r6 'base-ref'
  $idAt = { param($Pass, [string]$Path) @(([System.IO.File]::ReadAllText((Join-Path $r6 "Temp/xpz-pre-push/fechamento/$($Pass.json.passId)/caderno.json")) | ConvertFrom-Json).changes | Where-Object path -eq $Path)[0].id }
  # Pelo arquivo do trecho: o Next só entrega na ordem.
  $shown = { param($Pass, [string]$Path) [System.IO.File]::ReadAllText((Join-Path $r6 "Temp/xpz-pre-push/fechamento/$($Pass.json.passId)/material/$(& $idAt $Pass $Path).txt")) }
  $o7 = Invoke-Pass $r6 'Open' @('-Phase1JsonPath', $p6)
  Assert-True ((& $shown $o7 'Nova.md') -match 'parecido com Atas/velha\.md') 'sem o aviso do responsável, o arquivo parecido serviria de par.'
  $o7 = Invoke-Pass $r6 'Open' @('-Phase1JsonPath', $p6, '-Replace', '-RecordName', 'atas/velha.md|Atas/errada.md')
  Assert-True (@($o7.json.recordsByNameOnly) -ccontains 'Atas/velha.md' -and "$($o7.json.warnings)" -match 'não encontrado no intervalo: Atas/errada\.md') "registro fora do delta deveria ser reconhecido, e o caminho errado, avisado: $($o7.stdout)"
  Assert-True ((& $shown $o7 'Nova.md') -notmatch 'velha') 'registro fora do delta não pode servir de par.'
  $id6 = & $idAt $o7 'novo.bin'
  $pair6 = @('-Kind', 'extraction', '-Id', $id6, '-InputPath', (Write-Input $r6 'n.txt' (& $body 'NOTA' 'NOVO')), '-OldInputPath', (Write-Input $r6 'o.txt' (& $body 'NOTA' 'VELHO')), '-PreviousPath')
  Assert-Refused (Invoke-Pass $r6 'Record' ($pair6 + 'Atas/velha.md')) 'registro de fechamento' 'registro fora do delta como versão anterior'
  [void](Invoke-Pass $r6 'Record' ($pair6 + 'par.bin'))
  [void](Complete-Piece $r6 (Read-Piece (Invoke-Pass $r6 'Next').stdout) (New-Study $r6 'COMPARADO'))
  [void](Invoke-Pass $r6 'Record' @('-Kind', 'extraction', '-Id', (& $idAt $o7 'z-planilha.xlsx')))
  $out6 = & $shown $o7 'z-planilha.xlsx'
  Assert-True ($out6 -match '(?m)^-.*\[colunas preenchidas: 1, 2\]' -and $out6 -match '(?m)^\+.*\[colunas preenchidas: 1, 3\]' -and $out6 -notmatch 'NOME-30 do') "coluna que mudou de lugar deveria aparecer na comparação: $out6"
  Assert-True ($out6 -match 'a versão anterior tinha, e a nova não tem.*: comments;') "conteúdo não lido que sumiu deveria ser avisado: $out6"
  if ($hasPdfReader) {
    $pdf6 = @('-Kind', 'extraction', '-Id', (& $idAt $o7 'muda.pdf'))
    [void](Invoke-Pass $r6 'Record' $pdf6)
    Assert-True ((& $shown $o7 'muda.pdf') -match 'não consegui ler a versão anterior.*-OldInputPath') 'versão anterior ilegível deveria ser avisada.'
    [void](Invoke-Pass $r6 'Record' ($pdf6 + @('-OldInputPath', (Write-Input $r6 'o.txt' ((1..40 | ForEach-Object { "Art. $_ texto oficial" }) -join "`n")))))
    $out6 = & $shown $o7 'muda.pdf'
    Assert-True ($out6 -match 'trazido de fora' -and $out6 -match '(?m)^\+.*Art\. 2 prazo de dez dias em vigor' -and $out6 -notmatch 'Art\. 20 ') "o texto trazido de fora deveria servir de versão anterior: $out6"
    $pdf6 = @('-Kind', 'extraction', '-Id', (& $idAt $o7 'norma-v2.pdf'), '-PreviousPath', 'norma-v1.pdf')
    Assert-Refused (Invoke-Pass $r6 'Record' ($pdf6 + @('-OldInputPath', (Write-Input $r6 'o.txt' 'x')))) 'também lê a versão anterior' 'texto de fora para versão anterior legível'
    [void](Invoke-Pass $r6 'Record' $pdf6)
    Assert-True ((& $shown $o7 'norma-v2.pdf') -match 'versão anterior com páginas sem texto, talvez escaneadas: 4') 'página sem texto na versão anterior deveria ser avisada.'
  }
  $o8 = Invoke-Pass $r6 'Open' @('-Phase1JsonPath', $p6, '-Replace', '-ImportFrom', $o7.json.passId, '-RecordName', 'par.bin')
  Assert-True ($o8.exit -eq 0 -and $o8.json.importedToConfirm -eq 0) "comparação com arquivo apontado agora como registro não deveria ser aproveitada: $($o8.stdout)"
  $o8 = Invoke-Pass $r6 'Open' @('-Phase1JsonPath', $p6, '-Replace', '-ImportFrom', $o7.json.passId)
  Assert-True ($o8.json.importedToConfirm -eq 1 -and @($o8.json.recordsByNameOnly) -ccontains 'Atas/velha.md') "sem mudança, o estudo deveria ser aproveitado: $($o8.stdout)"
  [System.IO.File]::WriteAllBytes((Join-Path $r6 'par.bin'), [byte[]](0, 9))
  [void](New-XpzPrePushSelfTestCommit -Root $r6 -Message 'par mudou')
  $o9 = Invoke-Pass $r6 'Open' @('-Phase1JsonPath', (Write-Phase1 $r6 'base-ref'), '-Replace', '-ImportFrom', $o8.json.passId)
  Assert-True ($o9.exit -eq 0 -and $o9.json.importedToConfirm -eq 0) "estudo comparado com arquivo que mudou não deveria ser aproveitado: $($o9.stdout)"

  # ---------- Registro de fechamento dentro de ZIP ----------
  $r7 = New-XpzPrePushSelfTestRepo -Slug 'closure7'; $repos.Add($r7)
  Set-XpzPrePushSelfTestFile $r7 '.gitignore' "Temp/`n"
  $record7 = 'Revisoes/Revisao-Fechamento-1.1-Perguntas-e-Respostas.md'
  Set-XpzPrePushSelfTestFile $r7 $record7 "CONCLUSAO-SECRETA antiga`n"
  Set-XpzPrePushSelfTestFile $r7 'Atas/reuniao.md' "CONCLUSAO-SECRETA da ata`n"
  Write-Zip (Join-Path $r7 'mudado.zip') ([ordered]@{ 'x.txt' = 'um' })
  [void](New-XpzPrePushSelfTestCommit -Root $r7 -Message 'base')
  & git -C $r7 branch base-ref
  Write-Zip (Join-Path $r7 'misto.zip') ([ordered]@{
      'leia.txt' = 'VISIVEL'; $record7 = 'CONCLUSAO-SECRETA a'; "kb/$($record7.Replace('1.1', '1.2'))" = 'CONCLUSAO-SECRETA b'
      'Revisao-Fechamento-1.3-Perguntas-e-Respostas.md' = 'CONCLUSAO-SECRETA c'; 'outro-nome.md' = "CONCLUSAO-SECRETA antiga`r`n" })
  # Entrada igual a arquivo do delta: só citada enquanto os dois forem iguais.
  Set-XpzPrePushSelfTestFile $r7 'manual.txt' 'MANUAL-NO-ZIP'
  foreach ($name in 'nota.txt', 'z-copia.txt') { Set-XpzPrePushSelfTestFile $r7 $name 'NOTA-COPIADA' }
  Write-Zip (Join-Path $r7 'com-copia.zip') ([ordered]@{ 'manual.txt' = 'MANUAL-NO-ZIP' })
  Write-Zip (Join-Path $r7 'so-registro.zip') ([ordered]@{ $record7 = 'CONCLUSAO-SECRETA' })
  Write-Zip (Join-Path $r7 'ata.zip') ([ordered]@{ 'Atas/reuniao.md' = 'CONCLUSAO-SECRETA nova'; 'outra/reuniao.md' = 'HOMONIMO' })
  Write-Zip (Join-Path $r7 'com-binario.zip') ([ordered]@{ $record7 = 'CONCLUSAO-SECRETA'; 'dado.bin' = "a`0b" })
  Write-Zip (Join-Path $r7 'mudado.zip') ([ordered]@{ 'x.txt' = 'dois'; $record7 = 'CONCLUSAO-SECRETA' })
  [void](New-XpzPrePushSelfTestCommit -Root $r7 -Message 'delta')
  $p7 = Write-Phase1 $r7 'base-ref'
  $open7 = { param([string[]]$Extra) Invoke-Pass $r7 'Open' (@('-Phase1JsonPath', $p7) + $Extra) }
  $shown7 = {
    param($Pass)
    $dir7 = Join-Path $r7 "Temp/xpz-pre-push/fechamento/$($Pass.json.passId)"
    $map = @{}
    foreach ($c in ([System.IO.File]::ReadAllText((Join-Path $dir7 'caderno.json')) | ConvertFrom-Json).changes) { $map[$c.path] = if ($c.binary) { "SEM-TEXTO $(@($c.recordEntries) -join ';')" } else { [System.IO.File]::ReadAllText((Join-Path $dir7 "material/$($c.id).txt")) } }
    return $map
  }
  $first7 = & $open7 @()
  Assert-True ($first7.exit -eq 0) "abertura com ZIP que traz registro falhou: $($first7.stdout)"
  $zips = & $shown7 $first7
  $mixed = $zips['misto.zip']
  Assert-True ($mixed -match 'VISIVEL' -and $mixed -notmatch 'CONCLUSAO-SECRETA' -and [regex]::Matches($mixed, 'registro de fechamento, só pelo nome').Count -eq 4 -and $mixed -match '4 registro\(s\)') "registro dentro de ZIP deveria sair só pelo nome: $mixed"
  Assert-True ($zips['so-registro.zip'] -match 'só pelo nome' -and $zips['so-registro.zip'] -notmatch 'CONCLUSAO-SECRETA') "ZIP só com registro deveria trazer só o nome: $($zips['so-registro.zip'])"
  foreach ($name in 'com-binario.zip', 'mudado.zip') { Assert-True ($zips[$name] -eq "SEM-TEXTO $record7") "$name deveria guardar a entrada a não extrair: $($zips[$name])" }
  Assert-True ($zips['ata.zip'] -match 'CONCLUSAO-SECRETA nova') 'sem o aviso do responsável, a ata não seria reconhecida como registro.'
  # O agente recebe o aviso no próprio trecho; ao apontar a ata, o estudo do ZIP dela não volta.
  $warned = 0
  $study7 = New-Study $r7
  $current = (Invoke-Pass $r7 'Next').stdout
  for ($guard = 0; $guard -lt 16 -and $current -match 'mudança M\d+ de'; $guard++) {
    $p = Read-Piece $current
    if ($current -match 'Record -Kind extraction') {
      Assert-True ($current -match "não extrair nem abrir: $([regex]::Escape($record7))") "$($p.path) deveria dizer que entrada não extrair: $current"
      $warned++
      $extra = if ($p.path -eq 'mudado.zip') { @('-OldInputPath', (Write-Input $r7 'o.txt' 'um')) } else { @() }
      $done = Invoke-Pass $r7 'Record' (@('-Kind', 'extraction', '-Id', $p.id, '-InputPath', (Write-Input $r7 'n.txt' 'dois')) + $extra)
      Assert-True ($done.exit -eq 0) "extração de $($p.path) falhou: $($done.stdout)"
    } else { [void](Complete-Piece $r7 $p $study7) }
    $current = (Invoke-Pass $r7 'Next').stdout
  }
  Assert-True ($warned -eq 2 -and $current -match 'todas as mudanças têm estudo') "percurso dos ZIPs deveria chegar ao fim com dois avisos; obtido $warned`: $current"
  $second7 = & $open7 @('-Replace', '-ImportFrom', $first7.json.passId, '-RecordName', 'Atas/reuniao.md')
  $zips = & $shown7 $second7
  Assert-True ($zips['ata.zip'] -match 'HOMONIMO' -and $zips['ata.zip'] -notmatch 'CONCLUSAO-SECRETA' -and $second7.json.importedToConfirm -eq 8) "registro apontado pelo responsável deveria sair só pelo nome dentro do ZIP, sem aproveitar o estudo dele: $($second7.stdout) $($zips['ata.zip'])"
  Set-XpzPrePushSelfTestFile $r7 'manual.txt' 'MANUAL-MUDADO'
  Set-XpzPrePushSelfTestFile $r7 'nota.txt' 'NOTA-MUDADA'
  [void](New-XpzPrePushSelfTestCommit -Root $r7 -Message 'manual mudou')
  $p7 = Write-Phase1 $r7 'base-ref'
  $third7 = & $open7 @('-Replace', '-ImportFrom', $second7.json.passId)
  $third = & $shown7 $third7
  $after = "$($third['com-copia.zip']) $($third['z-copia.txt'])"
  Assert-True ($zips['com-copia.zip'] -match 'mesmo conteúdo de manual\.txt' -and $after -match 'MANUAL-NO-ZIP' -and $zips['z-copia.txt'] -match 'mesmo conteúdo de nota\.txt' -and $after -match 'NOTA-COPIADA' -and $third7.json.importedToConfirm -eq 4) "estudo de ZIP ou de cópia cujo trecho mudou não deveria ser aproveitado: $($third7.stdout) $after"

  'XPZ_KB_CLOSURE_PASS_SELFTEST_OK'
}
finally {
  foreach ($r in $repos) { Remove-Item -LiteralPath $r -Recurse -Force -ErrorAction SilentlyContinue }
}

exit 0
