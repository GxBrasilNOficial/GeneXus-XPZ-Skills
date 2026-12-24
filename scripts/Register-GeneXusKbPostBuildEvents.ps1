#requires -Version 7.4

<#
.SYNOPSIS
    Registra os eventos pos-build conhecidos de um environment em kb-source-metadata.md
    (autoridade: xpz-kb-parallel-setup).

.DESCRIPTION
    Le os eventos pos-build observados no JSON de um build (stdoutSignals.postBuildEvents,
    gravado por Invoke-GeneXusKbBuildAll.ps1 / Invoke-GeneXusKbSpecifyGenerate.ps1), filtra
    inertes (linhas REM comentadas, duração TimeSpan válida ou data civil válida),
    omite as linhas por arquivo do contorno do compressor de estaticos (`<nome>.js -> <n> chave(s)`, que nao sao
    evento a registrar; contagem em omittedCompressorLines), normaliza e gera fingerprints SHA-256, e grava:
      - kb_environment_post_build_event_hashes: campo plano (env=h1,h2; ...) que o build le.
      - secao-espelho legivel "## Eventos pos-build registrados": auditoria de setup (forma e divergencia), com as
        linhas cruas; o build NÃO le o espelho, só os hashes.

    Recusa (BLOCK) build que nao sirva de base: exitCode e executionEvidence.msBuildExitCode diferentes
    de 0, msBuildFailed verdadeiro, status fora de "compilou limpo" (BuildAll) ou "specify e generate concluidos"
    (SpecifyGenerate), ou pendente por motivo alem de evento pos-build a registrar, lido em pendingCauses do
    diagnostico e nao no summary (mesmo veredito da dimensao pos-build/base da auditoria de setup).
    Recusa tambem o build em que nao sobra evento a registrar (so inertes ou linhas do contorno do compressor).

    Ação sensivel: registrar desarma o rebaixamento por evento pos-build daquele environment.
    Exige confirmacao. Modo interativo pede frase exata; modo agente usa -ConfirmRegistration
    (o agente deve obter a confirmacao explicita do humano antes de passar o switch).

.PARAMETER BuildResultJsonPath
    Caminho do JSON de resultado de um build (BuildAll ou SpecifyGenerate) com
    stdoutSignals.postBuildEvents.

.PARAMETER EnvironmentName
    Environment a registrar. Quando omitido, usa observedContext.ActiveEnvironment do JSON. Quando
    informado e o JSON trouxer ActiveEnvironment diferente (sem diferenciar caixa), o script recusa com
    BLOCK e nao grava nada; igual a menos da caixa, grava com a grafia do JSON.

.PARAMETER KbParallelRoot
    Raiz da pasta paralela da KB (para localizar kb-source-metadata.md).

.PARAMETER MetadataPath
    Caminho explicito para kb-source-metadata.md (prevalece sobre KbParallelRoot).

.PARAMETER ConfirmRegistration
    Confirma o registro em modo nao-interativo (agente). Sem este switch, o script pede
    frase exata via Read-Host.

.PARAMETER AsJson
    Emite JSON em vez de texto simples.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BuildResultJsonPath,

    [string]$EnvironmentName,

    [string]$KbParallelRoot,

    [string]$MetadataPath,

    [switch]$ConfirmRegistration,

    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'GeneXusMsBuildPostBuildEventsSupport.ps1')
. (Join-Path $PSScriptRoot 'GeneXusKbDeploymentEnvironmentSupport.ps1')
. (Join-Path $PSScriptRoot 'XpzTextFileEolSupport.ps1')

if ([string]::IsNullOrWhiteSpace($MetadataPath)) {
    if ([string]::IsNullOrWhiteSpace($KbParallelRoot)) {
        throw 'BLOCK: informe -KbParallelRoot ou -MetadataPath.'
    }
    $MetadataPath = Join-Path $KbParallelRoot 'kb-source-metadata.md'
}
$MetadataPath = [System.IO.Path]::GetFullPath($MetadataPath)
if (-not (Test-Path -LiteralPath $MetadataPath -PathType Leaf)) {
    throw "BLOCK: kb-source-metadata.md ausente: $MetadataPath"
}

if (-not (Test-Path -LiteralPath $BuildResultJsonPath -PathType Leaf)) {
    throw "BLOCK: JSON de build ausente: $BuildResultJsonPath"
}

$buildJson = (Get-Content -LiteralPath $BuildResultJsonPath -Raw) | ConvertFrom-Json

# Base do registro: so build apto (mesmo veredito da dimensao pos-build/base da auditoria de setup).
# Evita registrar eventos de um build com erro, ou pendente por motivo alem de evento pos-build a registrar.
$baseVerdict = Get-GeneXusPostBuildBaseVerdict -Facts (Get-GeneXusPostBuildBaseFacts -BuildJson $buildJson)
if (-not $baseVerdict.ok) {
    throw "BLOCK: build nao apto como base do registro ($($baseVerdict.reason)). Gere um build novo com o codigo atual e use o JSON dele. Nada gravado."
}

$observed = @()
if ($null -ne $buildJson.PSObject.Properties['stdoutSignals'] -and $null -ne $buildJson.stdoutSignals) {
    if ($null -ne $buildJson.stdoutSignals.PSObject.Properties['postBuildEvents']) {
        $observed = @($buildJson.stdoutSignals.postBuildEvents)
    }
}

$jsonEnvName = $null
if ($null -ne $buildJson.PSObject.Properties['observedContext'] -and $null -ne $buildJson.observedContext -and
    $null -ne $buildJson.observedContext.PSObject.Properties['ActiveEnvironment'] -and
    -not [string]::IsNullOrWhiteSpace([string]$buildJson.observedContext.ActiveEnvironment)) {
    $jsonEnvName = ([string]$buildJson.observedContext.ActiveEnvironment).Trim()
}
$envName = $EnvironmentName
if ([string]::IsNullOrWhiteSpace($envName)) {
    $envName = $jsonEnvName
} elseif ($null -ne $jsonEnvName -and -not [string]::Equals($envName.Trim(), $jsonEnvName, [System.StringComparison]::OrdinalIgnoreCase)) {
    # Os eventos sao do environment ativo no build: grava-los em outro environment desarmaria o rebaixamento errado.
    throw "BLOCK: -EnvironmentName '$($envName.Trim())' diverge do environment do build (observedContext.ActiveEnvironment='$jsonEnvName'). Use o JSON de um build desse environment. Nada gravado."
} elseif ($null -ne $jsonEnvName) {
    # Igual a menos da caixa: grava com a grafia do build, que e a que o build usa para consultar o registro.
    $envName = $jsonEnvName
}
if ([string]::IsNullOrWhiteSpace($envName)) {
    throw 'BLOCK: environment nao informado e ActiveEnvironment ausente no JSON do build. Use -EnvironmentName.'
}
$envName = $envName.Trim()

# Um evento por hash (forma de familia quando houver): a primeira linha crua de cada hash fica no espelho.
$rawEvents = New-Object System.Collections.Generic.List[string]
$hashes = New-Object System.Collections.Generic.List[string]
# Linhas por arquivo do contorno do compressor: nao sao evento a registrar (o conjunto varia entre builds).
$omittedCompressorLines = New-Object System.Collections.Generic.List[string]
$seenHash = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($line in $observed) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    if (Test-GeneXusPostBuildEventInert -Line $line) { continue }
    $trimmed = $line.Trim()
    if (Test-GeneXusPostBuildCompressorFixLine -Line $trimmed) {
        $omittedCompressorLines.Add($trimmed) | Out-Null
        continue
    }
    $eventHash = Get-GeneXusPostBuildEventFamilyHash -Line $trimmed
    if ($seenHash.Add($eventHash)) {
        $rawEvents.Add($trimmed) | Out-Null
        $hashes.Add($eventHash) | Out-Null
    }
}

if ($rawEvents.Count -eq 0) {
    throw "BLOCK: nenhum evento pos-build executavel observado no JSON para o environment '$envName' (so inertes/REM, linhas do contorno do compressor ou lista vazia; linhas do contorno omitidas: $($omittedCompressorLines.Count)). Nada a registrar."
}

# Hashes que estavam registrados para este environment e deixam de existir com o novo conjunto.
$previousHashes = Get-GeneXusRegisteredPostBuildEventHashesForEnvironment -MetadataPath $MetadataPath -EnvironmentName $envName
$previousSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($h in @($previousHashes)) {
    if (-not [string]::IsNullOrWhiteSpace($h)) { [void]$previousSet.Add($h.Trim()) }
}
$newSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($h in $hashes) { [void]$newSet.Add($h) }
$removedHashCount = 0
foreach ($h in $previousSet) {
    if (-not $newSet.Contains($h)) { $removedHashCount++ }
}

$presentation = "Eventos pos-build a registrar para o environment '$envName':`n"
for ($i = 0; $i -lt $rawEvents.Count; $i++) {
    $presentation += ("  [{0}] {1}`n" -f ($i + 1), $rawEvents[$i])
}
$presentation += ("`nFingerprints distintos: {0}. Fingerprints anteriores removidos: {1}.`n" -f $hashes.Count, $removedHashCount)
if ($omittedCompressorLines.Count -gt 0) {
    $presentation += ("Linhas do contorno do compressor omitidas (nao sao evento a registrar): {0}.`n" -f $omittedCompressorLines.Count)
}
$presentation += "`nApos registrar, estes eventos deixam de rebaixar o status do build neste environment."

$confirmed = $false
if ($ConfirmRegistration.IsPresent) {
    $confirmed = $true
} else {
    Write-Output $presentation
    $phrase = "registrar eventos pos-build de $envName"
    Write-Output "Para confirmar, digite exatamente: $phrase"
    $answer = Read-Host 'Confirmacao'
    if ($answer -eq $phrase) {
        $confirmed = $true
    }
}

if (-not $confirmed) {
    throw 'BLOCK: registro nao confirmado. Nenhuma alteracao gravada.'
}

# Merge dos hashes deste environment ao mapa existente.
$fields = Read-GeneXusKbDeploymentMetadataFields -MetadataPath $MetadataPath
$hashMap = [ordered]@{}
foreach ($k in $fields.kb_environment_post_build_event_hashes.Keys) {
    $hashMap[$k] = @($fields.kb_environment_post_build_event_hashes[$k])
}
$hashMap[$envName] = @($hashes)

$entries = New-Object System.Collections.Generic.List[string]
foreach ($k in @($hashMap.Keys | Sort-Object)) {
    $entries.Add(('{0}={1}' -f $k, (@($hashMap[$k]) -join ','))) | Out-Null
}
$fieldValue = ($entries -join '; ')

$fileContext = Get-TextFileLineContext -Path $MetadataPath
$fileLines = $fileContext.Lines

# --- Campo plano no frontmatter (update ou insert) ---
$fieldName = 'kb_environment_post_build_event_hashes'
$newLine = '{0}: {1}' -f $fieldName, $fieldValue
$fieldPattern = '^\s*{0}\s*[:=]\s*.+$' -f [regex]::Escape($fieldName)
$updated = $false
for ($i = 0; $i -lt $fileLines.Count; $i++) {
    if ($fileLines[$i] -match $fieldPattern) {
        $fileLines[$i] = $newLine
        $updated = $true
        break
    }
}
if (-not $updated) {
    $insertAt = -1
    $hasFrontmatter = ($fileLines.Count -gt 0 -and $fileLines[0].Trim() -eq '---')
    if ($hasFrontmatter) {
        for ($i = 1; $i -lt $fileLines.Count; $i++) {
            if ($fileLines[$i].Trim() -eq '---') { $insertAt = $i; break }
        }
    }
    if ($insertAt -lt 0) {
        for ($i = 0; $i -lt $fileLines.Count; $i++) {
            if ($fileLines[$i] -match '^\s*##\s+') { $insertAt = $i; break }
        }
    }
    if ($insertAt -lt 0) { $insertAt = $fileLines.Count }
    $fileLines.Insert($insertAt, $newLine)
}

# --- Espelho legivel (atualizacao cirurgica da subsecao do environment) ---
$mirrorHeader = '## Eventos pos-build registrados'
$mirrorIntro  = '> Espelho legivel de `kb_environment_post_build_event_hashes` (autoria: xpz-kb-parallel-setup). O build le so o campo e compara por fingerprint da forma normalizada. A auditoria de setup confere o espelho contra o campo: as linhas cruas abaixo sao a evidencia de forma (familia ou legada) e nao devem ser editadas a mao.'
$subHeader = '### env: ' + $envName

$subsectionLines = New-Object System.Collections.Generic.List[string]
$subsectionLines.Add($subHeader)
$subsectionLines.Add('')
foreach ($evt in $rawEvents) {
    $subsectionLines.Add(('- `{0}`' -f $evt))
}
$subsectionLines.Add('')

$headerIdx = -1
for ($i = 0; $i -lt $fileLines.Count; $i++) {
    if ($fileLines[$i].Trim() -eq $mirrorHeader) { $headerIdx = $i; break }
}

if ($headerIdx -lt 0) {
    $createBlock = New-Object System.Collections.Generic.List[string]
    $createBlock.Add('')
    $createBlock.Add($mirrorHeader)
    $createBlock.Add('')
    $createBlock.Add($mirrorIntro)
    $createBlock.Add('')
    foreach ($l in $subsectionLines) { $createBlock.Add($l) }

    $insertAt = $fileLines.Count
    if ($fileLines.Count -gt 0 -and $fileLines[$fileLines.Count - 1] -eq '') {
        $insertAt = $fileLines.Count - 1
    }
    $fileLines.InsertRange($insertAt, $createBlock)
} else {
    # Atualiza a frase-guia da secao existente (troca de formato). Substituicao de linha: indices nao mudam.
    for ($i = $headerIdx + 1; $i -lt $fileLines.Count; $i++) {
        if ($fileLines[$i] -match '^##\s') { break }
        if ($fileLines[$i].StartsWith('> Espelho legivel de')) { $fileLines[$i] = $mirrorIntro; break }
    }

    $sectionEnd = $fileLines.Count
    for ($i = $headerIdx + 1; $i -lt $fileLines.Count; $i++) {
        if ($fileLines[$i] -match '^##\s') { $sectionEnd = $i; break }
    }

    $subIdx = -1
    for ($i = $headerIdx + 1; $i -lt $sectionEnd; $i++) {
        if ($fileLines[$i].Trim() -eq $subHeader) { $subIdx = $i; break }
    }

    if ($subIdx -ge 0) {
        $subEnd = $sectionEnd
        for ($i = $subIdx + 1; $i -lt $sectionEnd; $i++) {
            if (($fileLines[$i] -match '^###\s') -or ($fileLines[$i] -match '^##\s')) { $subEnd = $i; break }
        }
        $fileLines.RemoveRange($subIdx, $subEnd - $subIdx)
        $fileLines.InsertRange($subIdx, $subsectionLines)
    } else {
        $fileLines.InsertRange($sectionEnd, $subsectionLines)
    }
}

# Higiene: sem linha em branco no fim do arquivo (git diff --check acusa "new blank line at EOF").
# O ultimo elemento da lista e a quebra final; mantem uma so, entao reduz a sequencia de vazios do fim a um.
while ($fileLines.Count -gt 1 -and
       [string]::IsNullOrWhiteSpace($fileLines[$fileLines.Count - 1]) -and
       [string]::IsNullOrWhiteSpace($fileLines[$fileLines.Count - 2])) {
    $fileLines.RemoveAt($fileLines.Count - 1)
}

Write-TextFilePreservingEol -Path $MetadataPath -FileContext $fileContext

$result = [ordered]@{
    status                = 'KB_POST_BUILD_EVENTS_REGISTERED_OK'
    metadataPath          = $MetadataPath
    environmentName       = $envName
    registeredEventCount  = $rawEvents.Count
    registeredEvents      = @($rawEvents)
    registeredHashes      = @($hashes)
    removedHashCount      = $removedHashCount
    omittedCompressorLines = @($omittedCompressorLines)
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 6
} else {
    Write-Output ("KB_POST_BUILD_EVENTS_REGISTERED_OK: env=$envName events=$($rawEvents.Count) removed=$removedHashCount omittedCompressorLines=$($omittedCompressorLines.Count) metadata=$MetadataPath")
}
