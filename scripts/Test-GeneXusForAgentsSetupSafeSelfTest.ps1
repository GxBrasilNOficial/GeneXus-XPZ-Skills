#requires -Version 7.4

<#
.SYNOPSIS
    Self-test de Invoke-GeneXusForAgentsSetupSafe.ps1 em modo -RepairOnly (sem setup real).

.DESCRIPTION
    Cobre replace de copia opaca, retarget de junction, matriz unica (.claude,
    .agents, .codex, .config/opencode, .gemini, .cursor, .grok, .copilot) para
    todas as skills do payload, expansiva (mesmo conjunto) e BLOCK quando o payload
    esta ausente (mensagem orienta instalar SEM marcar harnesses); recusa da
    confirmacao unica nao remove a copia; payload sem SKILL.md bloqueia antes da remocao.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptUnderTest = Join-Path $PSScriptRoot 'Invoke-GeneXusForAgentsSetupSafe.ps1'
if (-not (Test-Path -LiteralPath $scriptUnderTest -PathType Leaf)) {
    throw "BLOCK: script alvo nao encontrado: $scriptUnderTest"
}

$failures = 0
$cases = 0

function New-TempDir {
    $path = Join-Path $env:TEMP ('xpz-gx4a-safe-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    return $path
}

function Remove-TempDir {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) {
        Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue |
            ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
        Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Assert-Equal {
    param([string]$CaseName, [string]$Expected, [string]$Actual)
    $script:cases++
    if ($Actual -eq $Expected) {
        Write-Output ("PASS: {0} -> {1}" -f $CaseName, $Expected)
    }
    else {
        $script:failures++
        Write-Output ("FAIL: {0} -> esperado '{1}', obtido '{2}'" -f $CaseName, $Expected, $Actual)
    }
}

function Assert-True {
    param([string]$CaseName, [bool]$Actual)
    $script:cases++
    if ($Actual) {
        Write-Output ("PASS: {0}" -f $CaseName)
    }
    else {
        $script:failures++
        Write-Output ("FAIL: {0}" -f $CaseName)
    }
}

$fakeProfile = New-TempDir
$fakeLocal = New-TempDir
$originalProfile = $env:USERPROFILE
$originalLocal = $env:LOCALAPPDATA
$originalPath = $env:PATH

try {
    $env:USERPROFILE = $fakeProfile
    $env:LOCALAPPDATA = $fakeLocal
    # Sem CLIs de agente no PATH
    $env:PATH = ($env:SystemRoot + '\System32')

    $payloadNexa = Join-Path $fakeLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    $payloadGam = Join-Path $fakeLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills\gam'
    New-Item -ItemType Directory -Path $payloadNexa, $payloadGam -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa 'SKILL.md') -Value @"
---
name: nexa
metadata:
  version: "1.0.3"
---
"@ -Encoding utf8
    Set-Content -LiteralPath (Join-Path $payloadGam 'SKILL.md') -Value @"
---
name: gam
metadata:
  version: "1.0.4"
---
"@ -Encoding utf8
    # As demais skills oficiais do payload (matriz das seis skills)
    $payloadOthers = @{}
    foreach ($name in @('gx-app-kit', 'gxserver', 'kb-github-flow', 'ww-builder')) {
        $dirOther = Join-Path $fakeLocal "Programs\GeneXus\GeneXus4Agents\payload\skills\$name"
        New-Item -ItemType Directory -Path $dirOther -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $dirOther 'SKILL.md') -Value @("---", "name: $name", "metadata:", '  version: "1.0.0"', "---") -Encoding utf8
        $payloadOthers[$name] = $dirOther
    }

    # Copias opacas + junction desatualizado (Codex nexa)
    $opaqueClaudeNexa = Join-Path $fakeProfile '.claude\skills\nexa'
    New-Item -ItemType Directory -Path $opaqueClaudeNexa -Force | Out-Null
    Copy-Item (Join-Path $payloadNexa 'SKILL.md') (Join-Path $opaqueClaudeNexa 'SKILL.md')
    Set-Content -LiteralPath (Join-Path $fakeProfile '.claude\settings.json') -Value '{}' -Encoding utf8

    $opaqueClaudeGam = Join-Path $fakeProfile '.claude\skills\gam'
    New-Item -ItemType Directory -Path $opaqueClaudeGam -Force | Out-Null
    Copy-Item (Join-Path $payloadGam 'SKILL.md') (Join-Path $opaqueClaudeGam 'SKILL.md')

    $wrongTarget = Join-Path $fakeProfile '_old-from-zip\nexa'
    New-Item -ItemType Directory -Path $wrongTarget -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $wrongTarget 'SKILL.md') -Value '# old' -Encoding utf8
    $codexSkills = Join-Path $fakeProfile '.codex\skills'
    New-Item -ItemType Directory -Path $codexSkills -Force | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $codexSkills 'nexa') -Target $wrongTarget | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile '.codex') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile '.codex\config.toml') -Value '' -Encoding utf8
    # Ferramentas instaladas nesta casa de teste: cada uma com seu marcador (ver XpzToolDetectionSupport.ps1)
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile '.config\opencode'), (Join-Path $fakeProfile '.gemini\config'), (Join-Path $fakeProfile '.cursor'), (Join-Path $fakeProfile '.grok'), (Join-Path $fakeProfile '.copilot') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile '.config\opencode\opencode.json') -Value '{}' -Encoding utf8
    Set-Content -LiteralPath (Join-Path $fakeProfile '.gemini\config\config.json') -Value '{}' -Encoding utf8
    Set-Content -LiteralPath (Join-Path $fakeProfile '.cursor\mcp.json') -Value '{}' -Encoding utf8
    foreach ($root in @('.agents', '.config\opencode', '.gemini\config', '.cursor', '.grok', '.copilot')) {
        New-Item -ItemType Directory -Path (Join-Path $fakeProfile $root) -Force | Out-Null
    }

    $json = & $scriptUnderTest -RepairOnly -SkipAudit -AsJson -Confirm:$false | Out-String
    $report = $json | ConvertFrom-Json

    Assert-Equal 'label OK' 'GX4A_SETUP_SAFE_OK' ([string]$report.label)
    Assert-Equal 'repairOnly true' 'True' ([string]$report.repairOnly)

    $claudeNexa = Get-Item -LiteralPath (Join-Path $fakeProfile '.claude\skills\nexa') -Force
    Assert-True 'claude nexa e link' (-not [string]::IsNullOrWhiteSpace([string]$claudeNexa.LinkType))
    Assert-True 'claude nexa -> payload' (
        [string]::Equals([string]@($claudeNexa.Target)[0], (Get-Item $payloadNexa).FullName, [StringComparison]::OrdinalIgnoreCase)
    )

    $claudeGam = Get-Item -LiteralPath (Join-Path $fakeProfile '.claude\skills\gam') -Force
    Assert-True 'claude gam e link' (-not [string]::IsNullOrWhiteSpace([string]$claudeGam.LinkType))
    Assert-True 'claude gam -> payload' (
        [string]::Equals([string]@($claudeGam.Target)[0], (Get-Item $payloadGam).FullName, [StringComparison]::OrdinalIgnoreCase)
    )

    $codexNexa = Get-Item -LiteralPath (Join-Path $fakeProfile '.codex\skills\nexa') -Force
    Assert-True 'codex nexa retarget payload' (
        [string]::Equals([string]@($codexNexa.Target)[0], (Get-Item $payloadNexa).FullName, [StringComparison]::OrdinalIgnoreCase)
    )

    # Alvo errado antigo permanece (so o link foi trocado)
    Assert-True 'from-zip falso intacto' (Test-Path -LiteralPath (Join-Path $wrongTarget 'SKILL.md'))

    $actions = @($report.links | ForEach-Object { [string]$_.action })
    Assert-True 'houve replace-copy' ($actions -contains 'replace-copy')
    Assert-True 'houve retarget' ($actions -contains 'retarget')

    function Assert-LinkToPayload {
        param([string]$CaseName, [string]$LinkPath, [string]$PayloadPath)
        $item = Get-Item -LiteralPath $LinkPath -Force
        Assert-True ("$CaseName e link") (-not [string]::IsNullOrWhiteSpace([string]$item.LinkType))
        Assert-True ("$CaseName -> payload") (
            [string]::Equals([string]@($item.Target)[0], (Get-Item $PayloadPath).FullName, [StringComparison]::OrdinalIgnoreCase)
        )
    }

    # Matriz compacta: todos os destinos de Get-SkillLinkDestinationRels
    $payloadBySkill = @{ nexa = $payloadNexa; gam = $payloadGam }
    foreach ($otherName in $payloadOthers.Keys) { $payloadBySkill[$otherName] = $payloadOthers[$otherName] }
    foreach ($skill in @('gam', 'gx-app-kit', 'gxserver', 'kb-github-flow', 'nexa', 'ww-builder')) {
        $payload = $payloadBySkill[$skill]
        foreach ($rel in @(
                '.claude\skills',
                '.agents\skills',
                '.codex\skills',
                '.config\opencode\skills',
                '.cursor\skills',
                '.grok\skills',
                '.copilot\skills'
            )) {
            Assert-LinkToPayload -CaseName ("compacta $rel/$skill") -LinkPath (Join-Path $fakeProfile (Join-Path $rel $skill)) -PayloadPath $payload
        }
    }
    Assert-Equal 'compacta antigravity manifesto atualizado' 'updated' ([string]$report.antigravityManifest.action)
    Assert-True 'compacta .codex/gam agora e link' (-not [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath (Join-Path $fakeProfile '.codex\skills\gam') -Force).LinkType))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile, $fakeLocal)) { Remove-TempDir -Path $p }
}

# Caso: copia que difere do payload e substituida por vinculo ao payload (diferencas listadas)
$fakeProfile4 = New-TempDir
$fakeLocal4 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile4
    $env:LOCALAPPDATA = $fakeLocal4
    $env:PATH = ($env:SystemRoot + '\System32')
    $payloadNexa4 = Join-Path $fakeLocal4 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $payloadNexa4 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa4 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    $copy4 = Join-Path $fakeProfile4 '.claude\skills\nexa'
    New-Item -ItemType Directory -Path $copy4 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $copy4 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    Set-Content -LiteralPath (Join-Path $copy4 'alteracao-local.md') -Value '# alteracao local' -Encoding utf8
    Set-Content -LiteralPath (Join-Path $fakeProfile4 '.claude\settings.json') -Value '{}' -Encoding utf8
    $json4 = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -AsJson -Confirm:$false 2>$null | Out-String
    $report4 = $json4 | ConvertFrom-Json
    $link4 = @($report4.links | Where-Object { [string]$_.path -eq $copy4 })
    Assert-Equal 'copia divergente: acao replace-copy' 'replace-copy' ([string]$link4[0].action)
    Assert-True 'copia divergente: arquivo diferente listado no recibo' (@($link4[0].differences) -contains '\alteracao-local.md')
    Assert-True 'copia divergente: virou link para o payload' (
        -not [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath $copy4 -Force).LinkType) -and
        [string]::Equals([string]@((Get-Item -LiteralPath $copy4 -Force).Target)[0], (Get-Item -LiteralPath $payloadNexa4).FullName, [StringComparison]::OrdinalIgnoreCase)
    )
    Assert-True 'copia divergente: arquivo local nao aparece no vinculo' (-not (Test-Path -LiteralPath (Join-Path $copy4 'alteracao-local.md')))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile4, $fakeLocal4)) { Remove-TempDir -Path $p }
}

# Caso: payload ausente → BLOCK
$fakeProfile2 = New-TempDir
$fakeLocal2 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile2
    $env:LOCALAPPDATA = $fakeLocal2
    $env:PATH = ($env:SystemRoot + '\System32')
    $failed = $false
    try {
        & $scriptUnderTest -RepairOnly -SkipAudit -AsJson -Confirm:$false | Out-Null
    }
    catch {
        $failed = $true
        Assert-True 'payload ausente lanca BLOCK' ([string]$_.Exception.Message -match 'BLOCK:')
        Assert-True 'payload ausente orienta instalar SEM marcar harnesses' ([string]$_.Exception.Message -match 'SEM marcar harnesses')
    }
    if (-not $failed) {
        $script:cases++
        $script:failures++
        Write-Output 'FAIL: payload ausente deveria falhar'
    }
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile2, $fakeLocal2)) { Remove-TempDir -Path $p }
}

# Caso: -Strategy expansiva cria .codex/skills/gam
$fakeProfile3 = New-TempDir
$fakeLocal3 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile3
    $env:LOCALAPPDATA = $fakeLocal3
    $env:PATH = ($env:SystemRoot + '\System32')

    $payloadNexa3 = Join-Path $fakeLocal3 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    $payloadGam3 = Join-Path $fakeLocal3 'Programs\GeneXus\GeneXus4Agents\payload\skills\gam'
    New-Item -ItemType Directory -Path $payloadNexa3, $payloadGam3 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa3 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    Set-Content -LiteralPath (Join-Path $payloadGam3 'SKILL.md') -Value "# gam`n" -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile3 '.codex'), (Join-Path $fakeProfile3 '.cursor') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile3 '.codex\config.toml') -Value '' -Encoding utf8
    Set-Content -LiteralPath (Join-Path $fakeProfile3 '.cursor\mcp.json') -Value '{}' -Encoding utf8

    $json3 = & $scriptUnderTest -RepairOnly -SkipAudit -Strategy expansiva -AsJson -Confirm:$false | Out-String
    $report3 = $json3 | ConvertFrom-Json
    Assert-Equal 'expansiva label OK' 'GX4A_SETUP_SAFE_OK' ([string]$report3.label)
    Assert-Equal 'expansiva strategy' 'expansiva' ([string]$report3.strategy)

    $codexGam = Get-Item -LiteralPath (Join-Path $fakeProfile3 '.codex\skills\gam') -Force
    Assert-True 'expansiva .codex/gam e link' (-not [string]::IsNullOrWhiteSpace([string]$codexGam.LinkType))
    Assert-True 'expansiva .codex/gam -> payload' (
        [string]::Equals([string]@($codexGam.Target)[0], (Get-Item $payloadGam3).FullName, [StringComparison]::OrdinalIgnoreCase)
    )
    $cursorGam = Get-Item -LiteralPath (Join-Path $fakeProfile3 '.cursor\skills\gam') -Force
    Assert-True 'expansiva .cursor/gam e link' (-not [string]::IsNullOrWhiteSpace([string]$cursorGam.LinkType))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile3, $fakeLocal3)) { Remove-TempDir -Path $p }
}

# Caso: recusa da confirmacao unica (-WhatIf) nao remove a copia nem cria vinculo
$fakeProfile5 = New-TempDir
$fakeLocal5 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile5
    $env:LOCALAPPDATA = $fakeLocal5
    $env:PATH = ($env:SystemRoot + '\System32')
    $payloadNexa5 = Join-Path $fakeLocal5 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $payloadNexa5 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa5 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    $copy5 = Join-Path $fakeProfile5 '.claude\skills\nexa'
    New-Item -ItemType Directory -Path $copy5 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $copy5 'SKILL.md') -Value "# copia`n" -Encoding utf8
    Set-Content -LiteralPath (Join-Path $fakeProfile5 '.claude\settings.json') -Value '{}' -Encoding utf8
    $json5 = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -AsJson -WhatIf 2>$null | Out-String
    $report5 = $json5 | ConvertFrom-Json
    $link5 = @($report5.links | Where-Object { [string]$_.path -eq $copy5 })
    Assert-Equal 'recusa: acao skipped' 'skipped' ([string]$link5[0].action)
    Assert-True 'recusa: copia opaca preservada (sem link)' (
        (Test-Path -LiteralPath (Join-Path $copy5 'SKILL.md')) -and
        [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath $copy5 -Force).LinkType)
    )
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile5, $fakeLocal5)) { Remove-TempDir -Path $p }
}

# Caso: payload sem SKILL.md -> BLOCK antes de qualquer remocao (copia preservada)
$fakeProfile6 = New-TempDir
$fakeLocal6 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile6
    $env:LOCALAPPDATA = $fakeLocal6
    $env:PATH = ($env:SystemRoot + '\System32')
    $payloadNexa6 = Join-Path $fakeLocal6 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $payloadNexa6 -Force | Out-Null
    $copy6 = Join-Path $fakeProfile6 '.claude\skills\nexa'
    New-Item -ItemType Directory -Path $copy6 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $copy6 'SKILL.md') -Value "# copia`n" -Encoding utf8
    $failed6 = $false
    try {
        & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -AsJson -Confirm:$false | Out-Null
    }
    catch {
        $failed6 = $true
        Assert-True 'payload sem SKILL.md: lanca BLOCK' ([string]$_.Exception.Message -match 'SKILL\.md ausente')
    }
    if (-not $failed6) {
        $script:cases++
        $script:failures++
        Write-Output 'FAIL: payload sem SKILL.md deveria falhar'
    }
    Assert-True 'payload sem SKILL.md: copia intacta (sem link)' (
        (Test-Path -LiteralPath (Join-Path $copy6 'SKILL.md')) -and
        [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath $copy6 -Force).LinkType)
    )
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile6, $fakeLocal6)) { Remove-TempDir -Path $p }
}

# Caso: -Skills com uma skill valida antes de uma sem SKILL.md -> BLOCK antes de remover a copia da valida
$fakeProfile7 = New-TempDir
$fakeLocal7 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile7
    $env:LOCALAPPDATA = $fakeLocal7
    $env:PATH = ($env:SystemRoot + '\System32')
    $payloadNexa7 = Join-Path $fakeLocal7 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    $payloadSemSkill7 = Join-Path $fakeLocal7 'Programs\GeneXus\GeneXus4Agents\payload\skills\semskill'
    New-Item -ItemType Directory -Path $payloadNexa7, $payloadSemSkill7 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa7 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    $copy7 = Join-Path $fakeProfile7 '.claude\skills\nexa'
    New-Item -ItemType Directory -Path $copy7 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $copy7 'SKILL.md') -Value "# copia`n" -Encoding utf8
    # Claude Code instalado (marcador settings.json): sem isso o destino e pulado e a asserção de copia intacta nao discrimina nada.
    Set-Content -LiteralPath (Join-Path $fakeProfile7 '.claude\settings.json') -Value '{}' -Encoding utf8
    $failed7 = $false
    try {
        & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa, semskill -AsJson -Confirm:$false | Out-Null
    }
    catch {
        $failed7 = $true
        Assert-True 'skill sem SKILL.md em -Skills: lanca BLOCK' ([string]$_.Exception.Message -match 'SKILL\.md ausente')
        Assert-True 'skill sem SKILL.md em -Skills: orienta instalar SEM marcar harnesses' ([string]$_.Exception.Message -match 'SEM marcar harnesses')
    }
    if (-not $failed7) {
        $script:cases++
        $script:failures++
        Write-Output 'FAIL: skill sem SKILL.md em -Skills deveria falhar'
    }
    Assert-True 'skill valida antes da invalida: copia intacta (sem link)' (
        (Test-Path -LiteralPath (Join-Path $copy7 'SKILL.md')) -and
        [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath $copy7 -Force).LinkType)
    )
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile7, $fakeLocal7)) { Remove-TempDir -Path $p }
}

# Caso: ferramenta ausente (sem pasta raiz) nao ganha pastas de destino; a instalada recebe o vinculo
$fakeProfile8 = New-TempDir
$fakeLocal8 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile8
    $env:LOCALAPPDATA = $fakeLocal8
    $env:PATH = ($env:SystemRoot + '\System32')
    $payloadNexa8 = Join-Path $fakeLocal8 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $payloadNexa8 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa8 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile8 '.claude') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile8 '.claude\settings.json') -Value '{}' -Encoding utf8
    $json8 = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -AsJson -Confirm:$false | Out-String
    $report8 = $json8 | ConvertFrom-Json
    Assert-True 'ferramenta instalada (.claude) recebe o vinculo' (-not [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath (Join-Path $fakeProfile8 '.claude\skills\nexa') -Force).LinkType))
    foreach ($absent in @('.grok', '.copilot', '.codex', '.agents', '.cursor')) {
        Assert-True ("ferramenta ausente ($absent) nao ganha pasta") (-not (Test-Path -LiteralPath (Join-Path $fakeProfile8 $absent)))
    }
    $skipped8 = @($report8.links | Where-Object { [string]$_.action -eq 'skipped-tool-absent' })
    Assert-True 'destinos ausentes aparecem no recibo como skipped-tool-absent' ($skipped8.Count -ge 5)
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile8, $fakeLocal8)) { Remove-TempDir -Path $p }
}

# Caso: CLI da ferramenta no PATH sem pasta raiz -> ferramenta instalada: recebe o vinculo
$fakeProfile9 = New-TempDir
$fakeLocal9 = New-TempDir
$fakeBin9 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile9
    $env:LOCALAPPDATA = $fakeLocal9
    Set-Content -LiteralPath (Join-Path $fakeBin9 'claude.cmd') -Value "@echo off`r`n" -Encoding ascii
    $env:PATH = $fakeBin9 + ';' + ($env:SystemRoot + '\System32')
    $payloadNexa9 = Join-Path $fakeLocal9 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $payloadNexa9 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa9 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    $json9 = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -AsJson -Confirm:$false | Out-String
    Assert-True 'CLI no PATH sem pasta raiz: .claude recebe o vinculo' (-not [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath (Join-Path $fakeProfile9 '.claude\skills\nexa') -Force).LinkType))
    Assert-True 'CLI no PATH: ferramenta sem CLI nem pasta (.codex) continua sem pasta' (-not (Test-Path -LiteralPath (Join-Path $fakeProfile9 '.codex')))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile9, $fakeLocal9, $fakeBin9)) { Remove-TempDir -Path $p }
}

# Caso: .agents (compartilhado) e instalado por OpenCode, mesmo sem Codex
$fakeProfile10 = New-TempDir
$fakeLocal10 = New-TempDir
try {
    $env:USERPROFILE = $fakeProfile10
    $env:LOCALAPPDATA = $fakeLocal10
    $env:PATH = ($env:SystemRoot + '\System32')
    $payloadNexa10 = Join-Path $fakeLocal10 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $payloadNexa10 -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $payloadNexa10 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile10 '.config\opencode') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile10 '.config\opencode\opencode.json') -Value '{}' -Encoding utf8
    $null = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -AsJson -Confirm:$false | Out-String
    Assert-True '.agents recebe vinculo quando so OpenCode esta instalado' (-not [string]::IsNullOrWhiteSpace([string](Get-Item -LiteralPath (Join-Path $fakeProfile10 '.agents\skills\nexa') -Force).LinkType))
    Assert-True 'Codex ausente (sem .codex) continua sem pasta' (-not (Test-Path -LiteralPath (Join-Path $fakeProfile10 '.codex')))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($p in @($fakeProfile10, $fakeLocal10)) { Remove-TempDir -Path $p }
}

# Caso: modo texto (sem -AsJson) nao quebra no .Count das diferencas, com link sem diferencas (regressao do gap 2)
$txtProfile = New-TempDir
$txtLocal = New-TempDir
$txtOriginalPath = $env:PATH
try {
    $env:PATH = ($env:SystemRoot + '\System32')
    $env:USERPROFILE = $txtProfile
    $env:LOCALAPPDATA = $txtLocal
    $txtPayload = Join-Path $txtLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $txtPayload -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $txtPayload 'SKILL.md') -Value "---`nname: nexa`nmetadata:`n  version: `"1.0.3`"`n---`n" -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $txtProfile '.claude') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $txtProfile '.claude\settings.json') -Value '{}' -Encoding utf8
    $txtOut = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -WhatIf 2>&1 | Out-String
    $env:USERPROFILE = $originalProfile
    Assert-Equal 'texto: sem erro de .Count nas diferencas' 'False' ([string]($txtOut -match "property 'Count'"))
    Assert-Equal 'texto: linha de link impressa' 'True' ([string]($txtOut -match 'Links:'))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $txtOriginalPath
    foreach ($p in @($txtProfile, $txtLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: previa -WhatIf -AsJson de copia divergente traz a lista completa em differences e nao altera a copia (gap 7)
$prevProfile = New-TempDir
$prevLocal = New-TempDir
$prevOriginalPath = $env:PATH
try {
    $env:PATH = ($env:SystemRoot + '\System32')
    $env:USERPROFILE = $prevProfile
    $env:LOCALAPPDATA = $prevLocal
    $prevPayload = Join-Path $prevLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $prevPayload -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $prevPayload 'SKILL.md') -Value "# nexa`n" -Encoding utf8
    Set-Content -LiteralPath (Join-Path $prevPayload 'extra.txt') -Value "x`n" -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $prevProfile '.claude') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $prevProfile '.claude\settings.json') -Value '{}' -Encoding utf8
    $prevCopy = Join-Path $prevProfile '.claude\skills\nexa'
    New-Item -ItemType Directory -Path $prevCopy -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $prevCopy 'SKILL.md') -Value "# copia divergente`n" -Encoding utf8
    $prevJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -WhatIf -AsJson | Out-String
    $prevReport = $prevJson | ConvertFrom-Json
    $prevLink = @($prevReport.links | Where-Object { $_.skill -eq 'nexa' -and $_.path -like '*\.claude\skills\nexa' })
    Assert-Equal 'previa: acao skipped na copia' 'skipped' ([string]@($prevLink)[0].action)
    Assert-Equal 'previa: differences traz o arquivo que difere' 'True' ([string](@($prevLink)[0].differences -join ',') -match 'extra\.txt')
    Assert-Equal 'previa: copia intacta (nao removida pelo -WhatIf)' 'True' ([string](Test-Path -LiteralPath (Join-Path $prevCopy 'SKILL.md')))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $prevOriginalPath
    $env:LOCALAPPDATA = $originalLocal
    foreach ($p in @($prevProfile, $prevLocal)) { Remove-TempDir -Path $p }
}

# Caso: so Antigravity instalado (nao cria junction em .agents, atualiza skills.json, remove copia opaca em .gemini)
# e falha fechado em JSONC com comentarios sem apagar copia opaca existente.
$agOnlyProfile = New-TempDir
$agOnlyLocal = New-TempDir
try {
    $env:USERPROFILE = $agOnlyProfile
    $env:LOCALAPPDATA = $agOnlyLocal
    $env:PATH = ($env:SystemRoot + '\System32')

    $agPayload = Join-Path $agOnlyLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
    New-Item -ItemType Directory -Path $agPayload -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agPayload 'SKILL.md') -Value "# nexa`n" -Encoding utf8

    New-Item -ItemType Directory -Path (Join-Path $agOnlyProfile '.gemini\config') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agOnlyProfile '.gemini\config\config.json') -Value '{}' -Encoding utf8

    $agOpaque = Join-Path $agOnlyProfile '.gemini\config\skills\nexa'
    New-Item -ItemType Directory -Path $agOpaque -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agOpaque 'SKILL.md') -Value "# copia antiga`n" -Encoding utf8

    # Primeiro: JSONC com comentarios deve falhar fechado (exit 2) sem remover a copia opaca
    Set-Content -LiteralPath (Join-Path $agOnlyProfile '.gemini\config\skills.json') -Value "// comentario`n{}" -Encoding utf8
    $failJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -Confirm:$false -AsJson | Out-String
    $failExit = $LASTEXITCODE
    $failRep = $failJson | ConvertFrom-Json
    Assert-Equal 'JSONC bloqueia com exit 2' '2' ([string]$failExit)
    Assert-Equal 'JSONC manifest-write-failed' 'manifest-write-failed' ([string]$failRep.antigravityManifest.action)
    Assert-Equal 'JSONC nao apagou copia opaca' 'True' ([string](Test-Path -LiteralPath (Join-Path $agOpaque 'SKILL.md')))

    # Segundo: manifesto valido com inherits -> atualiza skills.json, remove copia opaca e nao cria .agents
    Set-Content -LiteralPath (Join-Path $agOnlyProfile '.gemini\config\skills.json') -Value '{"inherits":[{"path":"C:/shared/skills.json"}],"entries":[]}' -Encoding utf8
    $okJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -Confirm:$false -AsJson | Out-String
    $okExit = $LASTEXITCODE
    $okRep = $okJson | ConvertFrom-Json
    Assert-Equal 'so Antigravity: exit 0' '0' ([string]$okExit)
    Assert-Equal 'so Antigravity: manifesto atualizado' 'updated' ([string]$okRep.antigravityManifest.action)
    Assert-Equal 'so Antigravity: copia opaca removida' 'False' ([string](Test-Path -LiteralPath $agOpaque))
    Assert-Equal 'so Antigravity: .agents nao criado' 'False' ([string](Test-Path -LiteralPath (Join-Path $agOnlyProfile '.agents\skills\nexa')))
    # Terceiro: -WhatIf nao grava manifesto e nao limpa copia opaca recriada
    New-Item -ItemType Directory -Path $agOpaque -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agOpaque 'SKILL.md') -Value "# copia whatif`n" -Encoding utf8
    Set-Content -LiteralPath (Join-Path $agOnlyProfile '.gemini\config\skills.json') -Value '{"inherits":[{"path":"C:/shared/skills.json"}],"entries":[]}' -Encoding utf8
    $whatIfJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -WhatIf -AsJson | Out-String
    $whatIfRep = $whatIfJson | ConvertFrom-Json
    Assert-equal 'WhatIf: manifesto skipped' 'skipped' ([string]$whatIfRep.antigravityManifest.action)
    Assert-equal 'WhatIf: copia opaca preservada' 'True' ([string](Test-Path -LiteralPath $agOpaque))

    # Quarto: include_only que exclui nexa -> grava manifesto mas nao remove a copia
    New-Item -ItemType Directory -Path $agOpaque -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agOpaque 'SKILL.md') -Value "# copia include_only`n" -Encoding utf8
    $payloadSlash = (($agPayload | Split-Path -Parent) -replace '\\', '/')
    $incOnlyManifest = (@{
        inherits = @(@{ path = 'C:/shared/skills.json' })
        entries  = @(@{ path = $payloadSlash; include_only = @('other-skill') })
    } | ConvertTo-Json -Depth 6)
    Set-Content -LiteralPath (Join-Path $agOnlyProfile '.gemini\config\skills.json') -Value $incOnlyManifest -Encoding utf8
    $incJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -Confirm:$false -AsJson | Out-String
    $incRep = $incJson | ConvertFrom-Json
    Assert-equal 'include_only: manifesto updated' 'updated' ([string]$incRep.antigravityManifest.action)
    Assert-equal 'include_only: copia opaca preservada' 'True' ([string](Test-Path -LiteralPath $agOpaque))
    $skipCov = @($incRep.links | Where-Object { $_.skill -eq 'nexa' -and $_.action -eq 'skipped-not-covered-by-manifest' })
    Assert-Equal 'include_only: action skipped-not-covered-by-manifest' '1' ([string]$skipCov.Count)

    # Quinto: junction com nome oficial e alvo de terceiro deve ser preservada apos cobertura do manifesto
    $agThird = New-TempDir
    try {
        $agThirdSkill = Join-Path $agThird 'nexa'
        New-Item -ItemType Directory -Path $agThirdSkill -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $agThirdSkill 'SKILL.md') -Value "# nexa terceiro`n" -Encoding utf8
        if (Test-Path -LiteralPath $agOpaque) { Remove-Item -LiteralPath $agOpaque -Recurse -Force }
        New-Item -ItemType Junction -Path $agOpaque -Target $agThirdSkill | Out-Null
        Set-Content -LiteralPath (Join-Path $agOnlyProfile '.gemini\config\skills.json') -Value '{"inherits":[{"path":"C:/shared/skills.json"}],"entries":[]}' -Encoding utf8
        $thirdJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -Confirm:$false -AsJson | Out-String
        $thirdRep = $thirdJson | ConvertFrom-Json
        Assert-equal 'colisao wrapper: manifesto updated' 'updated' ([string]$thirdRep.antigravityManifest.action)
        Assert-equal 'colisao wrapper: junction de terceiro preservada' 'True' ([string](Test-Path -LiteralPath $agOpaque))
        $skipThird = @($thirdRep.links | Where-Object { $_.skill -eq 'nexa' -and $_.action -eq 'skipped-unmanaged-target' })
        Assert-equal 'colisao wrapper: action skipped-unmanaged-target' '1' ([string]$skipThird.Count)

        # Sexto: mesmo nome com alvo preferido (payload) continua removivel
        if (Test-Path -LiteralPath $agOpaque) { (Get-Item -LiteralPath $agOpaque -Force).Delete() }
        New-Item -ItemType Junction -Path $agOpaque -Target $agPayload | Out-Null
        $managedJson = & $scriptUnderTest -RepairOnly -SkipAudit -Skills nexa -Confirm:$false -AsJson | Out-String
        $managedRep = $managedJson | ConvertFrom-Json
        Assert-equal 'alvo preferido: junction removida' 'False' ([string](Test-Path -LiteralPath $agOpaque))
        $removedManaged = @($managedRep.links | Where-Object { $_.skill -eq 'nexa' -and $_.action -eq 'removed-stale-link' })
        Assert-equal 'alvo preferido: action removed-stale-link' '1' ([string]$removedManaged.Count)
    }
    finally {
        Remove-TempDir -Path $agThird
        if (Test-Path -LiteralPath $agOpaque) {
            $it = Get-Item -LiteralPath $agOpaque -Force -ErrorAction SilentlyContinue
            if ($null -ne $it -and $it.LinkType) { $it.Delete() }
            elseif (Test-Path -LiteralPath $agOpaque) { Remove-Item -LiteralPath $agOpaque -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocal
    foreach ($p in @($agOnlyProfile, $agOnlyLocal)) { Remove-TempDir -Path $p }
}

Write-Output '---'
if ($failures -eq 0) {
    Write-Output ("SELFTEST_OK: {0}/{0} casos passaram" -f $cases)
    Write-Output 'GX4A_SETUP_SAFE_SELFTEST_OK'
    exit 0
}
else {
    Write-Output ("SELFTEST_FAIL: {0} de {1} casos falharam" -f $failures, $cases)
    exit 1
}
