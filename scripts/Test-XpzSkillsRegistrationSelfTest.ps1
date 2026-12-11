#requires -Version 7.4

<#
.SYNOPSIS
    Self-test deterministico de Test-XpzSkillsRegistration.ps1.

.DESCRIPTION
    Monta uma raiz de skills e um perfil de usuário falsos em pasta temporaria e
    confere a classificação por ferramenta sem rede. Usa junctions (não exigem
    privilegio de administrador) para simular vinculos. O perfil falso e injetado
    via $env:USERPROFILE durante a invocacao e restaurado ao final.

    Cobre: OK, ausente, quebrada, coberta_por_compatibilidade e orfa.
    Casos isolados adicionais: compat do Cursor sozinho marca REGISTRATION_GAPS;
    vinculo nativo em ~/.cursor/skills produz Cursor OK e REGISTRATION_OK.
    Payload do GeneXus for Agents presente e vazio → EXTERNAL_SKILLS_GAPS; Grok sem Cursor e Cursor
    sem Grok (independentes); Copilot com orfao em .copilot\skills; LOCALAPPDATA isolado nos casos.
    reviewer-ro global do OpenCode, com opencode.jsonc SINTETICO no perfil falso: nao aplicavel,
    ausente (sem gap), defasado, forma interina tools:, canonico, comentario com chaves (defasado e
    canonico), homonimo e JSONC invalido; e a prova de que o conteudo do arquivo nao e impresso.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptUnderTest = Join-Path $PSScriptRoot 'Test-XpzSkillsRegistration.ps1'
if (-not (Test-Path -LiteralPath $scriptUnderTest -PathType Leaf)) {
    throw "BLOCK: script alvo nao encontrado: $scriptUnderTest"
}

$failures = 0
$cases = 0

function New-TempDir {
    $path = Join-Path $env:TEMP ('xpz-regselftest-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    return $path
}

function New-FakeSkill {
    param([string]$SkillRepoRoot, [string]$Name, [switch]$WithoutSkillMd)
    $dir = Join-Path $SkillRepoRoot $Name
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    if (-not $WithoutSkillMd) {
        Set-Content -LiteralPath (Join-Path $dir 'SKILL.md') -Value "# $Name" -Encoding utf8
    }
    return $dir
}

function New-Junction {
    param([string]$LinkDir, [string]$Name, [string]$Target)
    if (-not (Test-Path -LiteralPath $LinkDir -PathType Container)) {
        New-Item -ItemType Directory -Path $LinkDir -Force | Out-Null
    }
    New-Item -ItemType Junction -Path (Join-Path $LinkDir $Name) -Target $Target | Out-Null
}

function Get-SkillStatus {
    param($Report, [string]$Tool, [string]$Skill)
    $t = $Report.tools | Where-Object { $_.name -eq $Tool }
    if (-not $t) { return '<tool-ausente>' }
    $s = $t.skills | Where-Object { $_.name -eq $Skill }
    if (-not $s) { return '<skill-ausente>' }
    return $s.status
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

$fakeRepo = New-TempDir
$fakeProfile = New-TempDir
$fakeLocal = New-TempDir
$brokenTarget = Join-Path $fakeProfile 'broken-target'
$originalProfile = $env:USERPROFILE
$originalPath = $env:PATH
$originalLocalAppDataS1 = $env:LOCALAPPDATA

try {
    $env:PATH = ''
    # Isola LOCALAPPDATA e monta um payload falso do GeneXus for Agents (só nexa),
    # para que a auditoria de skills externas nao dependa da instalacao da maquina.
    $env:LOCALAPPDATA = $fakeLocal
    New-FakeSkill -SkillRepoRoot (Join-Path $fakeLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills') -Name 'nexa' | Out-Null
    # Inventario: skill-a, skill-b, skill-c (com SKILL.md). skill-removida sem SKILL.md.
    New-FakeSkill -SkillRepoRoot $fakeRepo -Name 'skill-a' | Out-Null
    New-FakeSkill -SkillRepoRoot $fakeRepo -Name 'skill-b' | Out-Null
    New-FakeSkill -SkillRepoRoot $fakeRepo -Name 'skill-c' | Out-Null
    New-FakeSkill -SkillRepoRoot $fakeRepo -Name 'skill-removida' -WithoutSkillMd | Out-Null

    New-Item -ItemType Directory -Path $brokenTarget -Force | Out-Null

    $claudeSkills = Join-Path $fakeProfile '.claude\skills'
    $codexSkills = Join-Path $fakeProfile '.codex\skills'
    $geminiSkills = Join-Path $fakeProfile '.gemini\config\skills'

    # OK em Claude
    New-Junction -LinkDir $claudeSkills -Name 'skill-a' -Target (Join-Path $fakeRepo 'skill-a')
    # quebrada em Claude (target removido depois)
    New-Junction -LinkDir $claudeSkills -Name 'skill-c' -Target $brokenTarget
    # orfa em Claude (aponta para o repo, mas não está no inventario)
    New-Junction -LinkDir $claudeSkills -Name 'skill-removida' -Target (Join-Path $fakeRepo 'skill-removida')
    # OK em Codex
    New-Junction -LinkDir $codexSkills -Name 'skill-b' -Target (Join-Path $fakeRepo 'skill-b')
    # Junction ignorada em Antigravity (.gemini\config\skills) -> ausente/not-read-by-antigravity
    New-Junction -LinkDir $geminiSkills -Name 'skill-a' -Target (Join-Path $fakeRepo 'skill-a')

    # Tornar skill-c quebrada: remover o alvo do junction
    Remove-Item -LiteralPath $brokenTarget -Recurse -Force

    # Marca ferramentas como instaladas de forma deterministica (independe do PATH real):
    Set-Content -LiteralPath (Join-Path $fakeProfile '.claude\settings.json') -Value '{}' -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile '.codex') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile '.codex\config.toml') -Value '' -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile '.cursor') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile '.cursor\mcp.json') -Value '{}' -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile '.config\opencode') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile '.config\opencode\opencode.json') -Value '{}' -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $fakeProfile '.gemini\config') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeProfile '.gemini\config\config.json') -Value '{}' -Encoding utf8

    $env:USERPROFILE = $fakeProfile
    $json = & $scriptUnderTest -RepoRoot $fakeRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $report = $json | ConvertFrom-Json

    Assert-Equal 'Claude/skill-a OK' 'OK' (Get-SkillStatus -Report $report -Tool 'ClaudeCode' -Skill 'skill-a')
    Assert-Equal 'Claude/skill-b ausente' 'ausente' (Get-SkillStatus -Report $report -Tool 'ClaudeCode' -Skill 'skill-b')
    Assert-Equal 'Claude/skill-c quebrada' 'quebrada' (Get-SkillStatus -Report $report -Tool 'ClaudeCode' -Skill 'skill-c')
    Assert-Equal 'Codex/skill-b OK' 'OK' (Get-SkillStatus -Report $report -Tool 'Codex' -Skill 'skill-b')
    Assert-Equal 'Cursor/skill-a compat' 'coberta_por_compatibilidade' (Get-SkillStatus -Report $report -Tool 'Cursor' -Skill 'skill-a')
    Assert-Equal 'Cursor/skill-b compat' 'coberta_por_compatibilidade' (Get-SkillStatus -Report $report -Tool 'Cursor' -Skill 'skill-b')
    Assert-Equal 'OpenCode/skill-a ausente' 'ausente' (Get-SkillStatus -Report $report -Tool 'OpenCode' -Skill 'skill-a')
    Assert-Equal 'Antigravity/skill-a junction ignorada -> ausente' 'ausente' (Get-SkillStatus -Report $report -Tool 'Antigravity' -Skill 'skill-a')
    $agSkillA = @($report.tools | Where-Object { $_.name -eq 'Antigravity' }).skills | Where-Object { $_.name -eq 'skill-a' }
    Assert-Equal 'Antigravity/skill-a reason not-read-by-antigravity' 'not-read-by-antigravity' ([string]$agSkillA.reason)
    Assert-Equal 'Antigravity/skill-b ausente' 'ausente' (Get-SkillStatus -Report $report -Tool 'Antigravity' -Skill 'skill-b')

    $script:cases++
    $orphanNames = @($report.orphans | ForEach-Object { $_.name })
    if ($orphanNames -contains 'skill-removida') {
        Write-Output 'PASS: orfa skill-removida detectada'
    }
    else {
        $script:failures++
        Write-Output ("FAIL: orfa skill-removida nao detectada (orfas: {0})" -f ($orphanNames -join ','))
    }

    $script:cases++
    if ($report.overall -eq 'REGISTRATION_GAPS') {
        Write-Output 'PASS: overall REGISTRATION_GAPS'
    }
    else {
        $script:failures++
        Write-Output ("FAIL: overall esperado REGISTRATION_GAPS, obtido {0}" -f $report.overall)
    }

    # Skills externas gerenciadas: a nexa deve aparecer na seção separada, e o veredito
    # externo deve ser independente do overall (aqui GAPS, pois a nexa está ausente).
    $script:cases++
    $nexaEntry = @($report.externalSkills | Where-Object { $_.name -eq 'nexa' })
    if ($nexaEntry.Count -eq 1) {
        Write-Output 'PASS: externalSkills contem nexa'
    }
    else {
        $script:failures++
        Write-Output ("FAIL: externalSkills deveria conter exatamente um nexa (obtido {0})" -f $nexaEntry.Count)
    }

    Assert-Equal 'externalOverall GAPS' 'EXTERNAL_SKILLS_GAPS' ([string]$report.externalOverall)
    Assert-Equal 'summary.externalOverall espelha topo' ([string]$report.externalOverall) ([string]$report.summary.externalOverall)
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppDataS1
    foreach ($p in @($fakeProfile, $fakeRepo, $fakeLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso isolado: so Cursor + skill so em .claude → compat marca REGISTRATION_GAPS
$compatRepo = New-TempDir
$compatProfile = New-TempDir
$compatLocal = New-TempDir
$originalLocalAppData = $env:LOCALAPPDATA
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $compatLocal
    New-FakeSkill -SkillRepoRoot $compatRepo -Name 'skill-only' | Out-Null
    New-Junction -LinkDir (Join-Path $compatProfile '.claude\skills') -Name 'skill-only' -Target (Join-Path $compatRepo 'skill-only')
    New-Item -ItemType Directory -Path (Join-Path $compatProfile '.cursor') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $compatProfile '.cursor\mcp.json') -Value '{}' -Encoding utf8

    $env:USERPROFILE = $compatProfile
    $compatJson = & $scriptUnderTest -RepoRoot $compatRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $compatReport = $compatJson | ConvertFrom-Json

    Assert-Equal 'isolado: Cursor compat' 'coberta_por_compatibilidade' (Get-SkillStatus -Report $compatReport -Tool 'Cursor' -Skill 'skill-only')
    Assert-Equal 'isolado: overall GAPS por compat' 'REGISTRATION_GAPS' ([string]$compatReport.overall)
    Assert-Equal 'isolado: missing 0' '0' ([string]$compatReport.summary.missing)
    Assert-Equal 'isolado: broken 0' '0' ([string]$compatReport.summary.broken)
    Assert-Equal 'isolado: orphans 0' '0' ([string]$compatReport.summary.orphans)
    $script:cases++
    if ([int]$compatReport.summary.coveredByCompat -ge 1) {
        Write-Output 'PASS: isolado: coveredByCompat >= 1'
    }
    else {
        $script:failures++
        Write-Output ("FAIL: isolado: coveredByCompat esperado >= 1, obtido {0}" -f $compatReport.summary.coveredByCompat)
    }
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($compatProfile, $compatRepo, $compatLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso isolado: vinculo nativo em .cursor/skills → Cursor OK e REGISTRATION_OK
$nativeRepo = New-TempDir
$nativeProfile = New-TempDir
$nativeLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $nativeLocal
    New-FakeSkill -SkillRepoRoot $nativeRepo -Name 'skill-only' | Out-Null
    New-Junction -LinkDir (Join-Path $nativeProfile '.cursor\skills') -Name 'skill-only' -Target (Join-Path $nativeRepo 'skill-only')
    New-Item -ItemType Directory -Path (Join-Path $nativeProfile '.cursor') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $nativeProfile '.cursor\mcp.json') -Value '{}' -Encoding utf8

    $env:USERPROFILE = $nativeProfile
    $nativeJson = & $scriptUnderTest -RepoRoot $nativeRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $nativeReport = $nativeJson | ConvertFrom-Json

    Assert-Equal 'nativo: Cursor OK' 'OK' (Get-SkillStatus -Report $nativeReport -Tool 'Cursor' -Skill 'skill-only')
    Assert-Equal 'nativo: overall OK' 'REGISTRATION_OK' ([string]$nativeReport.overall)
    Assert-Equal 'nativo: coveredByCompat 0' '0' ([string]$nativeReport.summary.coveredByCompat)
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($nativeProfile, $nativeRepo, $nativeLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso isolado: payload do GeneXus for Agents presente, mas sem nenhuma skill com SKILL.md → EXTERNAL_SKILLS_GAPS
$emptyPayloadRepo = New-TempDir
$emptyPayloadProfile = New-TempDir
$emptyPayloadLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $emptyPayloadLocal
    New-Item -ItemType Directory -Path (Join-Path $emptyPayloadLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills') -Force | Out-Null
    New-FakeSkill -SkillRepoRoot $emptyPayloadRepo -Name 'skill-only' | Out-Null

    $env:USERPROFILE = $emptyPayloadProfile
    $emptyPayloadJson = & $scriptUnderTest -RepoRoot $emptyPayloadRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $emptyPayloadReport = $emptyPayloadJson | ConvertFrom-Json

    Assert-Equal 'payload vazio: externalOverall GAPS' 'EXTERNAL_SKILLS_GAPS' ([string]$emptyPayloadReport.externalOverall)
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($emptyPayloadProfile, $emptyPayloadRepo, $emptyPayloadLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso isolado: Grok nativo em ~/.grok/skills, sem Cursor → Grok OK e REGISTRATION_OK
# (Grok e Cursor sao independentes: a ausencia de um nao gera erro no outro)
$grokRepo = New-TempDir
$grokProfile = New-TempDir
$grokLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $grokLocal
    New-FakeSkill -SkillRepoRoot $grokRepo -Name 'skill-only' | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $grokProfile '.grok') -Force | Out-Null
    New-Junction -LinkDir (Join-Path $grokProfile '.grok\skills') -Name 'skill-only' -Target (Join-Path $grokRepo 'skill-only')

    $env:USERPROFILE = $grokProfile
    $grokJson = & $scriptUnderTest -RepoRoot $grokRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $grokReport = $grokJson | ConvertFrom-Json

    Assert-Equal 'grok nativo: Grok OK' 'OK' (Get-SkillStatus -Report $grokReport -Tool 'Grok' -Skill 'skill-only')
    Assert-Equal 'grok nativo: Cursor nao instalado nao e gap' 'REGISTRATION_OK' ([string]$grokReport.overall)
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($grokProfile, $grokRepo, $grokLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso isolado: Cursor com vinculo nativo, sem ~/.grok → Cursor OK, Grok nao instalado e REGISTRATION_OK
# (~/.cursor/skills nao instala nem satisfaz Grok)
$cursorOnlyRepo = New-TempDir
$cursorOnlyProfile = New-TempDir
$cursorOnlyLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $cursorOnlyLocal
    New-FakeSkill -SkillRepoRoot $cursorOnlyRepo -Name 'skill-only' | Out-Null
    New-Junction -LinkDir (Join-Path $cursorOnlyProfile '.cursor\skills') -Name 'skill-only' -Target (Join-Path $cursorOnlyRepo 'skill-only')
    Set-Content -LiteralPath (Join-Path $cursorOnlyProfile '.cursor\mcp.json') -Value '{}' -Encoding utf8

    $env:USERPROFILE = $cursorOnlyProfile
    $cursorOnlyJson = & $scriptUnderTest -RepoRoot $cursorOnlyRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $cursorOnlyReport = $cursorOnlyJson | ConvertFrom-Json

    $grokTool = $cursorOnlyReport.tools | Where-Object { $_.name -eq 'Grok' }
    Assert-Equal 'cursor sem grok: Cursor OK' 'OK' (Get-SkillStatus -Report $cursorOnlyReport -Tool 'Cursor' -Skill 'skill-only')
    Assert-Equal 'cursor sem grok: Grok nao instalado' 'False' ([string]$grokTool.installed)
    Assert-Equal 'cursor sem grok: overall OK' 'REGISTRATION_OK' ([string]$cursorOnlyReport.overall)
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($cursorOnlyProfile, $cursorOnlyRepo, $cursorOnlyLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso isolado: Copilot instalado (~/.copilot) sem vinculo nativo → ausente; vinculo de skill de setup
# em ~/.copilot/skills → orfao (varredura inclui .copilot\skills)
$copRepo = New-TempDir
$copProfile = New-TempDir
$copLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $copLocal
    New-FakeSkill -SkillRepoRoot $copRepo -Name 'skill-only' | Out-Null
    $setupTarget = New-FakeSkill -SkillRepoRoot $copRepo -Name 'xpz-skills-setup'
    New-Item -ItemType Directory -Path (Join-Path $copProfile '.copilot') -Force | Out-Null
    New-Junction -LinkDir (Join-Path $copProfile '.copilot\skills') -Name 'xpz-skills-setup' -Target $setupTarget

    $env:USERPROFILE = $copProfile
    $copJson = & $scriptUnderTest -RepoRoot $copRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $copReport = $copJson | ConvertFrom-Json

    $copOrphans = @($copReport.orphans | Where-Object { $_.name -eq 'xpz-skills-setup' -and $_.dir -like '*\.copilot\skills' })
    Assert-Equal 'copilot: skill-only ausente' 'ausente' (Get-SkillStatus -Report $copReport -Tool 'Copilot' -Skill 'skill-only')
    Assert-Equal 'copilot: setup em .copilot\skills e orfao' '1' ([string]$copOrphans.Count)
    Assert-Equal 'copilot: overall GAPS' 'REGISTRATION_GAPS' ([string]$copReport.overall)
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($copProfile, $copRepo, $copLocal)) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Casos isolados: reviewer-ro GLOBAL do OpenCode (opencodeReviewerRo), com opencode.jsonc SINTETICO
# num perfil falso. Uma skill com vinculo nativo do OpenCode deixa o overall dependente so do reviewer-ro.
$rroRepo = New-TempDir
$rroLocal = New-TempDir
$rroWork = New-TempDir
$rroProfiles = [System.Collections.Generic.List[string]]::new()
$installerRro = Join-Path $PSScriptRoot 'Install-OpenCodeReviewerRoAgent.ps1'
$sentinel = 'sk-SENTINELA-NAO-IMPRIMIR-7781'
try {
    $env:LOCALAPPDATA = $rroLocal
    New-FakeSkill -SkillRepoRoot $rroRepo -Name 'skill-only' | Out-Null

    # Canonico gerado pelo proprio instalador num caminho temporario (nunca a configuracao real).
    $canonPath = Join-Path $rroWork 'canonico.jsonc'
    & $installerRro -JsoncPath $canonPath | Out-Null
    $canonRaw = Get-Content -LiteralPath $canonPath -Raw -Encoding utf8
    $oldForm = '{ "provider": { "x": { "options": { "apiKey": "' + $sentinel + '" } } }, "agent": { "reviewer-ro": { "description": "x", "mode": "all", "permission": { "*": "deny", "read": "allow", "grep": "allow", "glob": "allow", "list": "allow", "edit": "deny", "bash": "deny", "webfetch": "deny", "websearch": "deny", "task": "deny", "external_directory": "deny" } } } }'

    function Invoke-RroCase {
        param([string]$Name, [AllowNull()][string]$Jsonc, [switch]$NoOpenCode, [switch]$JsonOnly)
        $prof = New-TempDir
        $script:rroProfiles.Add($prof)
        if (-not $NoOpenCode) {
            New-Junction -LinkDir (Join-Path $prof '.config\opencode\skills') -Name 'skill-only' -Target (Join-Path $rroRepo 'skill-only')
            if ($JsonOnly) { Set-Content -LiteralPath (Join-Path $prof '.config\opencode\opencode.json') -Value '{}' -Encoding utf8 }
            if ($null -ne $Jsonc) { [System.IO.File]::WriteAllText((Join-Path $prof '.config\opencode\opencode.jsonc'), $Jsonc, (New-Object System.Text.UTF8Encoding($false))) }
        }
        $env:PATH = ''
        $env:USERPROFILE = $prof
        try {
            $jsonOut = & $scriptUnderTest -RepoRoot $rroRepo -AsJson | Out-String
            $textOut = & $scriptUnderTest -RepoRoot $rroRepo | Out-String
        }
        finally {
            $env:PATH = $originalPath
            $env:USERPROFILE = $originalProfile
        }
        return [pscustomobject]@{ report = ($jsonOut | ConvertFrom-Json); json = $jsonOut; text = $textOut }
    }

    $c = Invoke-RroCase -Name 'na' -Jsonc $null -NoOpenCode
    Assert-Equal 'reviewer-ro: OpenCode nao instalado => NOT_APPLICABLE' 'REVIEWER_RO_NOT_APPLICABLE' ([string]$c.report.opencodeReviewerRo.label)

    $c = Invoke-RroCase -Name 'missing' -Jsonc $null -JsonOnly
    Assert-Equal 'reviewer-ro: jsonc ausente => MISSING' 'REVIEWER_RO_MISSING' ([string]$c.report.opencodeReviewerRo.label)
    Assert-Equal 'reviewer-ro: MISSING nao marca gap' 'REGISTRATION_OK' ([string]$c.report.overall)
    Assert-Equal 'reviewer-ro: opencode.json presente reportado' 'True' ([string]$c.report.opencodeReviewerRo.opencodeJsonPresent)

    $c = Invoke-RroCase -Name 'missing-agent' -Jsonc '{ "agent": { "helper": { "mode": "all" } } }'
    Assert-Equal 'reviewer-ro: agent sem reviewer-ro => MISSING' 'REVIEWER_RO_MISSING' ([string]$c.report.opencodeReviewerRo.label)

    $c = Invoke-RroCase -Name 'stale' -Jsonc $oldForm
    Assert-Equal 'reviewer-ro: forma anterior (read escalar + grep allow) => STALE' 'REVIEWER_RO_STALE' ([string]$c.report.opencodeReviewerRo.label)
    Assert-Equal 'reviewer-ro: STALE marca gap' 'REGISTRATION_GAPS' ([string]$c.report.overall)
    Assert-Equal 'reviewer-ro: STALE lista 2 divergencias' '2' ([string]@($c.report.opencodeReviewerRo.divergences).Count)
    Assert-Equal 'reviewer-ro: STALE corrigivel pelo instalador' 'True' ([string]$c.report.opencodeReviewerRo.autoFixable)
    Assert-Equal 'reviewer-ro: fonte global' 'True' ([string]([string]$c.report.opencodeReviewerRo.source).StartsWith('global:'))
    Assert-Equal 'reviewer-ro: conteudo do jsonc nao aparece no JSON nem no texto' 'False' ([string]($c.json.Contains($sentinel) -or $c.text.Contains($sentinel)))
    Assert-Equal 'reviewer-ro: summary espelha o label' 'REVIEWER_RO_STALE' ([string]$c.report.summary.opencodeReviewerRo)

    $c = Invoke-RroCase -Name 'tools' -Jsonc '{ "agent": { "reviewer-ro": { "mode": "primary", "tools": { "edit": false, "bash": false } } } }'
    Assert-Equal 'reviewer-ro: forma interina tools: => STALE' 'REVIEWER_RO_STALE' ([string]$c.report.opencodeReviewerRo.label)

    $c = Invoke-RroCase -Name 'ok' -Jsonc $canonRaw
    Assert-Equal 'reviewer-ro: canonico => OK' 'REVIEWER_RO_OK' ([string]$c.report.opencodeReviewerRo.label)
    Assert-Equal 'reviewer-ro: canonico nao marca gap' 'REGISTRATION_OK' ([string]$c.report.overall)

    $braceStale = $oldForm.Replace('{ "provider"', "{`n  // nota {nao mexer}`n  `"provider`"")
    $c = Invoke-RroCase -Name 'brace-stale' -Jsonc $braceStale
    Assert-Equal 'reviewer-ro: comentario com chaves + defasado => NOT_AUTOFIXABLE' 'REVIEWER_RO_NOT_AUTOFIXABLE' ([string]$c.report.opencodeReviewerRo.label)
    Assert-Equal 'reviewer-ro: NOT_AUTOFIXABLE marca gap' 'REGISTRATION_GAPS' ([string]$c.report.overall)
    Assert-Equal 'reviewer-ro: NOT_AUTOFIXABLE ainda lista as divergencias' '2' ([string]@($c.report.opencodeReviewerRo.divergences).Count)

    $braceOk = $canonRaw.Replace('"$schema"', "// nota {nao mexer}`n  `"`$schema`"")
    $c = Invoke-RroCase -Name 'brace-ok' -Jsonc $braceOk
    Assert-Equal 'reviewer-ro: comentario com chaves + canonico => OK' 'REVIEWER_RO_OK' ([string]$c.report.opencodeReviewerRo.label)

    $c = Invoke-RroCase -Name 'homonimo' -Jsonc '{ "metadata": { "reviewer-ro": { "note": "x" } }, "agent": { "helper": { "mode": "all" } } }'
    Assert-Equal 'reviewer-ro: homonimo fora de agent => NOT_AUTOFIXABLE' 'REVIEWER_RO_NOT_AUTOFIXABLE' ([string]$c.report.opencodeReviewerRo.label)

    $c = Invoke-RroCase -Name 'invalido' -Jsonc '{ "agent": '
    Assert-Equal 'reviewer-ro: JSONC invalido => NOT_AUTOFIXABLE' 'REVIEWER_RO_NOT_AUTOFIXABLE' ([string]$c.report.opencodeReviewerRo.label)

    # Raiz que nao e objeto: ConvertFrom-Json desembrulharia `[{...}]` e o canonico dentro da lista
    # passaria por OK; null derrubava a auditoria inteira. Todos => NOT_AUTOFIXABLE, sem cair.
    $rootCases = [ordered]@{ 'raiz-lista-vazia' = '[]'; 'raiz-null' = 'null'; 'raiz-escalar' = '"x"'; 'raiz-lista-canonica' = ('[' + $canonRaw.Trim() + ']') }
    foreach ($rootName in $rootCases.Keys) {
        $c = Invoke-RroCase -Name $rootName -Jsonc $rootCases[$rootName]
        Assert-Equal "reviewer-ro: $rootName => NOT_AUTOFIXABLE" 'REVIEWER_RO_NOT_AUTOFIXABLE' ([string]$c.report.opencodeReviewerRo.label)
        Assert-Equal "reviewer-ro: $rootName marca gap" 'REGISTRATION_GAPS' ([string]$c.report.overall)
    }
}
finally {
    $env:PATH = $originalPath
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @(@($rroProfiles) + @($rroRepo, $rroLocal, $rroWork))) {
        if (Test-Path -LiteralPath $p) {
            Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
                ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# Caso: skill externa com destinos nativos multiplos (.codex e .agents) reporta o PIOR estado, nao o primeiro OK
$wcRepo = New-TempDir
$wcProfile = New-TempDir
$wcLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $wcLocal
    $wcPayload = Join-Path $wcLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills'
    $wcSkillDir = New-FakeSkill -SkillRepoRoot $wcPayload -Name 'nexa'
    $env:USERPROFILE = $wcProfile
    New-Item -ItemType Directory -Path (Join-Path $wcProfile '.codex') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $wcProfile '.codex\config.toml') -Value '' -Encoding utf8
    New-Junction -LinkDir (Join-Path $wcProfile '.codex\skills') -Name 'nexa' -Target $wcSkillDir
    New-Item -ItemType Directory -Path (Join-Path $wcProfile '.agents\skills\nexa') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $wcProfile '.agents\skills\nexa\SKILL.md') -Value '# copia' -Encoding utf8
    $wcJson = & $scriptUnderTest -RepoRoot $wcRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $wcReport = $wcJson | ConvertFrom-Json
    Assert-Equal 'nativos multiplos: copia em .agents nao some atras do link valido em .codex' 'EXTERNAL_SKILLS_GAPS' ([string]$wcReport.externalOverall)
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($wcRepo, $wcProfile, $wcLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: skill com nome invalido no payload vira gap na auditoria (o reparo ja bloqueia)
$inRepo = New-TempDir
$inProfile = New-TempDir
$inLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $inLocal
    $inPayload = Join-Path $inLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills'
    $inOk = New-FakeSkill -SkillRepoRoot $inPayload -Name 'nexa'
    New-FakeSkill -SkillRepoRoot $inPayload -Name 'Nome_Invalido' | Out-Null
    $env:USERPROFILE = $inProfile
    New-Junction -LinkDir (Join-Path $inProfile '.claude\skills') -Name 'nexa' -Target $inOk
    $inJson = & $scriptUnderTest -RepoRoot $inRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $inReport = $inJson | ConvertFrom-Json
    Assert-Equal 'nome invalido no payload: externalOverall GAPS' 'EXTERNAL_SKILLS_GAPS' ([string]$inReport.externalOverall)
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($inRepo, $inProfile, $inLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: skill interna com vinculo valido em .codex e vinculo quebrado em .agents reporta quebrada (quebrada vence OK)
$ibRepo = New-TempDir
$ibProfile = New-TempDir
$ibLocal = New-TempDir
$ibBroken = Join-Path $ibProfile 'broken-target'
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $ibLocal
    New-FakeSkill -SkillRepoRoot (Join-Path $ibLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills') -Name 'nexa' | Out-Null
    New-FakeSkill -SkillRepoRoot $ibRepo -Name 'skill-x' | Out-Null
    New-Item -ItemType Directory -Path $ibBroken -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $ibProfile '.codex') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $ibProfile '.codex\config.toml') -Value '' -Encoding utf8
    New-Junction -LinkDir (Join-Path $ibProfile '.codex\skills') -Name 'skill-x' -Target (Join-Path $ibRepo 'skill-x')
    New-Junction -LinkDir (Join-Path $ibProfile '.agents\skills') -Name 'skill-x' -Target $ibBroken
    Remove-Item -LiteralPath $ibBroken -Recurse -Force
    $env:USERPROFILE = $ibProfile
    $ibJson = & $scriptUnderTest -RepoRoot $ibRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $ibReport = $ibJson | ConvertFrom-Json
    Assert-Equal 'interna: link quebrado em .agents nao some atras do valido em .codex' 'quebrada' (Get-SkillStatus -Report $ibReport -Tool 'Codex' -Skill 'skill-x')
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($ibRepo, $ibProfile, $ibLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: payload so com pasta de nome invalido: texto aponta o nome (nao diz "sem nenhuma skill") e o JSON expoe o nome
$ngRepo = New-TempDir
$ngProfile = New-TempDir
$ngLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $ngLocal
    New-FakeSkill -SkillRepoRoot (Join-Path $ngLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills') -Name 'Nome_Invalido' | Out-Null
    $env:USERPROFILE = $ngProfile
    $ngJson = & $scriptUnderTest -RepoRoot $ngRepo -AsJson | Out-String
    $ngText = & $scriptUnderTest -RepoRoot $ngRepo | Out-String
    $env:USERPROFILE = $originalProfile
    $ngReport = $ngJson | ConvertFrom-Json
    Assert-Equal 'nome invalido sozinho: JSON expoe o nome' 'Nome_Invalido' (@($ngReport.invalidExternalSkillNames) -join ',')
    Assert-Equal 'nome invalido sozinho: texto aponta o nome' 'True' ([string]($ngText -match 'Nome_Invalido'))
    Assert-Equal 'nome invalido sozinho: texto nao diz sem nenhuma skill' 'False' ([string]($ngText -match 'sem nenhuma skill com SKILL.md'))
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($ngRepo, $ngProfile, $ngLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: pasta de nome invalido SEM SKILL.md nao e skill: nao gera gap nem entra em invalidExternalSkillNames (igual ao reparo)
$auxRepo = New-TempDir
$auxProfile = New-TempDir
$auxLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $auxLocal
    $auxPayload = Join-Path $auxLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills'
    $auxOk = New-FakeSkill -SkillRepoRoot $auxPayload -Name 'nexa'
    New-Item -ItemType Directory -Path (Join-Path $auxPayload 'Aux_Sem_Skill') -Force | Out-Null
    $env:USERPROFILE = $auxProfile
    New-Junction -LinkDir (Join-Path $auxProfile '.claude\skills') -Name 'nexa' -Target $auxOk
    $auxJson = & $scriptUnderTest -RepoRoot $auxRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $auxReport = $auxJson | ConvertFrom-Json
    Assert-Equal 'pasta invalida sem SKILL.md: externalOverall OK' 'EXTERNAL_SKILLS_OK' ([string]$auxReport.externalOverall)
    Assert-Equal 'pasta invalida sem SKILL.md: fora de invalidExternalSkillNames' '0' ([string]@($auxReport.invalidExternalSkillNames).Count)
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($auxRepo, $auxProfile, $auxLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: vinculo cujo alvo esta numa pasta irma de prefixo igual nao e orfao da raiz auditada (gap 5)
$sibRepo = New-TempDir
$sibRoot = $sibRepo + '-backup'
$sibProfile = New-TempDir
$sibLocal = New-TempDir
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $sibLocal
    New-FakeSkill -SkillRepoRoot (Join-Path $sibLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills') -Name 'nexa' | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $sibRoot 'skill-irma') -Force | Out-Null
    $env:USERPROFILE = $sibProfile
    New-Junction -LinkDir (Join-Path $sibProfile '.claude\skills') -Name 'skill-irma' -Target (Join-Path $sibRoot 'skill-irma')
    $sibJson = & $scriptUnderTest -RepoRoot $sibRepo -AsJson | Out-String
    $env:USERPROFILE = $originalProfile
    $sibReport = $sibJson | ConvertFrom-Json
    Assert-Equal 'irma com prefixo igual: nao e orfa da raiz' '0' ([string]@($sibReport.orphans | Where-Object { $_.name -eq 'skill-irma' }).Count)
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($sibRepo, $sibRoot, $sibProfile, $sibLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

# Caso: manifesto ~/.gemini/config/skills.json do Antigravity (interno + externo + til + JSONC + inherits + stale + limpeza)
$agRepo = New-TempDir
$agStaleRepo = New-TempDir
$agProfile = New-TempDir
$agLocal = New-TempDir
$updateScript = Join-Path $PSScriptRoot 'Update-AntigravitySkillsManifest.ps1'
try {
    $env:PATH = ''
    $env:LOCALAPPDATA = $agLocal
    $env:USERPROFILE = $agProfile

    New-FakeSkill -SkillRepoRoot $agRepo -Name 'skill-a' | Out-Null
    New-FakeSkill -SkillRepoRoot $agRepo -Name 'xpz-skills-setup' | Out-Null
    New-FakeSkill -SkillRepoRoot $agRepo -Name 'xpz-mcp-integrations-setup' | Out-Null
    New-FakeSkill -SkillRepoRoot $agStaleRepo -Name 'skill-a' | Out-Null
    New-FakeSkill -SkillRepoRoot (Join-Path $agLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills') -Name 'nexa' | Out-Null

    New-Item -ItemType Directory -Path (Join-Path $agProfile '.gemini\config') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\config.json') -Value '{}' -Encoding utf8
    New-Item -ItemType Directory -Path (Join-Path $agProfile '.codex') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $agProfile '.codex\config.toml') -Value '' -Encoding utf8

    # Junction em .agents\skills deve continuar OK para Codex, mas nao contar para Antigravity
    New-Junction -LinkDir (Join-Path $agProfile '.agents\skills') -Name 'skill-a' -Target (Join-Path $agRepo 'skill-a')
    # Junction residual gerenciada em .gemini\config\skills + junction de terceiro (deve ser preservada)
    New-Junction -LinkDir (Join-Path $agProfile '.gemini\config\skills') -Name 'skill-a' -Target (Join-Path $agRepo 'skill-a')
    New-Junction -LinkDir (Join-Path $agProfile '.gemini\config\skills') -Name 'third-party' -Target (Join-Path $agRepo 'skill-a')

    # 1) Manifesto inicial com inherits, URL https:// em customProp, entrada com ~/, e entrada stale
    $agStaleSlash = ($agStaleRepo -replace '\\', '/')
    $initManifest = @"
{
  "inherits": [{ "path": "C:/shared/skills.json" }],
  "customUrl": "https://example.com/ok",
  "entries": [
    { "path": "~/nao-expande" },
    { "path": "$agStaleSlash" }
  ]
}
"@
    Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Value $initManifest -Encoding utf8

    $agJson1 = & $scriptUnderTest -RepoRoot $agRepo -AsJson | Out-String
    $agRep1 = $agJson1 | ConvertFrom-Json
    Assert-Equal 'manifesto: customUrl nao dispara JSONC comment' 'True' ([string]$agRep1.antigravityManifest.validJson)
    Assert-Equal 'manifesto: inheritsPresent true' 'True' ([string]$agRep1.antigravityManifest.inheritsPresent)
    Assert-Equal 'manifesto: ~/ detectado em invalidEntries' '1' ([string]@($agRep1.antigravityManifest.invalidEntries | Where-Object { $_.reason -eq 'unexpanded-tilde' }).Count)
    Assert-Equal 'manifesto: staleEntries detectado' '1' ([string]@($agRep1.antigravityManifest.staleEntries).Count)
    Assert-Equal 'Codex/skill-a OK via .agents junction' 'OK' (Get-SkillStatus -Report $agRep1 -Tool 'Codex' -Skill 'skill-a')
    Assert-Equal 'Antigravity/skill-a ausente com junction ignorada' 'ausente' (Get-SkillStatus -Report $agRep1 -Tool 'Antigravity' -Skill 'skill-a')

    # 2) Atualizar manifesto via Update-AntigravitySkillsManifest.ps1 (preservando inherits/customUrl, removendo stale junction so em .gemini)
    $updJson = & $updateScript -RepoRoot $agRepo -IncludeRepo -IncludeGx4aPayload -RemoveStaleGeminiJunctions -Confirm:$false -AsJson | Out-String
    $updRep = $updJson | ConvertFrom-Json
    Assert-Equal 'update manifesto gravado' 'True' ([string]$updRep.manifestWritten)
    Assert-Equal 'update manifesto criou backup' 'True' ([string](Test-Path -LiteralPath $updRep.backupPath))
    Assert-equal 'update removeu junction gerenciada so em .gemini' '1' ([string]@($updRep.removedJunctions).Count)
    Assert-equal 'update preservou junction de terceiro' '1' ([string]@($updRep.skippedUnmanagedJunctions).Count)
    Assert-equal 'junction de terceiro ainda existe' 'True' ([string](Test-Path -LiteralPath (Join-Path $agProfile '.gemini\config\skills\third-party')))
    Assert-Equal 'junction em .agents preservada para Codex' 'True' ([string](Test-Path -LiteralPath (Join-Path $agProfile '.agents\skills\skill-a')))

    # 2b) Colisao de nome: junction com nome gerenciado apontando para alvo de terceiro deve ser preservada;
    #     junction gerenciada real (nome+alvo no inventario) continua removivel.
    $agThirdCollision = New-TempDir
    try {
        New-FakeSkill -SkillRepoRoot $agThirdCollision -Name 'skill-a' | Out-Null
        $payloadNexa = Join-Path $agLocal 'Programs\GeneXus\GeneXus4Agents\payload\skills\nexa'
        New-Junction -LinkDir (Join-Path $agProfile '.gemini\config\skills') -Name 'skill-a' -Target (Join-Path $agThirdCollision 'skill-a')
        New-Junction -LinkDir (Join-Path $agProfile '.gemini\config\skills') -Name 'nexa' -Target $payloadNexa

        $updJsonCollision = & $updateScript -RepoRoot $agRepo -IncludeRepo -IncludeGx4aPayload -RemoveStaleGeminiJunctions -Confirm:$false -AsJson | Out-String
        $updRepCollision = $updJsonCollision | ConvertFrom-Json
        Assert-Equal 'colisao: removeu so junction gerenciada por nome+alvo' '1' ([string]@($updRepCollision.removedJunctions).Count)
        Assert-equal 'colisao: preservou nome gerenciado com alvo de terceiro' 'True' ([string](Test-Path -LiteralPath (Join-Path $agProfile '.gemini\config\skills\skill-a')))
        Assert-equal 'colisao: skill-a de terceiro consta em skippedUnmanaged' '1' ([string]@($updRepCollision.skippedUnmanagedJunctions | Where-Object { $_ -like '*\skill-a' }).Count)
        Assert-equal 'colisao: nexa gerenciada removida' 'False' ([string](Test-Path -LiteralPath (Join-Path $agProfile '.gemini\config\skills\nexa')))
        Assert-equal 'colisao: third-party por nome distinto ainda existe' 'True' ([string](Test-Path -LiteralPath (Join-Path $agProfile '.gemini\config\skills\third-party')))

        # 2c) RemoveStale sem cobertura no manifesto: preserva junction gerenciada por nome+alvo
        $manifestBeforeUncovered = Get-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Raw -Encoding utf8
        $collisionSkillAPath = Join-Path $agProfile '.gemini\config\skills\skill-a'
        if (Test-Path -LiteralPath $collisionSkillAPath) {
            (Get-Item -LiteralPath $collisionSkillAPath -Force).Delete()
        }
        New-Junction -LinkDir (Join-Path $agProfile '.gemini\config\skills') -Name 'skill-a' -Target (Join-Path $agRepo 'skill-a')
        Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Value '{"entries":[]}' -Encoding utf8
        $updJsonUncovered = & $updateScript -RepoRoot $agRepo -RemoveStaleGeminiJunctions -Confirm:$false -AsJson | Out-String
        $updRepUncovered = $updJsonUncovered | ConvertFrom-Json
        Assert-equal 'sem cobertura: nao removeu junction' '0' ([string]@($updRepUncovered.removedJunctions).Count)
        Assert-equal 'sem cobertura: skill-a preservada' 'True' ([string](Test-Path -LiteralPath (Join-Path $agProfile '.gemini\config\skills\skill-a')))
        Assert-equal 'sem cobertura: skippedNotCovered' '1' ([string]@($updRepUncovered.skippedNotCoveredJunctions).Count)
        Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Value $manifestBeforeUncovered -Encoding utf8
    }
    finally {
        Remove-Item -LiteralPath $agThirdCollision -Recurse -Force -ErrorAction SilentlyContinue
        $collisionSkillA = Join-Path $agProfile '.gemini\config\skills\skill-a'
        if (Test-Path -LiteralPath $collisionSkillA) {
            (Get-Item -LiteralPath $collisionSkillA -Force).Delete()
        }
    }

    # Remover entradas de teste invalid/stale manualmente preservando repo+payload+inherits+customUrl para validar OK
    $rawSaved = Get-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Raw -Encoding utf8 | ConvertFrom-Json
    Assert-Equal 'inherits preservado apos update' '1' ([string]@($rawSaved.inherits).Count)
    Assert-Equal 'customUrl preservado apos update' 'https://example.com/ok' ([string]$rawSaved.customUrl)
    $cleanEntries = @($rawSaved.entries | Where-Object { $_.path -ne '~/nao-expande' -and $_.path -ne $agStaleSlash })
    $rawSaved.entries = $cleanEntries
    ($rawSaved | ConvertTo-Json -Depth 10) | Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Encoding utf8

    $agJson2 = & $scriptUnderTest -RepoRoot $agRepo -AsJson | Out-String
    $agRep2 = $agJson2 | ConvertFrom-Json
    Assert-Equal 'Antigravity/skill-a OK via manifesto' 'OK' (Get-SkillStatus -Report $agRep2 -Tool 'Antigravity' -Skill 'skill-a')
    $agSkillA2 = @($agRep2.tools | Where-Object { $_.name -eq 'Antigravity' }).skills | Where-Object { $_.name -eq 'skill-a' }
    Assert-Equal 'Antigravity/skill-a coverage=manifest' 'manifest' ([string]$agSkillA2.coverage)
    $agExtNexa = @($agRep2.externalSkills | Where-Object { $_.name -eq 'nexa' }).tools | Where-Object { $_.name -eq 'Antigravity' }
    Assert-Equal 'Antigravity externa nexa OK via manifesto' 'OK' ([string]$agExtNexa.status)
    Assert-Equal 'setup skills nao expostas' '0' ([string]@($agRep2.antigravityManifest.exposedSetupSkills).Count)

    # 3) JSONC com comentario deve falhar fechado
    Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Value "// comentario`n{}" -Encoding utf8
    $agJson3 = & $scriptUnderTest -RepoRoot $agRepo -AsJson | Out-String
    $agRep3 = $agJson3 | ConvertFrom-Json
    Assert-Equal 'JSONC com comentario: validJson false' 'False' ([string]$agRep3.antigravityManifest.validJson)
    Assert-Equal 'JSONC com comentario: hasComments true' 'True' ([string]$agRep3.antigravityManifest.hasComments)
    Assert-equal 'JSONC com comentario: REGISTRATION_GAPS' 'REGISTRATION_GAPS' ([string]$agRep3.overall)

    # Exclude global com regex invalida: cobertura fail-closed (nao liberar limpeza)
    . (Join-Path $PSScriptRoot 'XpzAntigravitySkillsManifestSupport.ps1')
    $agRepoSlash = ($agRepo -replace '\\', '/')
    $badExcludeManifest = "{`"exclude`":[`"[invalid`"],`"entries`":[{`"path`":`"$agRepoSlash`"}]}"
    Set-Content -LiteralPath (Join-Path $agProfile '.gemini\config\skills.json') -Value $badExcludeManifest -Encoding utf8
    $badMan = Read-AntigravitySkillsManifest -ProfileRoot $agProfile
    $badCov = Test-AntigravityManifestCoversSkill -Manifest $badMan -SkillName 'skill-a' -ExpectedParentDir $agRepo
    Assert-equal 'exclude regex invalida: invalidEntries' '1' ([string]@($badMan.invalidEntries | Where-Object { $_.reason -eq 'invalid-regex' -and $_.path -eq '<top-level-exclude>' }).Count)
    Assert-equal 'exclude regex invalida: covered false' 'False' ([string]$badCov.covered)
}
finally {
    $env:USERPROFILE = $originalProfile
    $env:PATH = $originalPath
    $env:LOCALAPPDATA = $originalLocalAppData
    foreach ($p in @($agRepo, $agStaleRepo, $agProfile, $agLocal)) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Output '---'
if ($failures -eq 0) {
    Write-Output ("SELFTEST_OK: {0}/{0} casos passaram" -f $cases)
    exit 0
}
else {
    Write-Output ("SELFTEST_FAIL: {0} de {1} casos falharam" -f $failures, $cases)
    exit 1
}
