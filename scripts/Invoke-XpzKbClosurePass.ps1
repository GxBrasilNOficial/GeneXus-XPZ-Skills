#requires -Version 7.4

<#
.SYNOPSIS
  Caderno em disco da primeira passada do fechamento de versão de uma pasta paralela
  de KB GeneXus (skill xpz-kb-parallel-pre-push, roteiro fechamento-de-versao.md).

.DESCRIPTION
  Divide o delta BaseRef..HEAD em mudanças, entrega cada uma em trechos e guarda o
  estudo de cada mudança e o parecer, para que um resumo de contexto não obrigue a
  recomeçar. Tudo fica em <RepoRoot>/Temp/xpz-pre-push/fechamento/<passada>/.

  Comandos:
    Status  Diz se há passada aberta, o que falta e o próximo passo. Confere se HEAD e
            base ainda são os da passada. Não faz fetch.
    Open    Cria a passada a partir do JSON da Fase 1 (-Phase1JsonPath). Dele usa só a
            base, os hashes e os nomes dos registros de fechamento (com o padrão que os
            reconhece). Informa o tamanho.
    Next    Entrega o próximo trecho, em texto. Sem gravação, devolve o mesmo. -Id
            reabre uma mudança já estudada; -View mostra estudos, notas, parecer ou
            suspeitas já gravados. Estudos aproveitados de outra passada
            vêm no fim, numa lista só, com o que os commits mudaram desde então.
    Record  Grava estudo, notas, texto extraído, parte do parecer, confirmação do
            confronto ou encerramento. Durante o estudo, já devolve o trecho seguinte.

  Mudança: em XML de objeto, cada Sub, Event ou corpo de Source alterado é uma mudança e
  aparece por inteiro; o restante do arquivo é outra, mostrada em diff. Arquivo novo,
  removido e texto extraído aparecem por inteiro. Toda linha alterada pertence a
  exatamente uma mudança.

  Conteúdo repetido não é entregue duas vezes, fora de XML de objeto e de código: arquivo
  novo igual a outro, ou versão nova de outro que o Git reconheça, traz o nome do par e só
  a diferença; ZIP novo traz só o que não for igual a arquivo do próprio delta. Os pares
  saem no parecer.

  Registros de fechamento, e arquivo novo que o Git aponte como renome de um deles,
  aparecem só pelo nome, também dentro de ZIP; o conteúdo deles nunca é mostrado. No ZIP que
  o script não consiga abrir inteiro, o trecho diz ao agente que entradas não extrair.

  Cada trecho traz três códigos (início, meio e fim), pedidos pelo Record. Eles detectam
  saída cortada; não provam leitura. O script garante que nenhuma mudança foi esquecida
  e que há registro do estudo; não garante a qualidade do julgamento.

  Saída: JSON em Status, Open e Record; texto em Next. Quando o Record devolve o trecho
  seguinte, o JSON vem numa linha só e o texto do trecho logo abaixo. Do mesmo modo, a
  confirmação do confronto, e o Status com o confronto em andamento, trazem abaixo do JSON
  as seções «Confrontar com o registro anterior» e «Registrar as decisões» do roteiro.
  O verdict-final confere, só pelo nome, se já existe o registro da versão em revisão e
  escolhe a pergunta final do parecer. Sem registro, Record -Kind confront grava a
  confirmação do responsável para seguir às decisões, sem comparação.
  O verdict-final é recusado enquanto houver parte de Next -View studies não entregue depois
  do último estudo; o close, enquanto houver dúvida do parecer sem suspicion que cite a
  mudança em -Id, salvo se o código mudou. As duas travas garantem o passo, não a qualidade.
  Recusa sai em JSON com
  status=refused. EXIT: 0 ok, 1 recusa ou erro.

.PARAMETER RepoRoot
  Raiz da pasta paralela da KB (default: diretório de trabalho atual).

.PARAMETER Phase1JsonPath
  Open: arquivo com a saída JSON de Invoke-XpzKbParallelPrePushPhase1.ps1.

.PARAMETER ImportFrom
  Open: passada de onde importar os estudos das mudanças com trecho idêntico.

.PARAMETER ImportAuthorized
  Open: o responsável autorizou importar de passada cujo parecer já tinha saído.

.PARAMETER Replace
  Open: encerra a passada aberta (ou todas, se houver mais de uma) e começa outra.

.PARAMETER RecordName
  Open: caminhos que o responsável identificou como registro de fechamento, dentro ou
  fora do delta, separados por '|'.
  Record -Kind verdict-final: caminho esperado, a partir da raiz, do registro da versão em
  revisão, mesmo que ainda não exista. Registro de versão anterior não serve.

.PARAMETER Id
  Next/Record: identificador da mudança (ex.: M012). Em suspicion, a mudança, ou as mudanças
  separadas por vírgula, cujas dúvidas o resultado responde; ao regravar com o mesmo -Text,
  sem -Id, valem as já citadas.

.PARAMETER Part
  Next: trecho a mostrar com -Id ou -View. Record: trecho estudado; em verdict-part,
  parte do parecer a substituir.

.PARAMETER View
  Next: studies, notes, verdict ou suspicions.

.PARAMETER Kind
  Record: study, confirm-study, notes, extraction, impossible, verdict-part,
  verdict-final, confront, suspicion, continue ou close. confirm-study vai sem -Id e
  confirma de uma vez os estudos aproveitados; em -Text, a justificativa.

.PARAMETER Codes
  Record: os três códigos do trecho, separados por vírgula, entre aspas.

.PARAMETER InputPath
  Record: arquivo UTF-8 com o conteúdo. Em study, JSON com whatChanged, why,
  whoIsAffected, whatCouldBreak (textos), consulted (lista; vazia se nada foi
  consultado) e, opcional, doubts (lista).

.PARAMETER OldInputPath
  Record -Kind extraction: texto da versão anterior. Obrigatório em binário modificado;
  em binário novo, vai junto com -PreviousPath. O trecho mostra só a diferença.

.PARAMETER PreviousPath
  Record -Kind extraction: caminho, no repositório, do arquivo de que o binário novo é
  uma versão mais nova.
  Planilha .xlsx/.xlsm e PDF com texto: o próprio script lê as duas versões; não informar
  -InputPath nem -OldInputPath (esta, só se a versão anterior do PDF não puder ser lida;
  nunca há recusa por a comparação não reduzir o texto). No PDF, o texto riscado sai como
  [riscado: ...]; isso usa Python 3 com pdfplumber. Sem eles, vale o texto extraído por
  outra ferramenta.

.PARAMETER SameAs
  Record -Kind study: mudança já estudada cujo estudo vale também para esta.

.PARAMETER Text
  Record: texto curto (motivo, título da parte ou assunto da suspeita). Em notes, a
  própria nota, no lugar de -InputPath. Em extraction com -InputPath, motivo para receber
  o texto novo inteiro quando ele passa de 8 mil caracteres e a comparação não o reduz.

.EXAMPLE
  Invoke-XpzKbClosurePass.ps1 Status -RepoRoot C:\KBs\Gx_Exemplo

.EXAMPLE
  Invoke-XpzKbClosurePass.ps1 Record -RepoRoot C:\KBs\Gx_Exemplo -Kind study -Id M003 -Part 1 -Codes "1a2b,3c4d,5e6f" -InputPath estudo.json
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory, Position = 0)]
  [ValidateSet('Status', 'Open', 'Next', 'Record')]
  [string]$Command,
  [string]$RepoRoot = (Get-Location).Path,
  [string]$Phase1JsonPath,
  [string]$ImportFrom,
  [switch]$ImportAuthorized,
  [switch]$Replace,
  [string]$RecordName,
  [string]$Id,
  [int]$Part = 0,
  [ValidateSet('studies', 'notes', 'verdict', 'suspicions')]
  [string]$View,
  [ValidateSet('study', 'confirm-study', 'notes', 'extraction', 'impossible', 'verdict-part', 'verdict-final', 'confront', 'suspicion', 'continue', 'close')]
  [string]$Kind,
  [string]$Codes,
  [string]$InputPath,
  [string]$OldInputPath,
  [string]$PreviousPath,
  [string]$SameAs,
  [string]$Text
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }

. (Join-Path $PSScriptRoot 'XpzAtomicTextWriteSupport.ps1')
. (Join-Path $PSScriptRoot 'GeneXusPythonPrerequisite.ps1')

# Um trecho cabe com folga na saída das ferramentas de agente (a menor medida mostra
# cerca de 10 mil caracteres, com o cabeçalho, e corta o meio). Linha maior que o
# segmento é dividida, sem perder texto.
$pieceChars = 8000
$segmentChars = 1500
$stopAfterStatus = 3
$replacedBy = 'substituída por '
$guideFirst = 'antes de abrir o registro, ler as seções do roteiro reproduzidas abaixo; '
$guideAgain = 'o confronto já está em andamento e as seções do roteiro estão reproduzidas abaixo; '
$guideFirstNoRecord = 'antes de tratar as dúvidas, ler as seções do roteiro reproduzidas abaixo; '
$guideAgainNoRecord = 'as decisões já estão em andamento e as seções do roteiro estão reproduzidas abaixo; '
$literalQuestion = 'Posso agora consultar o registro anterior e confrontar as decisões com esta primeira passada?'
$seenRecordQuestion = 'O registro desta versão já foi consultado na passada anterior. Posso agora retomar as decisões dela e confrontá-las com este parecer?'
$noRecordQuestion = 'Não há registro anterior desta versão. Posso seguir para as decisões desta primeira passada e, no fim, propor o texto do registro?'

$RepoRoot = [System.IO.Path]::GetFullPath($PSCmdlet.GetUnresolvedProviderPathFromPSPath($RepoRoot))
$passesRoot = Join-Path $RepoRoot 'Temp/xpz-pre-push/fechamento'
$utf8 = [System.Text.UTF8Encoding]::new($false, $true)

class ClosureRefusal : System.Exception { ClosureRefusal([string]$m) : base($m) { } }
function Deny { param([string]$Reason) throw [ClosureRefusal]::new($Reason) }

# ---- Git ----
function Invoke-GitBytes {
  param([string[]]$Arguments, [string]$WorkDir = $RepoRoot, [int[]]$OkExit = @(0))
  $psi = [System.Diagnostics.ProcessStartInfo]::new('git')
  $psi.WorkingDirectory = $WorkDir
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false
  foreach ($a in $Arguments) { $psi.ArgumentList.Add($a) }
  $proc = [System.Diagnostics.Process]::Start($psi)
  $errTask = $proc.StandardError.ReadToEndAsync()
  $buffer = [System.IO.MemoryStream]::new()
  $proc.StandardOutput.BaseStream.CopyTo($buffer)
  $proc.WaitForExit()
  if ($proc.ExitCode -notin $OkExit) {
    throw "git $($Arguments[0]) falhou (exit $($proc.ExitCode)): $($errTask.Result.Trim())"
  }
  return , $buffer.ToArray()
}
function Invoke-GitText {
  param([string[]]$Arguments, [string]$WorkDir = $RepoRoot, [int[]]$OkExit = @(0))
  return [System.Text.Encoding]::UTF8.GetString((Invoke-GitBytes -Arguments $Arguments -WorkDir $WorkDir -OkExit $OkExit))
}
function Resolve-Commit {
  param([string]$Ref)
  return (Invoke-GitText -Arguments @('rev-parse', '--verify', '--quiet', "$Ref^{commit}") -OkExit @(0, 1, 128)).Trim()
}

function Get-Delta {
  # Entradas do intervalo, com os registros de fechamento separados só por nome.
  param([string]$Base, [string]$Head, [string]$RecordPattern, [string[]]$KnownRecords)
  $tokens = @((Invoke-GitText -Arguments @('diff', '--raw', '-z', '--no-renames', '--no-abbrev', $Base, $Head)).Split([char]0))
  $entries = [System.Collections.Generic.List[object]]::new()
  for ($i = 0; $i + 1 -lt $tokens.Count; $i += 2) {
    $f = $tokens[$i].TrimStart(':').Split(' ')
    $entries.Add([pscustomobject]@{ path = $tokens[$i + 1]; oldMode = $f[0]; newMode = $f[1]; oldBlob = $f[2]; newBlob = $f[3]; status = $f[4].Substring(0, 1) })
  }
  $records = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
  # Também os de fora do delta: nenhum deles pode servir de par.
  foreach ($k in $KnownRecords) { if ($k) { [void]$records.Add($k) } }
  foreach ($e in $entries) {
    if ([regex]::IsMatch($e.path, $RecordPattern) -or $KnownRecords -contains $e.path) { [void]$records.Add($e.path) }
  }
  $removedRecords = @($entries | Where-Object { $_.status -eq 'D' -and $records.Contains($_.path) })
  $renameUnresolved = $false
  if ($removedRecords.Count -gt 0) {
    $matched = 0
    $t = @((Invoke-GitText -Arguments @('diff', '--name-status', '-z', '-M', '-l0', '--diff-filter=R', $Base, $Head)).Split([char]0))
    for ($i = 0; $i + 2 -lt $t.Count; $i += 3) {
      if ($records.Contains($t[$i + 1])) { [void]$records.Add($t[$i + 2]); $matched++ }
    }
    $renameUnresolved = $matched -lt $removedRecords.Count
  }
  $files = @($entries | Where-Object { -not $records.Contains($_.path) })
  $signature = @($files | ForEach-Object { "$($_.path)|$($_.oldMode)|$($_.newMode)|$($_.oldBlob)|$($_.newBlob)" }) -join "`n"
  return [pscustomobject]@{
    files            = $files
    records          = @($records | Sort-Object)
    renameUnresolved = $renameUnresolved
    signature        = (Get-Sha256 $signature)
  }
}

function Get-LocalChanges {
  param([string[]]$Paths)
  $set = [System.Collections.Generic.HashSet[string]]::new([string[]]@($Paths), [System.StringComparer]::Ordinal)
  $raw = Invoke-GitText -Arguments @('status', '--porcelain', '-z', '--no-renames', '--untracked-files=all')
  return @($raw.Split([char]0) | Where-Object { $_.Length -gt 3 } | ForEach-Object { $_.Substring(3) } | Where-Object { $set.Contains($_) } | Sort-Object -Unique)
}

# ---- Texto e trechos ----
function Get-Sha256 {
  param([AllowEmptyString()][string]$Value)
  return [System.Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData([System.Text.Encoding]::UTF8.GetBytes($Value))).ToLowerInvariant()
}

function ConvertFrom-Blob {
  # Devolve o texto do blob, ou $null quando é binário.
  param([byte[]]$Bytes)
  if ($Bytes.Length -ge 2 -and (($Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) -or ($Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF))) {
    $enc = if ($Bytes[0] -eq 0xFF) { [System.Text.Encoding]::Unicode } else { [System.Text.Encoding]::BigEndianUnicode }
    return $enc.GetString($Bytes, 2, $Bytes.Length - 2)
  }
  if ([System.Array]::IndexOf($Bytes, [byte]0) -ge 0) { return $null }
  if ($Bytes.Length -ge 5 -and [System.Text.Encoding]::ASCII.GetString($Bytes, 0, 5) -eq '%PDF-') { return $null }
  try { return $utf8.GetString($Bytes).TrimStart([char]0xFEFF) } catch { }
  $latin = [System.Text.Encoding]::Latin1.GetString($Bytes)
  if ([regex]::IsMatch($latin, '[\x01-\x08\x0E-\x1F]')) { return $null }
  return $latin
}

function Split-Lines {
  param([AllowEmptyString()][string]$Value)
  if ($Value.Length -eq 0) { return , [string[]]@() }
  $lines = $Value.Split("`n")
  if ($lines[-1].Length -eq 0) { $lines = $lines[0..($lines.Count - 2)] }
  return , [string[]]$lines
}

function Add-DisplayLine {
  param([System.Collections.Generic.List[string]]$List, [string]$Mark, [string]$Number, [AllowEmptyString()][string]$Value)
  $v = $Value
  if ($v.EndsWith("`r")) { $v = $v.Substring(0, $v.Length - 1) }
  $v = $v.Replace("`r", [string][char]0x240D)
  $prefix = '{0}{1,6} ' -f $Mark, $Number
  $pos = 0
  do {
    $len = [Math]::Min($segmentChars, $v.Length - $pos)
    if ($pos + $len -lt $v.Length -and [char]::IsHighSurrogate($v[$pos + $len - 1])) { $len-- }
    $List.Add($prefix + $v.Substring($pos, $len))
    $pos += $len
    $prefix = '{0}{1,6} ' -f $Mark, '>>'
  } while ($pos -lt $v.Length)
}

function Split-Pieces {
  param([AllowEmptyCollection()][AllowEmptyString()][string[]]$Lines)
  $pieces = [System.Collections.Generic.List[object]]::new()
  $current = [System.Collections.Generic.List[string]]::new()
  $size = 0
  foreach ($line in $Lines) {
    if ($current.Count -gt 0 -and $size + $line.Length + 1 -gt $pieceChars) {
      $pieces.Add($current.ToArray()); $current.Clear(); $size = 0
    }
    $current.Add($line); $size += $line.Length + 1
  }
  if ($current.Count -gt 0) { $pieces.Add($current.ToArray()) }
  return , $pieces
}

function Get-CodeUnitKeys {
  # Para cada linha do XML, a unidade de código a que pertence ('' fora de código).
  # Sub/Event sem fim reconhecido fica no corpo: contexto maior, nunca menor.
  param([AllowEmptyCollection()][AllowEmptyString()][string[]]$Lines)
  $keys = [string[]]::new($Lines.Count)
  for ($i = 0; $i -lt $keys.Count; $i++) { $keys[$i] = '' }
  $seen = @{}
  $partType = ''
  $open = '<Source><![CDATA['
  $i = 0
  while ($i -lt $Lines.Count) {
    $m = [regex]::Match($Lines[$i], '<Part type="([^"]+)"')
    if ($m.Success) { $partType = $m.Groups[1].Value }
    $at = $Lines[$i].IndexOf($open, [System.StringComparison]::Ordinal)
    if ($at -lt 0) { $i++; continue }
    $code = [System.Collections.Generic.List[string]]::new()
    $code.Add($Lines[$i].Substring($at + $open.Length))
    $end = $i
    while ($code[-1].IndexOf(']]>', [System.StringComparison]::Ordinal) -lt 0 -and $end + 1 -lt $Lines.Count) {
      $end++; $code.Add($Lines[$end])
    }
    $cut = $code[-1].IndexOf(']]>', [System.StringComparison]::Ordinal)
    if ($cut -ge 0) { $code[$code.Count - 1] = $code[-1].Substring(0, $cut) }
    $firstText = $code | Where-Object { $_.Trim().Length -gt 0 } | Select-Object -First 1
    if ($firstText -and -not $firstText.TrimStart().StartsWith('<')) {
      $seen["part:$partType"] = 1 + [int]$seen["part:$partType"]
      $src = "[Part $partType #$($seen["part:$partType"])]"
      for ($j = 0; $j -lt $code.Count; $j++) { $keys[$i + $j] = "corpo $src" }
      $j = 0
      while ($j -lt $code.Count) {
        $s = [regex]::Match($code[$j], '^\s*(Sub|Event)\b\s*(.*?)\s*(//.*)?$', 'IgnoreCase')
        if (-not $s.Success) { $j++; continue }
        $word = $s.Groups[1].Value
        $k = $j + 1
        while ($k -lt $code.Count -and -not [regex]::IsMatch($code[$k], "^\s*(End$word|Sub|Event)\b", 'IgnoreCase')) { $k++ }
        if ($k -ge $code.Count -or -not [regex]::IsMatch($code[$k], "^\s*End$word\b", 'IgnoreCase')) { $j++; continue }
        $name = "$word $($s.Groups[2].Value) $src"
        $seen[$name] = 1 + [int]$seen[$name]
        if ($seen[$name] -gt 1) { $name += " ($($seen[$name]))" }
        for ($n = $j; $n -le $k; $n++) { $keys[$i + $n] = $name }
        $j = $k + 1
      }
    }
    $i = $end + 1
  }
  return , $keys
}

function Get-FullDiff {
  # Diff com o arquivo inteiro de contexto, fora do repositório para que atributos e
  # conversões de fim de linha da KB não interfiram.
  param([AllowEmptyString()][string]$OldText, [AllowEmptyString()][string]$NewText)
  $dir = [System.IO.Directory]::CreateTempSubdirectory('xpz-fechamento-').FullName
  try {
    [System.IO.File]::WriteAllText((Join-Path $dir 'a'), $OldText, $utf8)
    [System.IO.File]::WriteAllText((Join-Path $dir 'b'), $NewText, $utf8)
    $raw = Invoke-GitText -WorkDir $dir -OkExit @(0, 1) -Arguments @('-c', 'core.autocrlf=false', 'diff', '--no-index', '--text', '--no-color', '--no-ext-diff', '--no-textconv', '--unified=1000000000', 'a', 'b')
  } finally { [System.IO.Directory]::Delete($dir, $true) }
  $rows = [System.Collections.Generic.List[object]]::new()
  $old = 0; $new = 0; $inHunk = $false
  foreach ($line in (Split-Lines $raw)) {
    if (-not $inHunk) { if ($line.StartsWith('@@')) { $inHunk = $true }; continue }
    $mark = if ($line.Length -gt 0) { [string]$line[0] } else { ' ' }
    if ($mark -eq '\') { $rows[$rows.Count - 1].noEol = $true; continue }
    if ($mark -ne '+') { $old++ }
    if ($mark -ne '-') { $new++ }
    $rows.Add([pscustomobject]@{ mark = $mark; old = $old; new = $new; text = $(if ($line.Length -gt 0) { $line.Substring(1) } else { '' }); unit = ''; noEol = $false })
  }
  return , $rows
}

function Set-RowUnits {
  param([System.Collections.Generic.List[object]]$Rows)
  $oldRows = [System.Collections.Generic.List[object]]::new(); $oldLines = [System.Collections.Generic.List[string]]::new()
  $newRows = [System.Collections.Generic.List[object]]::new(); $newLines = [System.Collections.Generic.List[string]]::new()
  foreach ($r in $Rows) {
    if ($r.mark -ne '+') { $oldRows.Add($r); $oldLines.Add($r.text) }
    if ($r.mark -ne '-') { $newRows.Add($r); $newLines.Add($r.text) }
  }
  $oldKeys = Get-CodeUnitKeys $oldLines.ToArray()
  $newKeys = Get-CodeUnitKeys $newLines.ToArray()
  $current = [System.Collections.Generic.HashSet[string]]::new([string[]]$newKeys, [System.StringComparer]::OrdinalIgnoreCase)
  for ($i = 0; $i -lt $newRows.Count; $i++) { $newRows[$i].unit = $newKeys[$i] }
  # Unidade renomeada: linhas mantidas ligam o nome antigo ao novo.
  $renamed = @{}
  for ($i = 0; $i -lt $oldRows.Count; $i++) {
    if ($oldRows[$i].mark -eq ' ' -and $oldKeys[$i] -and $oldRows[$i].unit -and $oldRows[$i].text.Trim() -and -not $renamed.ContainsKey($oldKeys[$i])) { $renamed[$oldKeys[$i]] = $oldRows[$i].unit }
  }
  for ($i = 0; $i -lt $oldRows.Count; $i++) {
    if ($oldRows[$i].mark -ne '-') { continue }
    $key = $oldKeys[$i]
    if ($key -and -not $current.Contains($key) -and $renamed.ContainsKey($key)) { $key = $renamed[$key] }
    $oldRows[$i].unit = $key
  }
}

function ConvertTo-WholeMaterial {
  param([string]$Mark, [AllowEmptyString()][string]$Value)
  $display = [System.Collections.Generic.List[string]]::new()
  $n = 0
  foreach ($line in (Split-Lines $Value)) { $n++; Add-DisplayLine $display $Mark "$n" $line }
  if ($n -eq 0) { $display.Add('[arquivo vazio]') }
  return [pscustomobject]@{ lines = $display.ToArray(); hash = (Get-Sha256 "$Mark`n$Value") }
}

function ConvertTo-RowsMaterial {
  # $Whole: todas as linhas da unidade. Senão, só as alteradas, com 3 linhas ao redor.
  param([object[]]$Rows, [switch]$Whole, [string]$Note)
  $display = [System.Collections.Generic.List[string]]::new()
  $identity = [System.Text.StringBuilder]::new()
  if ($Note) { $display.Add($Note); [void]$identity.AppendLine($Note) }
  $keep = [bool[]]::new($Rows.Count)
  for ($i = 0; $i -lt $Rows.Count; $i++) {
    if ($Whole) { $keep[$i] = $true; continue }
    if ($Rows[$i].mark -eq ' ' -or $Rows[$i].unit) { continue }
    for ($k = [Math]::Max(0, $i - 3); $k -le [Math]::Min($Rows.Count - 1, $i + 3); $k++) {
      if ($Rows[$k].mark -eq ' ' -or -not $Rows[$k].unit) { $keep[$k] = $true }
    }
  }
  $previous = -1
  for ($i = 0; $i -lt $Rows.Count; $i++) {
    if (-not $keep[$i]) { continue }
    if (-not $Whole -and $previous -ge 0 -and $i -ne $previous + 1) { $display.Add('...') }
    $previous = $i
    $r = $Rows[$i]
    $number = if ($r.mark -eq '-') { $r.old } else { $r.new }
    $value = $r.text
    [void]$identity.Append($r.mark).AppendLine($value)
    if ($r.noEol) { $value = $value.TrimEnd("`r") + ' [sem quebra de linha no fim do arquivo]'; [void]$identity.AppendLine('\') }
    if ($r.mark -eq ' ' -and -not $Whole -and $value.Length -gt 400) {
      $value = "[linha não alterada, de $($value.Length) caracteres; abrir o objeto se for preciso]"
    }
    Add-DisplayLine $display $r.mark "$number" $value
  }
  return [pscustomobject]@{ lines = $display.ToArray(); hash = (Get-Sha256 $identity.ToString()) }
}

function ConvertTo-PairMaterial {
  # Texto novo mostrado como diferença em relação a outro. Se a diferença não for menor
  # que o texto inteiro, vale o texto inteiro ($null).
  param([AllowEmptyString()][string]$OldText, [AllowEmptyString()][string]$NewText, [string]$Note, [string]$EqualNote = '[texto igual; a diferença é só de codificação ou quebra de linha]')
  $rows = Get-FullDiff $OldText.Replace("`r`n", "`n") $NewText.Replace("`r`n", "`n")
  if ($rows.Count -eq 0) { return [pscustomobject]@{ lines = @($Note, $EqualNote) } }
  $w = ConvertTo-RowsMaterial -Rows $rows.ToArray() -Note $Note
  $size = 0
  foreach ($l in $w.lines) { $size += $l.Length }
  if ($size -ge $NewText.Length) { return $null }
  return $w
}

function Get-ContentKey {
  # Identidade do conteúdo; em texto, sem contar a quebra de linha.
  param([byte[]]$Bytes)
  $value = ConvertFrom-Blob $Bytes
  if ($null -ne $value) { return 't' + (Get-Sha256 $value.Replace("`r`n", "`n")) }
  return 'b' + [System.Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($Bytes))
}

function Get-RecordIndex {
  # Como reconhecer um registro de fechamento dentro de ZIP: padrão, caminhos, nomes e conteúdo
  # (só a marca dele, para comparar) dos registros da base e do HEAD.
  param([object]$Delta, [string]$Base, [string]$Head, [string]$RecordPattern)
  $index = @{ pattern = $RecordPattern; paths = @{}; leaves = @{}; keys = @{} }
  foreach ($path in @($Delta.records)) { $index.paths[$path] = $true }
  foreach ($sha in @($Base, $Head)) {
    foreach ($line in (Invoke-GitText -Arguments @('ls-tree', '-r', '-z', $sha)).Split([char]0)) {
      $tab = $line.IndexOf("`t")
      if ($tab -lt 0) { continue }
      $path = $line.Substring($tab + 1)
      $byPattern = [regex]::IsMatch($path, $RecordPattern)
      if (-not $byPattern -and @($Delta.records) -cnotcontains $path) { continue }
      $index.paths[$path] = $true
      # Nome comum, como o de um registro só apontado pelo responsável, não basta sem a pasta.
      if ($byPattern) { $index.leaves[$path.Split('/')[-1]] = $true }
      $f = $line.Substring(0, $tab).Split(' ')
      if ($f[1] -eq 'blob') { $index.keys[(Get-ContentKey (Invoke-GitBytes -Arguments @('cat-file', 'blob', $f[2])))] = $true }
    }
  }
  return $index
}

function Test-RecordEntryName {
  # O ZIP pode ter sido feito de qualquer pasta: vale cada final do caminho, e o nome sozinho.
  param([string]$ZipPath, [string]$EntryName, [hashtable]$RecordIndex)
  $parts = @($EntryName.Replace('\', '/').Split('/') | Where-Object { $_ -and $_ -ne '.' })
  if ($parts.Count -eq 0) { return $false }
  if ($RecordIndex.leaves.ContainsKey($parts[-1]) -or $parts[-1] -match '^Revisao-Fechamento-.+-Perguntas-e-Respostas\.md$') { return $true }
  $folder = if ($ZipPath.Contains('/')) { $ZipPath.Substring(0, $ZipPath.LastIndexOf('/') + 1) } else { '' }
  for ($i = 0; $i -lt $parts.Count; $i++) {
    $tail = $parts[$i..($parts.Count - 1)] -join '/'
    foreach ($candidate in @($tail, "$folder$tail")) {
      if ($RecordIndex.paths.ContainsKey($candidate) -or [regex]::IsMatch($candidate, $RecordIndex.pattern)) { return $true }
    }
  }
  return $false
}

function Get-ZipRecordEntries {
  # Entradas do ZIP que são registro de fechamento, pelo nome ou pelo conteúdo.
  param([byte[]]$Bytes, [string]$ZipPath, [hashtable]$RecordIndex)
  $names = [System.Collections.Generic.List[string]]::new()
  try {
    $total = 0
    $zip = [System.IO.Compression.ZipArchive]::new([System.IO.MemoryStream]::new($Bytes))
    foreach ($entry in $zip.Entries) {
      if ($entry.FullName.EndsWith('/')) { continue }
      if (Test-RecordEntryName $ZipPath $entry.FullName $RecordIndex) { $names.Add($entry.FullName); continue }
      $total += $entry.Length
      if ($total -gt 200MB) { continue }
      try {
        $buffer = [System.IO.MemoryStream]::new()
        $stream = $entry.Open()
        try { $stream.CopyTo($buffer) } finally { $stream.Dispose() }
        if ($RecordIndex.keys.ContainsKey((Get-ContentKey $buffer.ToArray()))) { $names.Add($entry.FullName) }
      } catch { continue } # entrada ilegível (com senha, por exemplo): só o nome foi conferido
    }
  } catch { return $names.ToArray() }
  return $names.ToArray()
}

function ConvertTo-ZipMaterial {
  # ZIP novo: entrada igual a arquivo do delta só é citada; texto diferente vem inteiro;
  # registro de fechamento sai só pelo nome.
  # $null se houver entrada que o script não saiba ler (a extração fica com o agente).
  param([byte[]]$Bytes, [hashtable]$KnownContent, [string[]]$RecordEntries)
  $display = [System.Collections.Generic.List[string]]::new()
  $equal = 0; $shown = 0; $hidden = 0; $total = 0
  try {
    $zip = [System.IO.Compression.ZipArchive]::new([System.IO.MemoryStream]::new($Bytes))
    foreach ($entry in $zip.Entries) {
      if ($entry.FullName.EndsWith('/')) { continue }
      if ($RecordEntries -ccontains $entry.FullName) { $hidden++; $display.Add("[$($entry.FullName): registro de fechamento, só pelo nome; não abrir antes do confronto]"); continue }
      $total += $entry.Length
      if ($total -gt 200MB) { return $null }
      $buffer = [System.IO.MemoryStream]::new()
      $stream = $entry.Open()
      try { $stream.CopyTo($buffer) } finally { $stream.Dispose() }
      $content = $buffer.ToArray()
      $same = $KnownContent[(Get-ContentKey $content)]
      if ($same) { $equal++; $display.Add("[$($entry.FullName): mesmo conteúdo de $same, que é mudança própria nesta passada]"); continue }
      $value = ConvertFrom-Blob $content
      if ($null -eq $value) { return $null }
      $shown++; $display.Add("--- $($entry.FullName)")
      foreach ($l in (ConvertTo-WholeMaterial '+' $value).lines) { $display.Add($l) }
    }
  } catch { return $null }
  if ($equal + $shown + $hidden -eq 0) { return $null }
  $hiddenNote = if ($hidden) { "; $hidden registro(s) de fechamento só pelo nome" } else { '' }
  $display.Insert(0, "[ZIP aberto pelo script: $equal arquivo(s) igual(is) a arquivo do delta, comparado(s) pelo conteúdo; $shown mostrado(s) por inteiro$hiddenNote]")
  return [pscustomobject]@{ lines = $display.ToArray(); summary = "ZIP com $equal arquivo(s) igual(is) a arquivo do delta e $shown mostrado(s) por inteiro$hiddenNote" }
}

function Get-XmlKids {
  # Descendentes pelo caminho de nomes, um nível por nome; vazio se faltar algum.
  param($Element, [string]$Ns, [string[]]$Names)
  $level = @($Element)
  foreach ($local in $Names) {
    $xname = [System.Xml.Linq.XName]::Get($local, $Ns)
    $level = @(foreach ($e in $level) { $e.Elements($xname) })
  }
  return $level
}
function Get-SheetText {
  # Texto de célula ou de sharedString; trecho riscado sai marcado.
  param($Element, [string]$Ns)
  $runs = @(Get-XmlKids $Element $Ns 'r')
  if ($runs.Count -eq 0) { $runs = @($Element) }
  $out = foreach ($run in $runs) {
    $value = -join @(Get-XmlKids $run $Ns 't' | ForEach-Object { $_.Value })
    $strike = Get-XmlKids $run $Ns 'rPr', 'strike' | Select-Object -First 1
    if ($value.Trim() -and (Test-SheetFlag $strike)) { "[riscado: $value]" } else { $value }
  }
  return [regex]::Replace((-join @($out)), '\s*[\r\n]+\s*', ' ').Trim()
}
function Test-SheetFlag {
  param($Element)
  if ($null -eq $Element) { return $false }
  $a = $Element.Attribute('val')
  return ($null -eq $a -or $a.Value -notin @('0', 'false'))
}
function ConvertFrom-Workbook {
  # Planilha .xlsx/.xlsm: abas com linhas { índice da coluna -> texto }. $null se não der para ler.
  param([byte[]]$Bytes)
  try {
    $zip = [System.IO.Compression.ZipArchive]::new([System.IO.MemoryStream]::new($Bytes))
    if (($zip.Entries | Measure-Object -Property Length -Sum).Sum -gt 200MB) { return $null }
    $load = {
      param([string]$Name)
      $entry = $zip.GetEntry($Name)
      if ($null -eq $entry) { return $null }
      $stream = $entry.Open()
      try { return [System.Xml.Linq.XDocument]::Load($stream) } finally { $stream.Dispose() }
    }
    $book = & $load 'xl/workbook.xml'
    if ($null -eq $book) { return $null }
    $ns = $book.Root.Name.NamespaceName
    $name = { param([string]$Local) [System.Xml.Linq.XName]::Get($Local, $ns) }
    $attr = { param($Element, [string]$Local) $a = $Element.Attribute($Local); if ($null -ne $a) { $a.Value } else { '' } }
    $shared = @()
    $doc = & $load 'xl/sharedStrings.xml'
    if ($null -ne $doc) { $shared = @(Get-XmlKids $doc.Root $ns 'si' | ForEach-Object { Get-SheetText $_ $ns }) }
    $strikeStyle = @(); $dateStyle = @()
    $doc = & $load 'xl/styles.xml'
    if ($null -ne $doc) {
      $fonts = @(Get-XmlKids $doc.Root $ns 'fonts', 'font' | ForEach-Object { Test-SheetFlag ($_.Element((& $name 'strike'))) })
      $formats = @{}
      foreach ($f in (Get-XmlKids $doc.Root $ns 'numFmts', 'numFmt')) { $formats[(& $attr $f 'numFmtId')] = [regex]::Replace((& $attr $f 'formatCode'), '"[^"]*"|\[[^\]]*\]|\\.', '') }
      foreach ($x in (Get-XmlKids $doc.Root $ns 'cellXfs', 'xf')) {
        $font = [int]('0' + (& $attr $x 'fontId')); $format = & $attr $x 'numFmtId'
        $strikeStyle += ($font -lt $fonts.Count -and $fonts[$font])
        $dateStyle += ($format -in @('14', '15', '16', '17', '22') -or ($formats.ContainsKey($format) -and [regex]::IsMatch($formats[$format], '[dy]', 'IgnoreCase')))
      }
    }
    $date1904 = @(Get-XmlKids $book.Root $ns 'workbookPr' | Where-Object { (& $attr $_ 'date1904') -in @('1', 'true') }).Count -gt 0
    $targets = @{}
    foreach ($r in (& $load 'xl/_rels/workbook.xml.rels').Root.Elements()) { $targets[(& $attr $r 'Id')] = & $attr $r 'Target' }
    $invariant = [System.Globalization.CultureInfo]::InvariantCulture
    $sheets = [System.Collections.Generic.List[object]]::new()
    foreach ($s in (Get-XmlKids $book.Root $ns 'sheets', 'sheet')) {
      $rid = ($s.Attributes() | Where-Object { $_.Name.LocalName -eq 'id' } | Select-Object -First 1).Value
      $target = $targets[$rid]
      $path = if ($target.StartsWith('/')) { $target.Substring(1) } else { "xl/$target" }
      $doc = & $load $path
      if ($null -eq $doc) { return $null }
      $rows = [System.Collections.Generic.List[object]]::new()
      foreach ($r in (Get-XmlKids $doc.Root $ns 'sheetData', 'row')) {
        $cells = [System.Collections.Generic.SortedDictionary[int, string]]::new()
        $column = 0
        foreach ($c in $r.Elements((& $name 'c'))) {
          $letters = [regex]::Match((& $attr $c 'r'), '^[A-Z]+').Value
          if ($letters) { $column = 0; foreach ($ch in $letters.ToCharArray()) { $column = $column * 26 + ([int]$ch - 64) } } else { $column++ }
          $type = & $attr $c 't'
          $v = $c.Element((& $name 'v'))
          $style = [int]('0' + (& $attr $c 's'))
          $value = if ($type -eq 'inlineStr') { $is = $c.Element((& $name 'is')); if ($null -ne $is) { Get-SheetText $is $ns } else { '' } }
          elseif ($null -eq $v) { '' } elseif ($type -eq 's') { $shared[[int]$v.Value] } else { $v.Value }
          $number = 0.0
          if ($type -in @('', 'n') -and -not $date1904 -and $style -lt $dateStyle.Count -and $dateStyle[$style] -and [double]::TryParse($value, [System.Globalization.NumberStyles]::Float, $invariant, [ref]$number) -and $number -ge 61 -and $number -lt 2958466) {
            $when = [DateTime]::FromOADate($number)
            $value = $when.ToString($(if ($when.TimeOfDay.Ticks) { 'yyyy-MM-dd HH:mm:ss' } else { 'yyyy-MM-dd' }), $invariant)
          }
          if ($value -and $style -lt $strikeStyle.Count -and $strikeStyle[$style]) { $value = "[riscado: $value]" }
          $formula = $c.Element((& $name 'f'))
          if ($null -ne $formula -and $formula.Value) { $value = "$value [=$($formula.Value)]" }
          if ("$value".Trim()) { $cells[$column] = [regex]::Replace($value, '\s*[\r\n]+\s*', ' ').Trim() }
        }
        if ($cells.Count) { $rows.Add($cells) }
      }
      $hidden = (& $attr $s 'state') -in @('hidden', 'veryHidden')
      $sheets.Add([pscustomobject]@{ title = "=== aba: $(& $attr $s 'name')$(if ($hidden) { ' (oculta)' })"; rows = $rows })
    }
    $unread = @($zip.Entries | ForEach-Object { [regex]::Match($_.FullName, '^xl/(comments|threadedComments|drawings|charts|media|pivotTables|vbaProject)').Groups[1].Value } | Where-Object { $_ } | Sort-Object -Unique)
    return [pscustomobject]@{ sheets = $sheets.ToArray(); unread = $unread }
  } catch { return $null }
}
function Format-WorkbookRows {
  # Para ler inteira: uma linha por linha da planilha.
  param($Book)
  $out = foreach ($s in $Book.sheets) {
    $s.title
    foreach ($r in $s.rows) { $last = @($r.Keys)[-1]; @(1..$last | ForEach-Object { if ($r.ContainsKey($_)) { $r[$_] } else { '' } }) -join ' | ' }
  }
  return @($out) -join "`n"
}
function Format-WorkbookCells {
  # Para comparar: uma célula por linha, com a chave da linha e o nome da coluna, sem
  # endereço. Linha inserida no meio não faz as de baixo parecerem alteradas.
  param($Book)
  $short = { param([string]$Value) if ($Value.Length -gt 60) { $Value.Substring(0, 60) + '…' } else { $Value } }
  $out = foreach ($s in $Book.sheets) {
    $s.title
    $head = -1; $most = 0
    for ($i = 0; $i -lt $s.rows.Count; $i++) { if ($s.rows[$i].Count -gt $most) { $most = $s.rows[$i].Count; $head = $i } }
    if ($head -lt 0) { continue }
    # Coluna que muda de lugar com o mesmo título não altera as linhas de baixo; aparece aqui.
    "[colunas preenchidas: $(@($s.rows | ForEach-Object { $_.Keys } | Sort-Object -Unique) -join ', ')]"
    $header = $s.rows[$head]
    # Título repetido leva o número da coluna: sem isso, valor que muda de coluna não aparece.
    # Limite aceito: título que seja, ao pé da letra, «coluna N», com a coluna N sem título.
    $titles = @{}; $repeated = @($header.Values | ForEach-Object { & $short $_ } | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
    foreach ($column in $header.Keys) { $title = & $short $header[$column]; $titles[$column] = if ($repeated -contains $title) { "$title (coluna $column)" } else { $title } }
    $data = @(for ($i = $head + 1; $i -lt $s.rows.Count; $i++) { $s.rows[$i] })
    # Chave: a primeira coluna que não se repete e quase nunca falta.
    $key = 0
    foreach ($column in $header.Keys) {
      $values = @($data | Where-Object { $_.ContainsKey($column) } | ForEach-Object { $_[$column] })
      if ($values.Count -and $values.Count -ge 0.8 * $data.Count -and [System.Collections.Generic.HashSet[string]]::new([string[]]$values).Count -eq $values.Count) { $key = $column; break }
    }
    for ($i = 0; $i -lt $head; $i++) { foreach ($v in $s.rows[$i].Values) { "texto: $v" } }
    foreach ($v in $header.Values) { "coluna: $v" }
    foreach ($r in $data) {
      $id = if ($key -and $r.ContainsKey($key)) { $r[$key] } else { @($r.Values)[0] }
      foreach ($column in $r.Keys) { "$(& $short $id) | $(if ($titles.ContainsKey($column)) { $titles[$column] } else { "coluna $column" }): $($r[$column])" }
    }
  }
  return @($out) -join "`n"
}

function Get-DocumentPairs {
  # Arquivo novo, fora de XML e de código, que é cópia ou versão nova de outro da base.
  # Registro de fechamento nunca serve de par: o conteúdo dele apareceria na diferença.
  param([object]$Delta, [string]$Base, [string]$Head, [string]$RecordPattern)
  $pairs = @{}
  $added = @($Delta.files | Where-Object { $_.status -eq 'A' -and (Get-DeliveryRank $_.path) -ge 2 })
  if ($added.Count -eq 0) { return $pairs }
  $hidden = @((Invoke-GitText -Arguments @('ls-tree', '-r', '-z', '--name-only', $Base)).Split([char]0) | Where-Object { $_ -and [regex]::IsMatch($_, $RecordPattern) })
  $exclude = @(@($hidden + @($Delta.records)) | Sort-Object -Unique | ForEach-Object { ":(top,exclude,literal)$_" })
  $t = @((Invoke-GitText -Arguments (@('diff', '--raw', '-z', '--no-abbrev', '-M', '-C', '--find-copies-harder', '-l0', '--diff-filter=CR', $Base, $Head, '--', ':(top)', ':(top,exclude,icase,glob)**/*.xml') + $exclude)).Split([char]0))
  $paths = @($added | ForEach-Object { $_.path })
  for ($i = 0; $i + 2 -lt $t.Count; $i += 3) {
    if ($paths -cnotcontains $t[$i + 2] -or (Get-DeliveryRank $t[$i + 1]) -lt 2) { continue }
    $f = $t[$i].TrimStart(':').Split(' ')
    $pairs[$t[$i + 2]] = [pscustomobject]@{ path = $t[$i + 1]; blob = $f[2]; same = ($f[2] -eq $f[3]) }
  }
  # Cópia de outro arquivo novo do próprio delta.
  $firstOf = @{}
  foreach ($a in @($added | Sort-Object { Get-DeliveryRank $_.path }, path)) {
    if ($pairs.ContainsKey($a.path) -and $pairs[$a.path].same) { continue }
    if ($firstOf.ContainsKey($a.newBlob)) { $pairs[$a.path] = [pscustomobject]@{ path = $firstOf[$a.newBlob]; blob = $a.newBlob; same = $true } } else { $firstOf[$a.newBlob] = $a.path }
  }
  return $pairs
}

function Get-DeliveryRank {
  # Objetos e código, outros materiais, documentos e, no fim, pendências e planos.
  param([string]$Path)
  $ext = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
  if ($ext -in @('.md', '.txt', '.pdf', '.doc', '.docx', '.rtf', '.odt', '.htm', '.html')) {
    if ($Path -match '(?i)pend[eê]nc|plano|revis') { return 4 }
    return 3
  }
  if ($ext -eq '.xml') { return 0 }
  if ($ext -in @('.ps1', '.psm1', '.py', '.sql', '.cs', '.js', '.ts', '.css', '.java', '.bat', '.cmd', '.json', '.config', '.yml', '.yaml')) { return 1 }
  return 2
}

function New-FileChanges {
  # Mudanças de um arquivo do delta: { unit, material (lines, hash), binary, comparedWith }.
  param([object]$File, [object]$Pair, [hashtable]$KnownContent = @{}, [hashtable]$RecordIndex)
  if ($File.oldMode -eq '160000' -or $File.newMode -eq '160000') {
    $note = "[submódulo: $($File.oldBlob) -> $($File.newBlob)]"
    return [pscustomobject]@{ unit = 'arquivo'; lines = @($note); hash = (Get-Sha256 $note); binary = $false }
  }
  $oldBytes = [byte[]]@(); $newBytes = [byte[]]@()
  if ($File.status -ne 'A') { $oldBytes = Invoke-GitBytes -Arguments @('cat-file', 'blob', $File.oldBlob) }
  if ($File.status -ne 'D') { $newBytes = Invoke-GitBytes -Arguments @('cat-file', 'blob', $File.newBlob) }
  $modeNote = if ($File.status -in @('M', 'T') -and $File.oldMode -ne $File.newMode) { "[modo do arquivo: $($File.oldMode) -> $($File.newMode)]" } else { '' }
  if ($File.oldBlob -eq $File.newBlob) {
    return [pscustomobject]@{ unit = 'arquivo'; lines = @($modeNote); hash = (Get-Sha256 $modeNote); binary = $false }
  }
  $oldText = ConvertFrom-Blob $oldBytes
  $newText = ConvertFrom-Blob $newBytes
  # A identidade da mudança continua sendo o conteúdo inteiro, qualquer que seja o par.
  if ($File.status -eq 'A' -and $null -ne $Pair -and $Pair.same) {
    $note = "[mesmo conteúdo de $($Pair.path); não é repetido aqui. A mudança é a entrada desta cópia: por que entrou e quem passa a usá-la]"
    $isText = $null -ne $newText
    return [pscustomobject]@{ unit = $(if ($isText) { 'arquivo novo' } else { 'binário' }); lines = @($note); hash = $(if ($isText) { Get-Sha256 "+`n$newText" } else { "$($File.oldBlob)|$($File.newBlob)" }); binary = $false; comparedWith = "mesmo conteúdo de $($Pair.path)" }
  }
  $binaryHash = "$($File.oldBlob)|$($File.newBlob)"
  $recordEntries = @()
  if ($null -ne $RecordIndex -and $File.path.EndsWith('.zip', [System.StringComparison]::OrdinalIgnoreCase)) {
    $recordEntries = @(foreach ($bytes in @($newBytes, $oldBytes)) { if ($bytes.Length) { Get-ZipRecordEntries $bytes $File.path $RecordIndex } }) | Sort-Object -Unique -CaseSensitive
    $recordEntries = @($recordEntries)
    # Estudo feito quando o registro ainda aparecia não é aproveitado.
    if ($recordEntries.Count) { $binaryHash += "|registros:$($recordEntries -join '|')" }
  }
  if ($File.status -eq 'A' -and $null -eq $newText -and $File.path.EndsWith('.zip', [System.StringComparison]::OrdinalIgnoreCase)) {
    $z = ConvertTo-ZipMaterial $newBytes $KnownContent $recordEntries
    # O trecho depende dos outros arquivos do delta: se ele mudar, o estudo não é aproveitado.
    if ($null -ne $z) { return [pscustomobject]@{ unit = 'binário'; lines = $z.lines; hash = "$binaryHash|$(Get-Sha256 ($z.lines -join "`n"))"; binary = $false; comparedWith = $z.summary } }
  }
  if ($File.status -eq 'A' -and $null -ne $newText -and $null -ne $Pair) {
    $pairText = ConvertFrom-Blob (Invoke-GitBytes -Arguments @('cat-file', 'blob', $Pair.blob))
    $w = if ($null -ne $pairText) { ConvertTo-PairMaterial $pairText $newText "[arquivo novo, parecido com $($Pair.path): só a diferença entre os dois é mostrada. Se aquele não for a versão anterior deste, abrir este arquivo inteiro]" }
    if ($null -ne $w) { return [pscustomobject]@{ unit = 'arquivo novo'; lines = $w.lines; hash = (Get-Sha256 "+`n$newText"); binary = $false; comparedWith = "diferença em relação a $($Pair.path)"; pairBlob = $Pair.blob } }
  }
  if ($null -eq $oldText -or $null -eq $newText) {
    return [pscustomobject]@{ unit = 'binário'; lines = @(); hash = $binaryHash; binary = $true; oldBytes = $oldBytes; newBytes = $newBytes; recordEntries = $recordEntries }
  }
  if ($File.status -eq 'A') { $w = ConvertTo-WholeMaterial '+' $newText; return [pscustomobject]@{ unit = 'arquivo novo'; lines = $w.lines; hash = $w.hash; binary = $false } }
  if ($File.status -eq 'D') { $w = ConvertTo-WholeMaterial '-' $oldText; return [pscustomobject]@{ unit = 'arquivo removido'; lines = $w.lines; hash = $w.hash; binary = $false } }

  $rows = Get-FullDiff $oldText $newText
  $notes = @(if ($modeNote) { $modeNote })
  $oldCrlf = $oldText.Contains("`r`n"); $newCrlf = $newText.Contains("`r`n")
  if ($oldCrlf -ne $newCrlf) { $notes += "[fim de linha: $(if ($oldCrlf) { 'CRLF' } else { 'LF' }) -> $(if ($newCrlf) { 'CRLF' } else { 'LF' })]" }
  if ($rows.Count -eq 0) { $notes += '[texto igual; mudou só a codificação ou o BOM]' }
  if ($File.path.EndsWith('.xml', [System.StringComparison]::OrdinalIgnoreCase) -and $rows.Count -gt 0) { Set-RowUnits $rows }
  $units = [ordered]@{}
  $hasRest = $false
  foreach ($r in $rows) {
    if ($r.mark -eq ' ') { continue }
    if (-not $r.unit) { $hasRest = $true } elseif (-not $units.Contains($r.unit)) { $units[$r.unit] = [System.Collections.Generic.List[object]]::new() }
  }
  foreach ($r in $rows) { if ($r.unit -and $units.Contains($r.unit)) { $units[$r.unit].Add($r) } }
  $result = [System.Collections.Generic.List[object]]::new()
  foreach ($u in $units.Keys) {
    $w = ConvertTo-RowsMaterial -Rows $units[$u].ToArray() -Whole
    $result.Add([pscustomobject]@{ unit = $u; lines = $w.lines; hash = $w.hash; binary = $false })
  }
  if ($hasRest -or $notes.Count -gt 0) {
    $w = ConvertTo-RowsMaterial -Rows $rows.ToArray() -Note ($notes -join ' ')
    $result.Add([pscustomobject]@{ unit = $(if ($units.Count -gt 0) { 'restante do arquivo' } else { 'diff' }); lines = $w.lines; hash = $w.hash; binary = $false })
  }
  return $result.ToArray()
}

function Read-PdfText {
  # Texto do PDF com o riscado marcado; status diferente de ok diz por que não deu.
  param([string]$Path)
  $python = Get-GeneXusPythonExecutable
  if ($null -eq $python) { return @{ status = 'no-library' } }
  $raw = (& $python.Source -X utf8 (Join-Path $PSScriptRoot 'Read-XpzPdfText.py') $Path 2>$null) -join "`n"
  try { $read = $raw | ConvertFrom-Json -AsHashtable } catch { $read = $null }
  if ($null -eq $read) { return @{ status = 'unreadable'; detail = 'o leitor não respondeu' } }
  return $read
}

# ---- Caderno ----
function Get-PassDir { param([string]$PassId) return (Join-Path $passesRoot $PassId) }
function Write-PassFile {
  param([string]$PassId, [string]$Name, [AllowEmptyString()][string]$Value)
  $dir = Get-PassDir $PassId
  [void](Write-XpzTextFileAtomic -Path (Join-Path $dir $Name) -Text $Value -TempDir $dir -ReplaceExisting)
}
function Save-Notebook { param($Nb) Write-PassFile $Nb.passId 'caderno.json' ($Nb | ConvertTo-Json -Depth 12) }
function Read-Notebook {
  param([string]$PassId)
  $path = Join-Path (Get-PassDir $PassId) 'caderno.json'
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Deny "passada '$PassId' não encontrada em $passesRoot" }
  try { return ([System.IO.File]::ReadAllText($path) | ConvertFrom-Json -AsHashtable) }
  catch { Deny "caderno ilegível: $path; perguntar ao responsável o que fazer com essa passada ($($_.Exception.Message))" }
}
function Get-Passes {
  if (-not (Test-Path -LiteralPath $passesRoot -PathType Container)) { return @() }
  return @(Get-ChildItem -LiteralPath $passesRoot -Directory | Sort-Object Name |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'caderno.json') -PathType Leaf } |
    ForEach-Object { Read-Notebook $_.Name })
}
function Get-OpenPasses { return @(Get-Passes | Where-Object { -not $_.closedAt }) }
function Get-OpenPass {
  $open = @(Get-OpenPasses)
  if ($open.Count -gt 1) { Deny "mais de uma passada aberta: $(@($open | ForEach-Object { $_.passId }) -join ', '); perguntar ao responsável qual vale. Open -Replace encerra todas e, com -ImportFrom, aproveita os estudos da escolhida" }
  if ($open.Count -eq 0) { return $null }
  return $open[0]
}
function Get-Now { return (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz') }

function Get-PathBlob {
  # Conteúdo do caminho no HEAD ou, se não estiver lá, na base; vazio se não existir.
  param($Range, [string]$Path)
  foreach ($sha in @($Range.headSha, $Range.baseSha)) {
    $blob = (Invoke-GitText -Arguments @('rev-parse', '--verify', '--quiet', "${sha}:$Path") -OkExit @(0, 1, 128)).Trim()
    if ($blob) { return $blob }
  }
  return ''
}
function Get-VersionState {
  param($Nb)
  $base = Resolve-Commit $Nb.baseRef
  $head = Resolve-Commit 'HEAD'
  if ($base -eq $Nb.baseSha -and $head -eq $Nb.headSha) { return 'same' }
  if (-not $base -or -not $head) { return 'codeChanged' }
  $delta = Get-Delta $base $head $Nb.recordPattern @($Nb.records)
  if ($delta.signature -eq $Nb.deltaSignature) { return 'recordsOnly' }
  return 'codeChanged'
}

function Get-Change {
  param($Nb, [string]$ChangeId)
  $found = @($Nb.changes | Where-Object { $_.id -eq $ChangeId })
  if ($found.Count -ne 1) { Deny "mudança '$ChangeId' não existe nesta passada" }
  return $found[0]
}
function Get-RootStudy {
  param($Nb, $Change)
  if ($Change.study.Contains('sameAs')) { return (Get-Change $Nb $Change.study.sameAs).study }
  return $Change.study
}
function Format-Study {
  param($Study)
  $out = [System.Collections.Generic.List[string]]::new()
  $blocks = [ordered]@{
    'O que mudou' = $Study.whatChanged; 'Por que mudou' = $Study.why
    'Quem é afetado' = $Study.whoIsAffected; 'O que poderia quebrar' = $Study.whatCouldBreak
    'O que foi consultado' = $(if (@($Study.consulted).Count) { @($Study.consulted) -join "`n" } else { '(nada)' })
    'Dúvidas' = $(if (@($Study.doubts).Count) { @($Study.doubts) -join "`n" } else { '(nenhuma)' })
  }
  foreach ($title in $blocks.Keys) {
    $out.Add("${title}:")
    foreach ($line in (Split-Lines $blocks[$title])) { Add-DisplayLine $out ' ' '' $line }
  }
  return $out.ToArray()
}

function Move-SharedStudy {
  # Antes de a mudança perder o estudo: quem o repete fica com ele.
  param($Nb, $Change)
  if ($null -eq $Change.study) { return }
  $heirs = @($Nb.changes | Where-Object { $null -ne $_.study -and $_.study.Contains('sameAs') -and $_.study.sameAs -eq $Change.id })
  for ($i = 0; $i -lt $heirs.Count; $i++) { $heirs[$i].study = $(if ($i -eq 0) { $Change.study } else { [ordered]@{ sameAs = $heirs[0].id } }) }
}
function Test-InSequence { param($Change) return ($Change.status -ne 'studied' -and -not $Change.imported) }
function Test-ImportedPending { param($Change) return ($Change.status -eq 'pending' -and $Change.imported -and $null -ne $Change.study) }
function Get-MaterialPieces {
  param($Nb, $Change)
  if ($Change.binary -and -not $Change.extracted) {
    if ($Change['workbook']) { return , (Split-Pieces @('[planilha: o próprio caderno lê o conteúdo; gravar Record -Kind extraction como indicado acima, e o texto vem em seguida]')) }
    if ($Change.path -like '*.pdf') {
      return , (Split-Pieces @(
          '[PDF: o caderno lê o texto e marca o riscado; gravar Record -Kind extraction como indicado acima, e o texto vem em seguida]'
          '[não abrir PDF como imagem: custa muito e já trocou texto em vigor por riscado]'
          @($Change.blobFiles | ForEach-Object { "arquivo: $(Join-Path (Get-PassDir $Nb.passId) $_)" })))
    }
    return , (Split-Pieces @(
        '[binário: extrair o texto uma vez e gravar com Record -Kind extraction; depois o Next entrega o texto]'
        '[extrair não é ler: nome, número de páginas, hash ou nova extração não contam como estudo]'
        @($Change.blobFiles | ForEach-Object { "arquivo a extrair: $(Join-Path (Get-PassDir $Nb.passId) $_)" })
        @($Change['recordEntries'] | Where-Object { $_ } | ForEach-Object { "[não extrair nem abrir: $_ é registro de fechamento; no texto, citar só o nome]" })
        '[sem ferramenta que o abra: Record -Kind impossible com o motivo]'))
  }
  return , (Split-Pieces ([System.IO.File]::ReadAllLines((Join-Path (Get-PassDir $Nb.passId) "material/$($Change.id).txt"))))
}
function Get-FirstPending {
  # As mudanças novas vêm antes: é por elas que se julga o estudo aproveitado.
  param($Nb)
  $pending = @($Nb.changes | Where-Object { $_.status -eq 'pending' })
  return @(@($pending | Where-Object { -not (Test-ImportedPending $_) }) + @($pending | Where-Object { Test-ImportedPending $_ })) | Select-Object -First 1
}
function Get-ImportedHead {
  # Commit até onde os estudos aproveitados ainda não conferidos já tinham sido vistos.
  param($Nb)
  if ($Nb['importedHeadSha']) { return $Nb.importedHeadSha }
  return (Read-Notebook $Nb.importedFrom).headSha
}
function Get-ImportReviewLines {
  param($Nb)
  $from = Get-ImportedHead $Nb
  $items = @($Nb.changes | Where-Object { Test-ImportedPending $_ })
  "Estes $($items.Count) estudos vieram da passada $($Nb.importedFrom), e o trecho de cada um não mudou. Não refazer as buscas deles por rotina."
  '1. Ver abaixo o que mudou nos commits desde aquela passada.'
  '2. Julgar pelo sentido que estudo essa mudança afeta; citar o arquivo é só uma pista. Ver um estudo: Next -View studies -Id <Id>. Corrigir o afetado: Next -Id <Id> e Record -Kind study.'
  "3. Confirmar os demais de uma vez, sem -Id: Record -Kind confirm-study -Text '<o que mudou, os estudos corrigidos e por que os demais continuam valendo>'"
  ''
  "Arquivos mudados em $($from.Substring(0, 8))..$($Nb.headSha.Substring(0, 8)), fora dos registros de fechamento:"
  $parts = @((Invoke-GitText -Arguments @('diff', '--name-status', '--no-renames', '-z', $from, $Nb.headSha)).Split([char]0) | Where-Object { $_ })
  $shown = 0
  for ($i = 0; $i + 1 -lt $parts.Count; $i += 2) {
    $path = $parts[$i + 1]
    if ([regex]::IsMatch($path, $Nb.recordPattern) -or @($Nb.records) -contains $path) { continue }
    $shown++
    $ids = @($Nb.changes | Where-Object { $_.path -eq $path } | ForEach-Object { $_.id })
    $name = if ($path -like '*.xml') { [System.IO.Path]::GetFileNameWithoutExtension($path) } else { [System.IO.Path]::GetFileName($path) }
    $rx = '(?<!\w)' + [regex]::Escape($name) + '(?!\w)'
    $citing = @($items | Where-Object { [regex]::IsMatch(((Format-Study (Get-RootStudy $Nb $_)) -join "`n"), $rx, 'IgnoreCase') } | ForEach-Object { $_.id })
    "- $path [$($parts[$i])]: $(if ($ids.Count) { "nesta passada, $($ids -join ', ')" } else { "fora do delta; ver com git diff $($from.Substring(0, 8)) $($Nb.headSha.Substring(0, 8)) -- <arquivo>" })$(if ($citing.Count) { "; citado nos estudos $($citing -join ', ')" })"
  }
  if ($shown -eq 0) { '- nenhum' }
  ''
  'Estudos a confirmar:'
  foreach ($c in $items) { "- $($c.id) $($c.path) — $($c.unit)" }
}
function Get-PieceCodes {
  param($Nb, $Change, [string]$Mode, [int]$Number)
  return @(1..3 | ForEach-Object { (Get-Sha256 "$($Nb.salt)|$($Change.id)|$Mode|$Number|$_").Substring(0, 4) })
}
function Split-VersionedName {
  # 'NT-1-v1.62-x.pdf' vira o prefixo 'NT-1-' e a versão ordenável; sem marca de versão, $null.
  param([string]$Name)
  $m = [regex]::Match($Name, '^(?<head>.*?)(?<![a-z0-9])(versão|versao|version|ver|rev|v)[._ -]?(?<n>\d+(\.\d+)*)(?<l>[a-z]?)(?![a-z0-9])', 'IgnoreCase')
  if (-not $m.Success -or -not $m.Groups['head'].Value.Trim(' ._-'.ToCharArray())) { return $null }
  return [pscustomobject]@{
    head = $m.Groups['head'].Value.ToLowerInvariant()
    key  = ((@($m.Groups['n'].Value.Split('.')) | ForEach-Object { $_.PadLeft(12, '0') }) -join '.') + $m.Groups['l'].Value.ToLowerInvariant()
  }
}
function Get-OlderVersions {
  # Na mesma pasta: mesma extensão, mesmo nome até a marca de versão e versão menor; a mais nova primeiro.
  param($Nb, $Change)
  $slash = $Change.path.LastIndexOf('/')
  $dir = $Change.path.Substring(0, $slash + 1)
  $own = Split-VersionedName $Change.path.Substring($slash + 1)
  if ($null -eq $own) { return }
  $names = foreach ($sha in @($Nb.headSha, $Nb.baseSha)) {
    $query = @('ls-tree', '-z', '--name-only', $sha) + $(if ($dir) { @('--', $dir) } else { @() })
    (Invoke-GitText -Arguments $query -OkExit @(0, 128)).Split([char]0)
  }
  $found = foreach ($path in @($names | Where-Object { $_ } | Sort-Object -Unique -CaseSensitive)) {
    if ([System.IO.Path]::GetExtension($path) -ne [System.IO.Path]::GetExtension($Change.path)) { continue }
    if ([regex]::IsMatch($path, $Nb.recordPattern) -or @($Nb.records) -contains $path) { continue }
    $other = Split-VersionedName $path.Substring($dir.Length)
    if ($null -ne $other -and $other.head -ceq $own.head -and [string]::CompareOrdinal($other.key, $own.key) -lt 0) { [pscustomobject]@{ path = $path; key = $other.key } }
  }
  return @($found | Sort-Object -Property key, path -Descending | Select-Object -First 3 | ForEach-Object { $_.path })
}
function Format-Piece {
  param($Nb, $Change, $Pieces, [string]$Mode, [int]$Number)
  $body = @($Pieces[$Number - 1])
  $codeSet = Get-PieceCodes $Nb $Change $Mode $Number
  $half = [Math]::Floor($body.Count / 2)
  $isLast = $Number -eq $Pieces.Count
  $needsText = $Change.binary -and -not $Change.extracted
  $how = if ($needsText) { 'Record -Kind extraction' }
  elseif ($isLast) { 'Record -Kind study' } else { 'Record -Kind notes' }
  "=== passada $($Nb.passId) | mudança $($Change.id) de $(@($Nb.changes).Count) | trecho $Number de $($Pieces.Count) ==="
  "arquivo: $($Change.path) [$($Change.gitStatus)]"
  "unidade: $($Change.unit)"
  if ($Change.extracted -and $Change['strikeMarked']) { 'atenção: só vale o texto em vigor; o que está em [riscado: ...] deixou de valer. Não abrir o PDF como imagem' }
  elseif ($Change.extracted -and $Change.path -match '(?i)\.(pdf|docx?|odt|rtf)$') { 'atenção: esta extração não mostra texto riscado, e só vale o texto em vigor. Não abrir o documento como imagem: dizer no estudo que o riscado não foi conferido e, se uma dúvida depender disso, levá-la assim ao responsável' }
  if ($Number -gt 1 -and $Change.status -ne 'studied') { "notas dos trechos anteriores: Next -View notes -Id $($Change.id)" }
  $older = @(if ($needsText -and $Change.gitStatus -eq 'A') { Get-OlderVersions $Nb $Change })
  if ($older.Count) {
    $byAgent = -not ($Change['workbook'] -or $Change.path -like '*.pdf')
    "gravar: $how -Id $($Change.id)$(if ($byAgent) { ' -InputPath <texto extraído>' }) -PreviousPath '$($older[0].Replace("'", "''"))'$(if ($byAgent) { ' -OldInputPath <texto dele>' })"
    "pelo nome, a versão anterior deste documento é a indicada em -PreviousPath: o trecho traz só a diferença, e o estudo diz o que mudou entre as duas$(if ($older.Count -gt 1) { ". Mais antigas: $(@($older | Select-Object -Skip 1) -join '; ')" }). Se não for o mesmo documento, gravar sem $(if ($byAgent) { '-PreviousPath e -OldInputPath' } else { '-PreviousPath' })"
  } elseif ($needsText -and ($Change['workbook'] -or $Change.path -like '*.pdf')) { "gravar: $how -Id $($Change.id)"
    if ($Change.gitStatus -eq 'A') { 'se for versão nova de outro arquivo do repositório, do mesmo tipo, juntar -PreviousPath <caminho dele>: o trecho traz só a diferença' } }
  elseif ($needsText) { "gravar: $how -Id $($Change.id) -InputPath <texto extraído>$(if ($Change.gitStatus -notin @('A', 'D')) { ' -OldInputPath <texto da versão anterior>' })"
    if ($Change.gitStatus -eq 'A') { 'se for versão nova de outro arquivo do repositório, juntar -PreviousPath <caminho dele> -OldInputPath <texto dele>: o trecho traz só a diferença' } }
  else { "gravar: $how -Id $($Change.id) -Part $Number -Codes `"<os três códigos, na ordem, separados por vírgula>`"$(if ($how -like '*notes') { " -Text '<nota>' (ou -InputPath)" } elseif ($how -like '*study') { ' -InputPath <estudo.json>' })" }
  if ($how -like '*study' -and -not $needsText) { 'campos do estudo: whatChanged, why, whoIsAffected, whatCouldBreak (textos); consulted, doubts (listas)' }
  "[CÓDIGO 1: $($codeSet[0])]"
  for ($i = 0; $i -lt $half; $i++) { $body[$i] }
  "[CÓDIGO 2: $($codeSet[1])]"
  for ($i = $half; $i -lt $body.Count; $i++) { $body[$i] }
  "[CÓDIGO 3: $($codeSet[2])]"
}
function Write-Pages {
  param([string]$Title, [AllowEmptyCollection()][AllowEmptyString()][string[]]$Lines, [int]$Number = $Part)
  $pieces = Split-Pieces $Lines
  if ($pieces.Count -eq 0) { "=== $Title | vazio ==="; return }
  $n = [Math]::Max(1, $Number)
  if ($n -gt $pieces.Count) { Deny "$Title tem $($pieces.Count) parte(s)" }
  "=== $Title | parte $n de $($pieces.Count) ==="
  $pieces[$n - 1]
  if ($n -lt $pieces.Count) { "=== continua: repetir com -Part $($n + 1) ===" } else { "=== fim: $Title ===" }
}

function Get-ExternalConsults {
  # Trecho, nota ou estudo do próprio caderno não é consulta.
  param($Study)
  return @(@($Study.consulted) | Where-Object { -not [regex]::IsMatch($_, '^\s*(Next\b|M\d{3,}\b|(Estudos?|Notas?|Trechos?|Mudanças?)\b.*\bM\d{3,}\b|(consultei\s+)?(n?o\s+)?(próprio\s+)?caderno(\s+(M\d{3,}\b.*|de fechamento|da passada))?[\s.]*$)', 'IgnoreCase') })
}
function Get-StudyGroups {
  # Um grupo por estudo próprio, com as mudanças que o repetem.
  param($Nb)
  $done = @($Nb.changes | Where-Object { $_.status -eq 'studied' })
  foreach ($c in $done) {
    if ($c.study.Contains('sameAs')) { continue }
    [pscustomobject]@{ change = $c; same = @($done | Where-Object { $_.study.Contains('sameAs') -and $_.study.sameAs -eq $c.id }) }
  }
}
function Get-CoverageLines {
  param($Nb)
  $groups = @(Get-StudyGroups $Nb)
  $impossible = @($Nb.changes | Where-Object { $_.status -eq 'impossible' })
  $label = { param($g) "$($g.change.id) $($g.change.path) — $($g.change.unit)$(if ($g.same.Count) { " (e mais $($g.same.Count) com o mesmo estudo: $(@($g.same | ForEach-Object { $_.id }) -join ', '))" })" }
  "- Intervalo: $($Nb.baseSha)..$($Nb.headSha) (base $($Nb.baseRef))"
  "- Mudanças: $(@($Nb.changes).Count) em $(@($Nb.changes | ForEach-Object { $_.path } | Sort-Object -Unique).Count) arquivo(s); estudadas: $(@($Nb.changes | Where-Object { $_.status -eq 'studied' }).Count); com impossibilidade: $($impossible.Count)"
  if ($impossible.Count) { '- Revisão PARCIAL. Não examinadas:'; foreach ($c in $impossible) { "  - $($c.id) $($c.path) — $($c.unit): $($c.reason)" } }
  "- Registros de fechamento, só pelo nome: $(if (@($Nb.records).Count) { @($Nb.records) -join '; ' } else { 'nenhum' })"
  if (@($Nb.localChanges).Count) { "- Arquivos do delta com alteração local, que as Fases 1, 2a e 2b leem do disco: $(@($Nb.localChanges) -join '; ')" }
  if ($Nb.importedFrom) { "- Estudos importados da passada $($Nb.importedFrom) e reconferidos: $(@($Nb.changes | Where-Object { $_.imported -and $_.status -eq 'studied' }).Count)$(if ($Nb['importReview']) { ". Conferência: $($Nb.importReview)" })" }
  $prior = Get-PriorDecisions $Nb
  if ($prior -and $prior.suspicions.Count) { "- Decisões da passada $($prior.passId), substituída antes de encerrar: $($prior.suspicions.Count) anotação(ões), a retomar e reconferir depois deste parecer" }
  $compared = @($Nb.changes | Where-Object { $_['comparedWith'] })
  if ($compared.Count) { '- Arquivos novos sem o conteúdo repetido (conferir se o par é o certo):'; foreach ($c in $compared) { "  - $($c.id) $($c.path): $($c.comparedWith)" } }
  foreach ($c in @($Nb.continuations)) { "- Continuação em $($c.at): $($c.text)" }
  $doubts = @($groups | Where-Object { @($_.change.study.doubts).Count })
  "- Dúvidas: $(if ($doubts.Count) { '' } else { 'nenhuma registrada' })"
  foreach ($g in $doubts) { "  - $(& $label $g)"; foreach ($d in @($g.change.study.doubts)) { "    - $d" } }
  $alone = @($groups | Where-Object { @(Get-ExternalConsults $_.change.study).Count -eq 0 })
  "- Estudadas sem consulta externa: $(if ($alone.Count) { '' } else { 'nenhuma' })"
  foreach ($g in $alone) { "  - $(& $label $g)" }
}
function Test-NoRecord {
  # O registro da versão em revisão não existia quando o parecer foi concluído.
  param($Nb)
  return [bool]($Nb['expectedRecord'] -and -not $Nb['expectedRecord'].exists)
}
function Get-PriorDecisions {
  # Etapa de decisões que esta passada continua: a da passada de origem mais próxima que chegou
  # a ela. As anotações só vêm se ela foi substituída; encerrada com close, já foram tratadas.
  param($Nb)
  $from = $Nb.importedFrom
  while ($from -and (Test-Path -LiteralPath (Join-Path (Get-PassDir $from) 'caderno.json') -PathType Leaf)) {
    $prior = Read-Notebook $from
    if (-not $prior.confrontedAt) { $from = $prior.importedFrom; continue }
    return [pscustomobject]@{
      passId = $prior.passId
      recordSeen = $(if ($prior['expectedRecord'] -and $prior.expectedRecord.exists) { $prior.expectedRecord.path } else { $null })
      suspicions = @(if (-not $prior.closedAt -or "$($prior.closeReason)".StartsWith($replacedBy)) { @($prior.suspicions) })
    }
  }
}
function Get-FinalQuestion {
  param($Nb)
  if (Test-NoRecord $Nb) { return $noRecordQuestion }
  $prior = Get-PriorDecisions $Nb
  if ($prior -and $prior.recordSeen -and $Nb['expectedRecord'] -and $prior.recordSeen -eq $Nb.expectedRecord.path) { return $seenRecordQuestion }
  return $literalQuestion
}
function Get-ExpectedRecord {
  # Confere só pelo nome, no disco e no HEAD, se o registro da versão em revisão existe.
  param($Nb, [string]$Path)
  $hint = "caminho esperado do registro da versão em revisão, a partir da raiz, mesmo que ainda não exista (padrão: Revisoes/Revisao-Fechamento-<versaoKB>-Perguntas-e-Respostas.md)"
  if ([string]::IsNullOrWhiteSpace($Path)) { Deny "verdict-final exige -RecordName com o $hint" }
  $rel = $Path.Trim().Replace('\', '/')
  if ($rel.Contains('|') -or [System.IO.Path]::IsPathRooted($rel) -or $rel.Split('/') -contains '..') { Deny "-RecordName inválido em verdict-final: informar um só $hint" }
  $names = @((Invoke-GitText -Arguments @('ls-tree', '-r', '-z', '--name-only', 'HEAD')).Split([char]0) | Where-Object { $_ })
  $folder = [System.IO.Path]::GetDirectoryName((Join-Path $RepoRoot $rel))
  if (Test-Path -LiteralPath $folder -PathType Container) {
    $names += @(Get-ChildItem -LiteralPath $folder -File | ForEach-Object { [System.IO.Path]::GetRelativePath($RepoRoot, $_.FullName).Replace('\', '/') })
  }
  return [ordered]@{
    path = $rel; exists = ($names -contains $rel)
    otherRecords = @($names | Where-Object { $_ -ne $rel -and ([regex]::IsMatch($_, $Nb.recordPattern) -or @($Nb.records) -contains $_) } | Sort-Object -Unique)
  }
}
function Get-OpenDoubts {
  # As dúvidas dos estudos que o parecer mostra como abertas, resumidas.
  param($Nb)
  foreach ($g in @(Get-StudyGroups $Nb)) {
    foreach ($d in @($g.change.study.doubts)) { "$($g.change.id) $($g.change.path): $(if ($d.Length -gt 200) { $d.Substring(0, 200) + '…' } else { $d })" }
  }
}
function Get-DoubtsWithoutResult {
  # Mudanças com dúvida no estudo e sem anotação das decisões que as cite em -Id.
  param($Nb)
  $cited = @($Nb.suspicions | ForEach-Object { $_['changes'] } | Where-Object { $_ })
  foreach ($g in @(Get-StudyGroups $Nb)) {
    if (@($g.change.study.doubts).Count -eq 0) { continue }
    if (@(@($g.change.id) + @($g.same | ForEach-Object { $_.id }) | Where-Object { $cited -contains $_ }).Count -eq 0) { $g.change.id }
  }
}
function Get-StudiesLines {
  # Sem -OnlyId, a visão completa, que se percorre antes do parecer.
  param($Nb, [string]$OnlyId)
  $lines = [System.Collections.Generic.List[string]]::new()
  if ($OnlyId) {
    $asked = Get-Change $Nb $OnlyId
    if (Test-ImportedPending $asked) { $lines.Add("--- $OnlyId $($asked.path) — $($asked.unit) (aproveitado, a conferir)"); foreach ($l in (Format-Study (Get-RootStudy $Nb $asked))) { $lines.Add($l) } }
  } else { foreach ($l in (Get-CoverageLines $Nb)) { Add-DisplayLine $lines ' ' '' $l } }
  foreach ($g in @(Get-StudyGroups $Nb)) {
    if ($OnlyId -and $g.change.id -ne $OnlyId -and $OnlyId -notin @($g.same | ForEach-Object { $_.id })) { continue }
    $lines.Add(''); $lines.Add("--- $($g.change.id) $($g.change.path) — $($g.change.unit)")
    if ($g.same.Count) { $lines.Add("mesmo estudo: $(@($g.same | ForEach-Object { $_.id }) -join ', ')") }
    foreach ($l in (Format-Study $g.change.study)) { $lines.Add($l) }
  }
  return $lines.ToArray()
}
function Get-UnreadStudyParts {
  # Partes de Next -View studies ainda não entregues depois do último estudo. Regravar um
  # estudo já feito não obriga a reler tudo: quem o regravou conhece o texto.
  param($Nb)
  if (@(Get-StudyGroups $Nb).Count -eq 0) { return }
  $count = (Split-Pieces @(Get-StudiesLines $Nb '')).Count
  $read = @($Nb['studiesRead'] | Where-Object { $_ })
  for ($n = 1; $n -le $count; $n++) { if ($read -notcontains $n) { $n } }
}
function Get-VerdictText {
  # Sem -WithQuestion, para consulta: o parecer não está sendo reapresentado.
  param($Nb, [bool]$WithQuestion = $true)
  $out = [System.Collections.Generic.List[string]]::new()
  $out.Add('## Cobertura da primeira passada'); $out.Add('')
  foreach ($l in (Get-CoverageLines $Nb)) { $out.Add($l) }
  foreach ($p in @($Nb.verdict.parts)) { $out.Add(''); if ($p.title) { $out.Add("## $($p.title)"); $out.Add('') }; $out.Add($p.text.TrimEnd()) }
  $textOut = ($out -join "`n").TrimEnd()
  foreach ($q in @($literalQuestion, $seenRecordQuestion, $noRecordQuestion)) { if ($textOut.EndsWith($q)) { $textOut = $textOut.Substring(0, $textOut.Length - $q.Length).TrimEnd() } }
  if ($WithQuestion) { $textOut += "`n`n$(Get-FinalQuestion $Nb)" }
  return $textOut + "`n"
}

function Read-InputText {
  param([string]$Path, [string]$What)
  if (-not $Path) { Deny "$What exige -InputPath" }
  $full = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
  if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { Deny "arquivo não encontrado: $full" }
  try { $value = $utf8.GetString([System.IO.File]::ReadAllBytes($full)).TrimStart([char]0xFEFF) } catch { Deny "arquivo não está em UTF-8: $full" }
  if ([string]::IsNullOrWhiteSpace($value)) { Deny "arquivo vazio: $full" }
  return $value
}
function Read-Study {
  param([string]$Path)
  $raw = Read-InputText $Path 'o estudo'
  try { $j = $raw | ConvertFrom-Json -AsHashtable } catch { Deny "estudo não é JSON válido: $($_.Exception.Message)" }
  if ($j -isnot [System.Collections.IDictionary]) { Deny 'estudo deve ser um objeto JSON' }
  $study = [ordered]@{}
  $missing = @()
  foreach ($f in @('whatChanged', 'why', 'whoIsAffected', 'whatCouldBreak')) {
    if (-not $j.Contains($f) -or [string]::IsNullOrWhiteSpace([string]$j[$f])) { $missing += $f } else { $study[$f] = [string]$j[$f] }
  }
  if (-not $j.Contains('consulted') -or $null -eq $j['consulted']) { $missing += 'consulted (lista; vazia se nada foi consultado)' }
  if ($missing.Count) { Deny "estudo incompleto; falta: $($missing -join ', ')" }
  foreach ($f in @('consulted', 'doubts')) {
    $study[$f] = @(if ($j.Contains($f)) { @($j[$f]) | ForEach-Object { if ($_ -is [string]) { $_ } elseif ($null -ne $_) { $_ | ConvertTo-Json -Compress -Depth 5 } } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } })
  }
  return $study
}

function Get-Summary {
  param($Nb)
  $all = @($Nb.changes)
  return [ordered]@{
    total               = $all.Count
    studied             = @($all | Where-Object { $_.status -eq 'studied' }).Count
    impossible          = @($all | Where-Object { $_.status -eq 'impossible' }).Count
    pending             = @($all | Where-Object { $_.status -eq 'pending' }).Count
    importedToConfirm   = @($all | Where-Object { Test-ImportedPending $_ }).Count
    binariesWithoutText = @($all | Where-Object { $_.status -eq 'pending' -and $_.binary -and -not $_.extracted }).Count
  }
}
function Get-ImportHint {
  param($Nb)
  if ($Nb.verdict.issuedAt) { return "o parecer já tinha saído: perguntar ao responsável se autoriza aproveitar os estudos; com autorização, Open -Replace -ImportFrom $($Nb.passId) -ImportAuthorized; sem ela, Open -Replace" }
  return "Open -Replace -ImportFrom $($Nb.passId)"
}
function Test-ConfrontPhase {
  param($Nb)
  return [bool]($Nb.confrontedAt -and $Nb.verdict.completedAt -and -not $Nb.closedAt -and (Get-Summary $Nb).pending -eq 0)
}
function Get-ConfrontGuide {
  # O roteiro é lido muito antes desta fase, e pedir a releitura não basta: o texto sai aqui,
  # copiado do próprio roteiro, para não haver duas versões.
  $path = Join-Path (Split-Path -Parent $PSScriptRoot) 'xpz-kb-parallel-pre-push' 'fechamento-de-versao.md'
  $text = if (Test-Path -LiteralPath $path) { [System.IO.File]::ReadAllText($path) } else { '' }
  $sections = foreach ($title in 'Confrontar com o registro anterior', 'Registrar as decisões') {
    $m = [regex]::Match($text, "(?ms)^## $title\r?$.*?(?=^## |\z)")
    if (-not $m.Success) { Deny "não encontrei a seção «$title» em $path" }
    $m.Value.TrimEnd()
  }
  return $sections -join "`n`n"
}
function Get-NextStep {
  param($Nb, [string]$Version, [bool]$Stop)
  $s = Get-Summary $Nb
  if ($Version -eq 'codeChanged' -and (Test-ConfrontPhase $Nb)) {
    return "o código mudou (HEAD ou base) depois de o responsável confirmar a etapa de decisões. O parecer e as decisões valem só para o headSha $($Nb.headSha), não para o HEAD atual: não reapresentar o parecer como válido. Perguntar ao responsável qual das duas saídas: (1) encerrar com a limitação: ler Next -View verdict e Next -View suspicions, propor o texto do registro com o headSha revisado, o que mudou depois e a passada nova como pendência (resposta ainda não gravada no caderno entra direto nesse texto) e, com o ok dele e o registro gravado, Record -Kind close; (2) refazer a Fase 1 e abrir passada nova: $(Get-ImportHint $Nb). Só com -ImportFrom as anotações das decisões vão junto; elas voltam depois do parecer novo e da confirmação, e resposta ainda não gravada entra nessa hora"
  }
  if ($Version -eq 'codeChanged') {
    return "o código mudou desde a abertura (HEAD ou base): não reapresentar parecer nem abrir registro. Refazer a Fase 1 e abrir passada nova: $(Get-ImportHint $Nb)"
  }
  if ($Stop) { return "parar: $($Nb.statusCount) Status seguidos sem gravação nova. Informar a cobertura ao responsável e perguntar se continua; se ele mandar continuar, Record -Kind continue -Text <resposta dele>" }
  $note = if ($Version -eq 'recordsOnly') { ' (só registros de fechamento mudaram: conferir o delta documental, como no roteiro)' } else { '' }
  if ($s.pending -gt $s.importedToConfirm) { return "estudar o próximo trecho: Next$note" }
  if ($s.pending -gt 0) { return "conferir de uma vez os estudos aproveitados: Next$note" }
  $noRecord = Test-NoRecord $Nb
  if ((Test-ConfrontPhase $Nb) -and @(Get-DoubtsWithoutResult $Nb).Count) { $note = ", recusado enquanto houver doubtsWithoutResult$note" }
  $carried = @($Nb.suspicions | Where-Object { $_['fromPass'] }).Count
  $review = if ($carried) { "começar pelas $carried anotação(ões) trazidas da passada anterior (Next -View suspicions): reconferir no código atual e regravar com o mesmo -Text, mantendo a resposta; decisão que continua valendo não se pergunta de novo; depois, " }
  if ($noRecord -and (Test-ConfrontPhase $Nb)) { return "${review}seguir para as decisões, sem comparação, porque não havia registro desta versão (no roteiro, pular os passos 1 e 3), a partir do que já está gravado (Next -View verdict; Next -View suspicions): reconferir no fonte cada dúvida; gravar cada uma com Record -Kind suspicion -Id <mudança>; levar ao responsável uma pergunta por vez e regravar com a resposta antes da próxima; sem dúvida aberta, propor o texto do registro novo ($($Nb.expectedRecord.path)) e, gravado ou dispensado pelo responsável, Record -Kind close$note. Autorização de ajuste ou de commit não vale para o registro de fechamento: mostrar antes o texto proposto e esperar o ok" }
  if (Test-ConfrontPhase $Nb) { return "${review}seguir o confronto na ordem do roteiro, a partir do que já está gravado (Next -View verdict; Next -View suspicions): comparar, reconferir no fonte e fazer o caminho inverso; gravar cada dúvida, inclusive a descartada, com Record -Kind suspicion -Id <mudança>; levar ao responsável uma pergunta por vez e regravar com a resposta antes da próxima; sem dúvida aberta, propor o texto do registro e, gravado ou dispensado pelo responsável, Record -Kind close$note. Autorização de ajuste ou de commit não vale para o registro de fechamento: mostrar antes o texto proposto e esperar o ok" }
  if ($Nb.verdict.completedAt) { return "reapresentar o parecer gravado (Next -View verdict), sem acrescentar exemplo nem conclusão que não esteja nele, terminando com a pergunta literal «$(Get-FinalQuestion $Nb)», e aguardar; com a confirmação, Record -Kind confront $(if ($noRecord) { 'para liberar as decisões (não há registro a abrir nem a criar agora)' } else { 'antes de abrir o registro' })$note" }
  $unread = @(Get-UnreadStudyParts $Nb)
  $walk = if ($unread.Count) { "Percorrer os estudos inteiros (Next -View studies -Part <n>; falta(m) a(s) parte(s) $($unread -join ', '))" } else { 'Com os estudos já percorridos' }
  return "todas as mudanças têm estudo. $walk, reabrir o que liga uma mudança a outra (Next -Id) e gravar o parecer por partes (Record -Kind verdict-part), continuando da última gravada: $(@($Nb.verdict.parts).Count). Se a ferramenta carregou memória com decisões da versão em revisão, declarar no parecer quais assuntos ela trouxe. Por fim, repetir as Fases 1, 2a e 2b, gravar o resultado como parte e Record -Kind verdict-final -RecordName '<caminho esperado do registro da versão em revisão, mesmo que ainda não exista>'$note"
}

# ---- Comandos ----
function Invoke-StatusCommand {
  $nb = Get-OpenPass
  if ($null -eq $nb) {
    $last = @(Get-Passes) | Select-Object -Last 1
    $step = if ($last -and $last.confrontedAt) { "nenhuma passada aberta; a última ($($last.passId)) foi encerrada depois das decisões. Fase 1 repetida só para conferir o commit ou o push não pede passada nova: informar o resultado e parar. Só para nova revisão pedida pelo responsável: rodar" } else { 'nenhuma passada aberta: rodar' }
    $step += ' a Fase 1 (ou usar a saída dela, se acabou de rodar) e abrir do zero com Open -Phase1JsonPath <arquivo>, sem parar para perguntar sobre importação'
    if ($last) { $step += ". Somente se o responsável já pediu reaproveitar estudos da última passada: -ImportFrom $($last.passId)$(if ($last.verdict.issuedAt) { ' -ImportAuthorized' })" }
    [ordered]@{ status = 'ok'; openPass = $false; lastPass = $(if ($last) { $last.passId } else { $null }); nextStep = $step } | ConvertTo-Json -Depth 6
    return
  }
  $version = Get-VersionState $nb
  $waiting = $nb.verdict.completedAt -and -not $nb.confrontedAt
  if ($version -ne 'codeChanged' -and -not $waiting) { $nb.statusCount = [int]$nb.statusCount + 1; Save-Notebook $nb }
  $stop = -not $waiting -and [int]$nb.statusCount -ge $stopAfterStatus
  $guide = if (-not $stop -and $version -ne 'codeChanged' -and (Test-ConfrontPhase $nb)) { Get-ConfrontGuide }
  $result = [ordered]@{
    status = 'ok'; openPass = $true; passId = $nb.passId; openedAt = $nb.openedAt; lastRecordAt = $nb.lastRecordAt
    baseSha = $nb.baseSha; headSha = $nb.headSha; version = $version
    changes = (Get-Summary $nb); verdictParts = @($nb.verdict.parts).Count; verdictComplete = [bool]$nb.verdict.completedAt
    expectedRecord = $(if ($nb['expectedRecord']) { [ordered]@{ path = $nb.expectedRecord.path; existedAtVerdict = $nb.expectedRecord.exists } } else { $null })
    confrontConfirmed = [bool]$nb.confrontedAt; suspicionsRecorded = @($nb.suspicions).Count
    suspicionsToReconfirm = @($nb.suspicions | Where-Object { $_['fromPass'] }).Count
    doubtsWithoutResult = $(if ($nb.confrontedAt) { , @(Get-DoubtsWithoutResult $nb) } else { $null })
    statusWithoutRecord = [int]$nb.statusCount; stop = $stop
    ifNotYours = 'se a conversa não reconhece a passada, perguntar uma vez se continua (Record -Kind continue -Text ...) ou começa outra (Fase 1 e Open -Replace)'
    nextStep = $(if ($guide) { if (Test-NoRecord $nb) { $guideAgainNoRecord } else { $guideAgain } }) + (Get-NextStep $nb $version $stop)
  }
  $result | ConvertTo-Json -Depth 6 -Compress:([bool]$guide)
  if ($guide) { ''; $guide }
}

function Invoke-OpenCommand {
  if (-not $Phase1JsonPath) { Deny 'Open exige -Phase1JsonPath com a saída JSON da Fase 1' }
  $current = @(Get-OpenPasses)
  if ($current.Count -and -not $Replace) { Deny "já existe passada aberta ($(@($current | ForEach-Object { $_.passId }) -join ', ')); ver Status. Para começar outra: -Replace" }
  try { $p1 = (Read-InputText $Phase1JsonPath 'Open') | ConvertFrom-Json -AsHashtable } catch [System.ArgumentException] { Deny 'o arquivo da Fase 1 não é JSON válido' }
  if ($p1 -isnot [System.Collections.IDictionary] -or -not $p1['baseSha'] -or -not $p1['headSha'] -or -not $p1['closureReview']) { Deny 'JSON da Fase 1 sem baseSha, headSha ou closureReview; repetir a Fase 1' }
  if ((Resolve-Commit $p1.baseRef) -ne $p1.baseSha -or (Resolve-Commit 'HEAD') -ne $p1.headSha) { Deny 'HEAD ou base não são mais os da Fase 1 informada; repetir a Fase 1' }
  $source = $null
  if ($ImportFrom) {
    $source = Read-Notebook $ImportFrom
    if ($source.verdict.issuedAt -and -not $ImportAuthorized) { Deny "o parecer da passada $ImportFrom já tinha saído; aproveitar os estudos depende de autorização do responsável (-ImportAuthorized)" }
  }

  $known = @(@($p1.closureReview.recordsInRange) + @("$RecordName".Split('|')) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().Replace('\', '/') })
  if ($source) { $known += @($source.records) }
  $unknownRecords = @()
  if ($known.Count) {
    # Com a caixa exata do Git, para a exclusão valer também fora do delta.
    $tree = @(foreach ($sha in @($p1.headSha, $p1.baseSha)) { (Invoke-GitText -Arguments @('ls-tree', '-r', '-z', '--name-only', $sha)).Split([char]0) })
    $found = @($tree | Where-Object { $_ -and $known -contains $_ } | Sort-Object -Unique -CaseSensitive)
    $unknownRecords = @($known | Where-Object { $found -notcontains $_ } | Sort-Object -Unique)
    $known = @($found + $unknownRecords)
  }
  $delta = Get-Delta $p1.baseSha $p1.headSha $p1.closureReview.recordPattern $known
  $passId = '{0}-{1}' -f (Get-Date).ToString('yyyyMMdd-HHmmss'), [guid]::NewGuid().ToString('N').Substring(0, 4)
  $dir = Get-PassDir $passId
  [void][System.IO.Directory]::CreateDirectory((Join-Path $dir 'material'))
  $changes = [System.Collections.Generic.List[object]]::new()
  $chars = 0; $pieceTotal = 0
  $pairs = Get-DocumentPairs $delta $p1.baseSha $p1.headSha $p1.closureReview.recordPattern
  $knownContent = @{}
  $recordIndex = if (@($delta.files | Where-Object { $_.path -like '*.zip' }).Count) { Get-RecordIndex $delta $p1.baseSha $p1.headSha $p1.closureReview.recordPattern }
  if (@($delta.files | Where-Object { $_.status -eq 'A' -and $_.path -like '*.zip' }).Count) {
    foreach ($f in $delta.files) {
      if ($f.status -eq 'D' -or $f.newMode -eq '160000' -or $f.path -like '*.zip') { continue }
      $key = Get-ContentKey (Invoke-GitBytes -Arguments @('cat-file', 'blob', $f.newBlob))
      if (-not $knownContent.ContainsKey($key)) { $knownContent[$key] = $f.path }
    }
  }
  foreach ($file in @($delta.files | Sort-Object { Get-DeliveryRank $_.path }, path)) {
    foreach ($c in @(New-FileChanges $file $pairs[$file.path] $knownContent $recordIndex)) {
      $changeId = 'M{0:d3}' -f ($changes.Count + 1)
      $blobFiles = @(); $isWorkbook = $false
      if ($c.binary) {
        [void][System.IO.Directory]::CreateDirectory((Join-Path $dir 'binarios'))
        $ext = [System.IO.Path]::GetExtension($file.path)
        if ($file.status -ne 'D') { $blobFiles += "binarios/$changeId-novo$ext"; [System.IO.File]::WriteAllBytes((Join-Path $dir $blobFiles[-1]), $c.newBytes) }
        if ($file.status -ne 'A') { $blobFiles += "binarios/$changeId-anterior$ext"; [System.IO.File]::WriteAllBytes((Join-Path $dir $blobFiles[-1]), $c.oldBytes) }
        $isWorkbook = $ext -in @('.xlsx', '.xlsm') -and $null -ne (ConvertFrom-Workbook $(if ($file.status -eq 'D') { $c.oldBytes } else { $c.newBytes }))
      } else {
        [System.IO.File]::WriteAllText((Join-Path $dir "material/$changeId.txt"), ($c.lines -join "`n") + "`n", $utf8)
        foreach ($l in $c.lines) { $chars += $l.Length + 1 }
        $pieceTotal += (Split-Pieces $c.lines).Count
      }
      $changes.Add([ordered]@{
          id = $changeId; path = $file.path; gitStatus = $file.status; unit = $c.unit; hash = $c.hash
          binary = $c.binary; extracted = $false; blobFiles = $blobFiles; workbook = $isWorkbook
          recordEntries = $(if ($c.PSObject.Properties['recordEntries']) { @($c.recordEntries) } else { @() })
          comparedWith = $(if ($c.PSObject.Properties['comparedWith']) { $c.comparedWith } else { $null })
          strikeMarked = $false; pairBlob = $(if ($c.PSObject.Properties['pairBlob']) { $c.pairBlob } else { $null })
          status = 'pending'; imported = $false; reason = $null; notes = @(); study = $null
        })
    }
  }

  $importedCount = 0; $importedHead = $null
  if ($source) {
    # Estudo que a passada de origem ainda não tinha conferido leva junto o commit dele.
    $importedHead = if (@($source.changes | Where-Object { Test-ImportedPending $_ }).Count) { Get-ImportedHead $source } else { $source.headSha }
    $byKey = @{}
    foreach ($c in @($source.changes)) { $byKey["$($c.path)`n$($c.unit)"] = $c }
    $newIdOf = @{}
    foreach ($c in $changes) {
      $s = $byKey["$($c.path)`n$($c.unit)"]
      if ($null -eq $s -or $s.hash -ne $c.hash) { continue }
      # Estudo de cópia, que só viu o nome do par, não vale quando o trecho deixa de ser esse.
      if ("$($s['comparedWith'])".StartsWith('mesmo conteúdo de ') -and $s.comparedWith -cne $c.comparedWith) { continue }
      # Estudo feito sobre uma diferença só vale se o outro arquivo dela também for o mesmo.
      $isDiff = 'diferença em relação a '
      if ("$($s['comparedWith'])".StartsWith($isDiff) -or "$($c.comparedWith)".StartsWith($isDiff)) {
        # E se ele não for registro de fechamento: pode ter sido apontado como tal só agora.
        if ($c.binary -and @($delta.records) -contains $s.comparedWith.Substring($isDiff.Length)) { continue }
        $pairNow = if ($c.binary) { Get-PathBlob $p1 $s.comparedWith.Substring($isDiff.Length) } else { $c.pairBlob }
        if (-not $s['pairBlob'] -or $s['pairBlob'] -ne $pairNow) { continue }
        $c.pairBlob = $pairNow
      }
      if ($c.binary -and $s.extracted) {
        [System.IO.File]::Copy((Join-Path (Get-PassDir $source.passId) "material/$($s.id).txt"), (Join-Path $dir "material/$($c.id).txt"))
        $c.extracted = $true; $c.comparedWith = $s['comparedWith']; $c.strikeMarked = [bool]$s['strikeMarked']
      }
      if ($null -ne $s.study) { $newIdOf[$s.id] = $c.id; $c.imported = $true }
    }
    foreach ($c in @($changes | Where-Object { $_.imported })) {
      $s = $byKey["$($c.path)`n$($c.unit)"]
      if ($s.study.Contains('sameAs') -and $newIdOf.ContainsKey($s.study.sameAs)) { $c.study = [ordered]@{ sameAs = $newIdOf[$s.study.sameAs] } }
      else { $c.study = Get-RootStudy $source $s }
      $importedCount++
    }
  }

  $local = @(Get-LocalChanges @($delta.files | ForEach-Object { $_.path }))
  $warnings = [System.Collections.Generic.List[string]]::new()
  if ($local.Count) { $warnings.Add("arquivos do delta com alteração local: $($local -join '; '). A passada lê os commits; as Fases 1, 2a e 2b leem o disco. Declarar no parecer") }
  if ($unknownRecords.Count) { $warnings.Add("registro de fechamento informado e não encontrado no intervalo: $($unknownRecords -join '; '). Conferir o caminho, a partir da raiz") }
  if ($delta.renameUnresolved) {
    $newDocs = @($delta.files | Where-Object { $_.status -eq 'A' -and (Get-DeliveryRank $_.path) -ge 3 } | ForEach-Object { $_.path })
    if ($newDocs.Count) { $warnings.Add("registro de fechamento removido sem destino identificado pelo Git; confirmar com o responsável, só pelo nome, se algum destes é o registro: $($newDocs -join '; '). Se for, Open -Replace -RecordName '<caminho>'") }
  }
  if ((Invoke-GitText -Arguments @('rev-list', '--count', "$($p1.headSha)..$($p1.baseSha)")).Trim() -ne '0') { $warnings.Add('a base tem commits que não estão no HEAD: o delta inclui a reversão deles; integrar o remoto antes de fechar') }
  if (-not (Invoke-GitText -Arguments @('check-ignore', 'Temp/xpz-pre-push/fechamento') -OkExit @(0, 1)).Trim()) { $warnings.Add('Temp/ não está ignorada pelo Git nesta pasta; não versionar o caderno') }

  $nb = [ordered]@{
    kind = 'xpz-kb-closure-pass'; schemaVersion = 1; passId = $passId; openedAt = (Get-Now); closedAt = $null; closeReason = $null
    baseRef = $p1.baseRef; baseSha = $p1.baseSha; headSha = $p1.headSha; deltaSignature = $delta.signature
    recordPattern = $p1.closureReview.recordPattern; records = @($delta.records)
    localChanges = $local; importedFrom = $(if ($source) { $source.passId } else { $null })
    importedHeadSha = $importedHead; importReview = $null
    salt = [guid]::NewGuid().ToString('N'); statusCount = 0; lastRecordAt = $null; continuations = @()
    changes = $changes.ToArray(); verdict = [ordered]@{ parts = @(); completedAt = $null; issuedAt = $null }
    studiesRead = @(); expectedRecord = $null; confrontedAt = $null; suspicions = @()
  }
  Save-Notebook $nb
  # As abertas só são encerradas depois que a nova está gravada por inteiro.
  foreach ($c in $current) { $c.closedAt = Get-Now; $c.closeReason = "$replacedBy$passId"; Save-Notebook $c }
  $s = Get-Summary $nb
  return [ordered]@{
    status = 'ok'; passId = $passId; baseSha = $nb.baseSha; headSha = $nb.headSha
    files = @($delta.files).Count; changes = $s.total; pieces = $pieceTotal; sizeKB = [Math]::Ceiling($chars / 1024)
    binariesWithoutText = $s.binariesWithoutText; importedToConfirm = $importedCount
    recordsByNameOnly = @($delta.records); warnings = $warnings.ToArray()
    nextStep = 'informar o tamanho ao responsável (só aviso de esforço; binário sem texto não entra na conta e o contexto é adicional), pedir que não entre commit nesta pasta até o fim da revisão e seguir com Next'
  }
}

function Write-CurrentPiece {
  # Trecho em curso da mudança dada ou, sem ela, da primeira pendente.
  param($Nb, $Change, [int]$Number = 0)
  if ($null -eq $Change) { $Change = Get-FirstPending $Nb }
  if ($null -eq $Change) { '=== todas as mudanças têm estudo ==='; Get-NextStep $Nb 'same' $false; return }
  if (Test-ImportedPending $Change) { Write-Pages 'estudos aproveitados a conferir' @(Get-ImportReviewLines $Nb) $Number; return }
  $pieces = Get-MaterialPieces $Nb $Change
  if ($Number -lt 1) { $Number = @($Change.notes).Count + 1 }
  if ($Number -gt $pieces.Count) { Deny "$($Change.id) tem $($pieces.Count) trecho(s)" }
  Format-Piece $Nb $Change $pieces 'm' $Number
}

function Invoke-NextCommand {
  $nb = Get-OpenPass
  if ($null -eq $nb) { Deny 'nenhuma passada aberta; ver Status' }
  $outdated = (Get-VersionState $nb) -eq 'codeChanged'
  # Com as decisões em andamento, o que já está gravado continua legível para fechar o registro.
  if ($outdated -and -not ($View -in @('verdict', 'suspicions') -and (Test-ConfrontPhase $nb))) { Deny "o código mudou desde a abertura da passada; refazer a Fase 1 e abrir passada nova: $(Get-ImportHint $nb)" }
  switch ($View) {
    'studies' {
      $lines = @(Get-StudiesLines $nb $Id)
      # Só conta com todas as mudanças estudadas: é a leitura que antecede o parecer.
      if (-not $Id -and (Get-Summary $nb).pending -eq 0) {
        $shown = [Math]::Max(1, $Part)
        if (@(Get-UnreadStudyParts $nb) -contains $shown) { $nb['studiesRead'] = @(@($nb['studiesRead'] | Where-Object { $_ }) + $shown); Save-Notebook $nb }
      }
      Write-Pages "estudos da passada $($nb.passId)" $lines; return
    }
    'notes' {
      if (-not $Id) { Deny '-View notes exige -Id' }
      $lines = [System.Collections.Generic.List[string]]::new(); $n = 0
      foreach ($note in @((Get-Change $nb $Id).notes)) { $n++; $lines.Add("--- trecho $n"); foreach ($l in (Split-Lines $note)) { Add-DisplayLine $lines ' ' '' $l } }
      Write-Pages "notas de $Id" $lines.ToArray(); return
    }
    'verdict' {
      $lines = [System.Collections.Generic.List[string]]::new()
      if (-not $nb.verdict.completedAt) { $lines.Add('[parecer ainda não concluído]') }
      if ($outdated) { $lines.Add("[só para consulta: vale para o headSha $($nb.headSha), não para o HEAD atual; não reapresentar como parecer]") }
      foreach ($l in (Split-Lines (Get-VerdictText $nb (-not $outdated)))) { for ($p = 0; $p -eq 0 -or $p -lt $l.Length; $p += $segmentChars) { $lines.Add($l.Substring($p, [Math]::Min($segmentChars, $l.Length - $p))) } }
      Write-Pages "parecer da passada $($nb.passId)" $lines.ToArray(); return
    }
    'suspicions' {
      if (-not $nb.confrontedAt) { Deny 'o confronto ainda não foi confirmado' }
      $lines = [System.Collections.Generic.List[string]]::new()
      foreach ($x in @($nb.suspicions)) { $lines.Add("--- $($x.title)$(if ($x['changes']) { " [$(@($x.changes) -join ', ')]" })$(if ($x['fromPass']) { " [trazida da passada $($x.fromPass); ainda não reconferida nesta]" })"); foreach ($l in (Split-Lines $x.text)) { Add-DisplayLine $lines ' ' '' $l } }
      Write-Pages 'suspeitas confrontadas' $lines.ToArray(); return
    }
  }
  $first = Get-FirstPending $nb
  if ($Id) {
    $change = Get-Change $nb $Id
    if ($change.status -eq 'pending' -and -not $change.imported -and $change.id -ne $first.id) { Deny "$Id ainda não foi estudada; a próxima da ordem é $($first.id) (Next)" }
    $pieces = Get-MaterialPieces $nb $change
    $number = if ($Part -gt 0) { $Part } elseif (Test-InSequence $change) { @($change.notes).Count + 1 } else { 1 }
    if ($number -gt $pieces.Count) { Deny "$Id tem $($pieces.Count) trecho(s)" }
    Format-Piece $nb $change $pieces 'm' $number; return
  }
  Write-CurrentPiece $nb $null $Part
}

function Assert-Codes {
  param($Nb, $Change)
  $given = @("$Codes".Split([char[]]", `t", [System.StringSplitOptions]::RemoveEmptyEntries)) -join ','
  if ($given -eq ((Get-PieceCodes $Nb $Change 'm' $Part) -join ',')) { return }
  Deny "códigos não conferem com o trecho $Part de $($Change.id): informar os três, na ordem. Se algum não apareceu, a saída foi cortada: ler a parte que faltou, e não só os códigos, ou repetir Next"
}

function Assert-PreviousPath {
  # O par existe no intervalo, não é registro de fechamento e não fecha um ciclo.
  param($Nb, $Change, [string]$Path)
  if ([regex]::IsMatch($Path, $Nb.recordPattern) -or @($Nb.records) -contains $Path) { Deny 'registro de fechamento não serve de versão anterior' }
  $known = @(@($Nb.headSha, $Nb.baseSha) | Where-Object { (Invoke-GitText -Arguments @('ls-tree', '-z', '--name-only', $_, '--', ":(top,literal)$Path") -OkExit @(0, 128)).Trim([char]0) -ceq $Path })
  if ($known.Count -eq 0) { Deny "arquivo não encontrado no intervalo: $Path (caminho a partir da raiz, com a caixa exata)" }
  $at = $Path
  for ($i = 0; $i -le @($Nb.changes).Count; $i++) {
    if ($at -eq $Change.path) { Deny "$Path já é mostrado como diferença em relação a este arquivo; um dos dois precisa vir inteiro" }
    $next = @($Nb.changes | Where-Object { $_.path -eq $at -and "$($_['comparedWith'])" -like 'diferença em relação a *' })
    if ($next.Count -eq 0) { return $known[0] }
    $at = $next[0].comparedWith.Substring('diferença em relação a '.Length)
  }
}

function Invoke-RecordCommand {
  if (-not $Kind) { Deny 'Record exige -Kind' }
  $nb = Get-OpenPass
  if ($null -eq $nb) { Deny 'nenhuma passada aberta; ver Status' }
  $change = $null; $guide = $null
  if ($Kind -in @('study', 'notes', 'extraction', 'impossible')) {
    if (-not $Id) { Deny "$Kind exige -Id" }
    $change = Get-Change $nb $Id
    if ($nb.verdict.completedAt -and $change.status -ne 'pending') { $nb.verdict.completedAt = $null }
  }
  # study, notes, extraction e impossible ficam de fora de propósito: tratam do trecho já
  # entregue, e recusar perderia trabalho pronto. A resposta manda abrir passada nova, que só
  # aproveita estudo de trecho idêntico e depois de confirmado.
  if ($Kind -in @('confirm-study', 'verdict-part', 'verdict-final', 'confront', 'suspicion') -and (Get-VersionState $nb) -eq 'codeChanged') { Deny "o código mudou desde a abertura da passada; $(Get-ImportHint $nb)" }
  $pending = (Get-Summary $nb).pending
  switch ($Kind) {
    { $_ -in @('study', 'notes') } {
      if ($change.binary -and -not $change.extracted) { Deny "$Id é binário sem texto extraído: gravar extraction ou impossible" }
      if ($Part -lt 1) { Deny "$Kind exige -Part" }
      Assert-Codes $nb $change
      $count = (Get-MaterialPieces $nb $change).Count
      $current = @($change.notes).Count + 1
      $sequential = Test-InSequence $change
      if ($sequential -and $Part -ne $current) { Deny "o trecho em curso de $Id é o $current" }
    }
    'notes' {
      if (-not $sequential) { Deny "notas só cabem em mudança ainda não estudada" }
      if ($Part -eq $count) { Deny "este é o último trecho de ${Id}: gravar o estudo (-Kind study)" }
      $note = if ($InputPath) { Read-InputText $InputPath 'a nota' } else { $Text }
      if ([string]::IsNullOrWhiteSpace($note)) { Deny 'notes exige -Text ou -InputPath com a nota' }
      $change.notes = @($change.notes) + @($note)
    }
    'confirm-study' {
      if ($Id) { Deny 'confirm-study vai sem -Id: confirma de uma vez os estudos aproveitados. O que a mudança nova afetou se corrige antes, com Record -Kind study' }
      $items = @($nb.changes | Where-Object { Test-ImportedPending $_ })
      if ($items.Count -eq 0) { Deny 'não há estudo aproveitado a conferir' }
      if ($pending -gt $items.Count) { Deny "ainda há $($pending - $items.Count) mudança(s) nova(s) a estudar; é por elas que se julga o que continua valendo: Next" }
      if ([string]::IsNullOrWhiteSpace($Text)) { Deny 'confirm-study exige -Text com o que mudou, os estudos corrigidos e por que os demais continuam valendo' }
      foreach ($c in $items) { $c.status = 'studied' }
      $nb['importReview'] = $Text
    }
    'study' {
      if ($sequential -and $Part -lt $count) { Deny "$Id tem $count trechos: gravar notas neste e o estudo no último" }
      if ($SameAs) {
        if ($SameAs -eq $Id) { Deny '-SameAs deve apontar outra mudança' }
        if (@($nb.changes | Where-Object { $null -ne $_.study -and $_.study.Contains('sameAs') -and $_.study.sameAs -eq $Id }).Count) { Deny "$Id já serve de estudo para outras mudanças; gravar estudo próprio" }
        $target = Get-Change $nb $SameAs
        if ($target.status -ne 'studied') { Deny "$SameAs ainda não foi estudada" }
        $change.study = [ordered]@{ sameAs = $(if ($target.study.Contains('sameAs')) { $target.study.sameAs } else { $target.id }) }
      } else { $change.study = Read-Study $InputPath }
      $change.status = 'studied'; $change.reason = $null
    }
    'extraction' {
      if (-not $change.binary) { Deny "$Id não é binário" }
      if ($change.status -eq 'studied') { Deny "$Id já foi estudada" }
      $display = [System.Collections.Generic.List[string]]::new()
      $texts = [ordered]@{}
      $label = if ($change.gitStatus -eq 'D') { 'VERSÃO REMOVIDA' } else { 'VERSÃO NOVA' }
      $isModified = $change.gitStatus -notin @('A', 'D')
      $pairName = if ($isModified) { 'versão anterior deste arquivo' } elseif ($PreviousPath) { $PreviousPath.Trim().Replace('\', '/') } else { '' }
      if ($change.gitStatus -eq 'D' -and ($PreviousPath -or $OldInputPath)) { Deny 'arquivo removido não tem versão anterior a comparar' }
      $book = $null; $oldBook = $null; $w = $null; $discarded = ''
      $equalNote = '[o texto extraído é igual; se os arquivos diferem, é em algo que a extração não mostra, como formatação ou imagem]'
      $pdf = if ($change.path -like '*.pdf') { Read-PdfText (Join-Path (Get-PassDir $nb.passId) $change.blobFiles[0]) }
      $isPdfRead = $null -ne $pdf -and $pdf.status -eq 'ok'
      if ($isPdfRead) {
        $refusal = "$Id é PDF com texto, e o próprio caderno o lê: repetir sem -InputPath e -OldInputPath$(if ($change.gitStatus -eq 'A') { '; se for versão nova de outro PDF, só com -PreviousPath' })"
        if ($InputPath) { Deny $refusal }
        $oldPdf = $null
        if ($isModified) { $oldPdf = Read-PdfText (Join-Path (Get-PassDir $nb.passId) $change.blobFiles[1]) }
        elseif ($pairName) {
          $commit = Assert-PreviousPath $nb $change $pairName
          $pairFile = Join-Path (Get-PassDir $nb.passId) "binarios/$Id-par.pdf"
          [System.IO.File]::WriteAllBytes($pairFile, (Invoke-GitBytes -Arguments @('cat-file', 'blob', "${commit}:$pairName")))
          $oldPdf = Read-PdfText $pairFile
          if ($oldPdf.status -ne 'ok' -and -not $OldInputPath) { Deny "$pairName não é PDF que o caderno leia: conferir o caminho, repetir sem -PreviousPath ou, se houver o texto dele extraído por outro meio, juntar -OldInputPath" }
        }
        $oldText = $null
        if ($null -ne $oldPdf -and $oldPdf.status -eq 'ok') {
          if ($OldInputPath) { Deny "$refusal. O caderno também lê a versão anterior" }
          $oldText = $oldPdf.text
          if (@($oldPdf.pagesWithoutText).Count) { $display.Add("[versão anterior com páginas sem texto, talvez escaneadas: $(@($oldPdf.pagesWithoutText) -join ', '). O que só elas têm aparece aqui como novo; dizer no estudo]") }
        } elseif ($OldInputPath) {
          if (-not $pairName) { Deny $refusal }
          $oldText = Read-InputText $OldInputPath 'a extração'
          $display.Add('[texto da versão anterior trazido de fora: nela o riscado pode não aparecer, e diferença de quebra de linha pode ser só da extração]')
        }
        $display.Add("[PDF de $($pdf.pages) página(s); texto riscado: $(if (@($pdf.struckPages).Count) { "páginas $(@($pdf.struckPages) -join ', ')" } else { 'nenhum' })]")
        if (@($pdf.pagesWithoutText).Count) { $display.Add("[páginas sem texto, talvez escaneadas: $(@($pdf.pagesWithoutText) -join ', '). Não abrir como imagem; dizer no estudo que não foram lidas]") }
        if (@($pdf.runningLines).Count) { $display.Add("[cabeçalho e rodapé repetidos: mostrados uma vez só, no início; # é o número que muda com a página]") }
        $texts[$label] = $pdf.text
        if ($null -ne $oldText) {
          $texts['VERSÃO ANTERIOR'] = $oldText
          $w = ConvertTo-PairMaterial $oldText $pdf.text "[PDF: só a diferença em relação a: $pairName]" $equalNote
        } elseif ($isModified) { $display.Add('[não consegui ler a versão anterior; só a nova é mostrada. Se o responsável autorizar outro meio de extrair o texto dela, repetir com -OldInputPath]') }
      } elseif ($change['workbook']) {
        if ($InputPath -or $OldInputPath) { Deny "$Id é planilha, e o próprio caderno a lê: repetir sem -InputPath e -OldInputPath$(if ($change.gitStatus -eq 'A') { '; se for versão nova de outra planilha, só com -PreviousPath' })" }
        $blobAt = { param([int]$Index) [System.IO.File]::ReadAllBytes((Join-Path (Get-PassDir $nb.passId) $change.blobFiles[$Index])) }
        $book = ConvertFrom-Workbook (& $blobAt 0)
        if ($null -eq $book) { Deny "não consegui ler a planilha de $Id" }
        if ($isModified) { $oldBook = ConvertFrom-Workbook (& $blobAt 1) }
        elseif ($pairName) {
          $commit = Assert-PreviousPath $nb $change $pairName
          $oldBook = ConvertFrom-Workbook (Invoke-GitBytes -Arguments @('cat-file', 'blob', "${commit}:$pairName"))
          if ($null -eq $oldBook) { Deny "$pairName não é planilha que o caderno leia: conferir o caminho ou repetir sem -PreviousPath" }
        }
        if ($book.unread.Count) { $display.Add("[não lido nesta planilha: $($book.unread -join ', '); abrir o arquivo se for preciso]") }
        $gone = @(if ($null -ne $oldBook) { $oldBook.unread | Where-Object { $book.unread -notcontains $_ } })
        if ($gone.Count) { $display.Add("[a versão anterior tinha, e a nova não tem, conteúdo que o caderno não lê: $($gone -join ', '); abrir a anterior se for preciso]") }
        if ($null -ne $oldBook) { $w = ConvertTo-PairMaterial (Format-WorkbookCells $oldBook) (Format-WorkbookCells $book) "[planilha: só a diferença em relação a: $pairName. Cada linha é uma célula: chave da linha | coluna: valor]" $equalNote }
        if ($null -eq $w) {
          $texts[$label] = Format-WorkbookRows $book
          if ($isModified -and $null -ne $oldBook) { $texts['VERSÃO ANTERIOR'] = Format-WorkbookRows $oldBook }
          elseif ($isModified) { $display.Add('[não consegui ler a versão anterior; só a nova é mostrada]') }
        }
      } else {
        if ($null -ne $pdf -and -not $InputPath) {
          if ($pdf.status -eq 'no-text') { Deny "$Id é PDF sem texto (escaneado). Não abrir como imagem: perguntar ao responsável se ele autoriza outro meio (OCR, com o texto em -InputPath) ou se fica como impossibilidade (Record -Kind impossible -Text '<motivo>')" }
          if ($pdf.status -eq 'no-library') { Deny "falta Python 3 com pdfplumber (python -m pip install pdfplumber) para o caderno ler PDF e marcar o riscado. Pedir ao responsável que instale ou, se não der, extrair com outra ferramenta e repetir com -InputPath$(if ($pairName) { ' e -OldInputPath' })" }
          Deny "o caderno não conseguiu ler este PDF ($($pdf['detail'])). Extrair com outra ferramenta e repetir com -InputPath$(if ($pairName) { ' e -OldInputPath' }), ou Record -Kind impossible com o motivo"
        }
        $texts[$label] = Read-InputText $InputPath 'a extração'
        if ($isModified) {
          if (-not $OldInputPath) { Deny 'binário modificado: informar também -OldInputPath, com o texto da versão anterior' }
        } elseif ($PreviousPath -or $OldInputPath) {
          if (-not $PreviousPath -or -not $OldInputPath) { Deny 'comparar com outro arquivo exige os dois: -PreviousPath (caminho dele no repositório) e -OldInputPath (texto extraído dele)' }
          [void](Assert-PreviousPath $nb $change $pairName)
        }
        if ($pairName) {
          $texts['VERSÃO ANTERIOR'] = Read-InputText $OldInputPath 'a extração'
          $w = ConvertTo-PairMaterial $texts['VERSÃO ANTERIOR'] $texts[$label] "[texto extraído: só a diferença em relação a: $pairName]" $equalNote
          if ($null -eq $w -and $texts[$label].Length -gt $pieceChars) {
            # Entregar tudo sem avisar já custou uma revisão: quem extraiu decide.
            if ([string]::IsNullOrWhiteSpace($Text)) { Deny "a comparação não reduz o texto: quase toda linha saiu diferente. Conferir se o par é o certo e se a extração não põe em cada linha algo que muda sozinho (endereço, número de linha ou de página), e refazer os dois textos do mesmo modo. Se os documentos forem mesmo muito diferentes, repetir com -Text '<motivo>': o texto novo vem inteiro" }
            $discarded = $Text
          }
        }
      }
      if ($null -eq $w -and $change.gitStatus -eq 'A') {
        if ($texts.Contains('VERSÃO ANTERIOR')) { $texts.Remove('VERSÃO ANTERIOR') }
        if ($pairName) { $display.Add("[texto inteiro: a comparação com $pairName não o reduz$(if ($discarded) { ": $discarded" })]") }
      }
      $change['comparedWith'] = $(if ($null -ne $w -and $change.gitStatus -eq 'A') { "diferença em relação a $pairName" } else { $null })
      $change['pairBlob'] = $(if ($change.comparedWith) { Get-PathBlob $nb $pairName } else { $null })
      if ($null -ne $w) { $display.AddRange([string[]]$w.lines); $texts.Clear() }
      foreach ($t in $texts.Keys) { $display.Add("--- $t (texto extraído)"); $n = 0; foreach ($l in (Split-Lines $texts[$t])) { $n++; Add-DisplayLine $display ' ' "$n" $l } }
      Write-PassFile $nb.passId "material/$Id.txt" (($display -join "`n") + "`n")
      Move-SharedStudy $nb $change
      $change['strikeMarked'] = $isPdfRead
      $change.extracted = $true; $change.notes = @(); $change.study = $null; $change.imported = $false; $change.status = 'pending'
    }
    'impossible' {
      if ([string]::IsNullOrWhiteSpace($Text)) { Deny 'impossible exige -Text com o motivo concreto; tamanho, custo e tempo não são impossibilidade' }
      if ($change.status -eq 'studied') { Deny "$Id já foi estudada" }
      Move-SharedStudy $nb $change
      $change.status = 'impossible'; $change.reason = $Text; $change.study = $null; $change.imported = $false
    }
    'verdict-part' {
      if ($pending) { Deny "parecer recusado: $pending mudança(s) sem estudo; ver Next" }
      $entry = [ordered]@{ title = $Text; text = (Read-InputText $InputPath 'a parte do parecer'); at = (Get-Now) }
      $parts = @($nb.verdict.parts)
      if ($Part -gt $parts.Count) { Deny "o parecer tem $($parts.Count) parte(s); sem -Part, a parte entra no fim" }
      if ($Part -gt 0) { $parts[$Part - 1] = $entry } else { $parts += $entry }
      $nb.verdict.parts = $parts; $nb.verdict.completedAt = $null
    }
    'verdict-final' {
      if ($pending) { Deny "parecer recusado: $pending mudança(s) sem estudo; ver Next" }
      if (@($nb.verdict.parts).Count -eq 0) { Deny 'nenhuma parte do parecer gravada' }
      $unread = @(Get-UnreadStudyParts $nb)
      if ($unread.Count) { Deny "parecer recusado: falta percorrer a(s) parte(s) $($unread -join ', ') dos estudos (Next -View studies -Part <n>). Ler cada uma procurando o que liga uma mudança a outra, corrigir ou completar as partes do parecer e repetir verdict-final" }
      # Depois da confirmação, o registro pode ter sido criado por esta própria revisão.
      if (-not ($nb.confrontedAt -and $nb['expectedRecord'])) { $nb['expectedRecord'] = Get-ExpectedRecord $nb $RecordName }
      $nb.localChanges = @(Get-LocalChanges @($nb.changes | ForEach-Object { $_.path }))
      $nb.verdict.completedAt = Get-Now
      if (-not $nb.verdict.issuedAt) { $nb.verdict.issuedAt = $nb.verdict.completedAt }
      Write-PassFile $nb.passId 'parecer.md' (Get-VerdictText $nb)
    }
    'confront' {
      if (-not $nb.verdict.completedAt) { Deny 'o parecer ainda não foi concluído' }
      $guide = Get-ConfrontGuide
      # Só agora: antes do parecer, elas trariam o que o registro diz.
      if (-not $nb.confrontedAt -and ($prior = Get-PriorDecisions $nb)) {
        $nb.suspicions = @($prior.suspicions | ForEach-Object { [ordered]@{ title = $_.title; text = $_.text; at = $_.at; fromPass = $(if ($_['fromPass']) { $_.fromPass } else { $prior.passId }) } })
      }
      $nb.confrontedAt = Get-Now
    }
    'suspicion' {
      if (-not $nb.confrontedAt) { Deny 'o confronto ainda não foi confirmado pelo responsável' }
      if ([string]::IsNullOrWhiteSpace($Text)) { Deny 'suspicion exige -Text com a rodada e o assunto' }
      $previous = @($nb.suspicions | Where-Object { $_.title -eq $Text -and $_['changes'] }) | Select-Object -First 1
      $cited = @(if ($Id) { $Id.Split([char[]]", `t", [System.StringSplitOptions]::RemoveEmptyEntries) | ForEach-Object { (Get-Change $nb $_).id } } elseif ($previous) { $previous.changes })
      $nb.suspicions = @($nb.suspicions | Where-Object { $_.title -ne $Text }) + @([ordered]@{ title = $Text; changes = $cited; text = (Read-InputText $InputPath 'a suspeita'); at = (Get-Now) })
    }
    'continue' {
      if ([string]::IsNullOrWhiteSpace($Text)) { Deny 'continue exige -Text com a resposta do responsável' }
      $nb.continuations = @($nb.continuations) + @([ordered]@{ at = (Get-Now); text = $Text })
    }
    'close' {
      if ([string]::IsNullOrWhiteSpace($Text)) { Deny 'close exige -Text com o motivo' }
      # Com o código mudado, suspicion é recusada, e encerrar com a limitação tem de ser possível.
      if ($nb.confrontedAt -and (Get-VersionState $nb) -ne 'codeChanged') {
        $open = @(Get-DoubtsWithoutResult $nb)
        if ($open.Count) { Deny "encerramento recusado: dúvida do parecer sem resultado gravado em $($open -join ', '). Gravar o que se concluiu de cada uma, com o motivo, em Record -Kind suspicion -Id <mudança> -Text <assunto> -InputPath <arquivo>; se a mudança tiver mais de uma dúvida, tratar todas. Se o responsável decidiu parar antes de tratá-la, gravar isso como resultado" }
      }
      $nb.closedAt = Get-Now; $nb.closeReason = $Text
    }
  }
  $nb.statusCount = 0; $nb.lastRecordAt = Get-Now
  $summary = Get-Summary $nb
  if ($summary.pending -gt 0) { $nb['studiesRead'] = @() }
  Save-Notebook $nb
  # Depois de nota, o trecho seguinte é o da mesma mudança; depois de estudo, o da próxima.
  $follow = $null -ne $change -and ($Kind -eq 'notes' -or $summary.pending -gt 0)
  $version = if ($null -ne $change -or $Kind -eq 'confront') { Get-VersionState $nb } else { 'same' }
  if ($version -eq 'codeChanged') { $follow = $false }
  if ($guide -and -not (Test-ConfrontPhase $nb)) { $guide = $null }
  $step = if ($nb.closedAt -and $nb.confrontedAt) { 'passada encerrada; isso não declara a versão fechada. Antes de dar a revisão por terminada: listar, com git status, os arquivos que ela alterou, inclusive o registro, sem misturar os que não são dela, e, se houver, pedir ao responsável autorização para o commit, com a mensagem proposta. Correção de gate em block é agora, com autorização própria. Depois do commit, repetir a Fase 1 e informar o resultado, sem abrir passada nova' } elseif ($nb.closedAt) { 'passada encerrada' } elseif ($follow) { if ($summary.pending -gt $summary.importedToConfirm) { 'estudar o trecho abaixo' } else { 'conferir de uma vez os estudos aproveitados, abaixo' } } else { Get-NextStep $nb $version $false }
  if ($guide) { $step = $(if (Test-NoRecord $nb) { $guideFirstNoRecord } else { $guideFirst }) + $step }
  $openDoubts = @(if ($Kind -eq 'verdict-final') { Get-OpenDoubts $nb })
  if ($openDoubts.Count) { $step = "conferir openDoubts, que saem no parecer como abertas: se outra mudança já respondeu alguma, regravar sem ela o estudo dono da dúvida e repetir verdict-final; depois, $step" }
  $result = [ordered]@{ status = 'ok'; passId = $nb.passId; recorded = $Kind; id = $(if ($Id) { $Id } else { $null }); changes = $summary; nextStep = $step }
  if ($Kind -eq 'verdict-final') { $result.expectedRecord = $nb.expectedRecord; $result.openDoubts = $openDoubts }
  if ($Kind -in @('confront', 'suspicion')) { $result.doubtsWithoutResult = @(Get-DoubtsWithoutResult $nb) }
  $isCodeStudy = $Kind -eq 'study' -and -not $SameAs -and (Get-DeliveryRank $change.path) -le 1
  $warnings = @()
  if ($isCodeStudy -and @($change.study.doubts | Where-Object { $_ -notmatch '(?i)caso real' }).Count) {
    $warnings += "$Id é código e tem dúvida sem o caso real: seguir o caminho da ação do usuário até o efeito, com as condições que envolvem cada chamada, e regravar com «caso real: ...»; sem esse caminho, escrever «caso real não confirmado» e não dar exemplo"
  }
  if ($isCodeStudy -and @(Get-ExternalConsults $change.study).Count -eq 0) {
    $warnings += "$Id é código e o estudo não registra consulta fora do caderno (chamadores, regras, definições); se faltou, consultar e regravar. Sem isso, sai no parecer como estudada sem consulta externa"
  }
  if ($warnings.Count) { $result.warning = $warnings -join '. ' }
  $result | ConvertTo-Json -Depth 6 -Compress:($follow -or $guide)
  if ($guide) { ''; $guide }
  if ($follow) { ''; Write-CurrentPiece $nb $(if ($Kind -eq 'notes') { $change } else { $null }) }
}

try {
  if ($Command -ne 'Status' -or (Test-Path -LiteralPath $passesRoot)) {
    if (-not (Resolve-Commit 'HEAD')) { Deny "$RepoRoot não é um repositório Git com commits" }
  }
  switch ($Command) {
    'Status' { Invoke-StatusCommand }
    'Open' { Invoke-OpenCommand | ConvertTo-Json -Depth 6 }
    'Next' { Invoke-NextCommand }
    'Record' { Invoke-RecordCommand }
  }
} catch {
  $isRefusal = $_.Exception -is [ClosureRefusal]
  [ordered]@{ status = $(if ($isRefusal) { 'refused' } else { 'error' }); reason = $_.Exception.Message } | ConvertTo-Json
  exit 1
}
exit 0
