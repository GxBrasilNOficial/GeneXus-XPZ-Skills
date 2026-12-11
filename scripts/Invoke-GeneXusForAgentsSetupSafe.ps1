#requires -Version 7.4

<#
.SYNOPSIS
    Wrapper seguro do GeneXus for Agents: roda o setup (opcional), reaplica
    junctions/symlinks e atualiza o manifesto Antigravity (skills.json) no Windows.

.DESCRIPTION
    O gx4a-setup oficial copia pastas reais das skills oficiais nos diretórios de
    skills das ferramentas e remove symlinks/junctions existentes. Este script:
      1) executa o instalador quando -SetupPath e informado (salvo -RepairOnly);
      2) descobre as skills oficiais em
         %LOCALAPPDATA%\Programs\GeneXus\GeneXus4Agents\payload\skills (subpastas
         com SKILL.md), salvo quando -Skills e informado;
      3) remove copia opaca / vinculo desatualizado;
      4) cria symlink (fallback junction) para o payload de cada skill nos
         destinos de vinculo de diretorio (Claude Code, Codex/OpenCode via
         .agents, Cursor, Grok e GitHub Copilot) e, no Windows, atualiza
         ~/.gemini/config/skills.json para o Antigravity antes de limpar
         residuos em .gemini/config/skills;
      5) opcionalmente revalida com Test-XpzSkillsRegistration.ps1.
    Sem fonte alternativa: o payload é a única fonte. Se ele não existir, o script
    para e orienta a instalar o GeneXus for Agents sem marcar harnesses; a skill de
    setup ajusta os vínculos depois.

    Nao impede o setup de copiar se ele for executado fora deste wrapper.
    Dono normativo: xpz-skills-setup/SKILL.md (opcao C / GENEXUS FOR AGENTS).

.PARAMETER SetupPath
    Caminho do instalador (ex.: gx4a-setup.exe baixado do Canary). Obrigatorio
    salvo -RepairOnly.

.PARAMETER SetupArgumentList
    Argumentos extras repassados ao instalador.

.PARAMETER RepairOnly
    Nao executa o setup; so reaplica os vinculos ao payload.

.PARAMETER Strategy
    Mantido por compatibilidade. Desde 2026-12-02 as duas estratégias produzem o
    mesmo conjunto de destinos de vinculo: .claude/skills, .agents/skills,
    .codex/skills, .config/opencode/skills, .cursor/skills (nativo Cursor
    obrigatorio), .grok/skills e .copilot/skills. Codex le .agents e .codex.
    Antigravity no Windows nao entra nessa matriz de junction/symlink: o
    manifesto ~/.gemini/config/skills.json e atualizado em passo separado.

.PARAMETER Skills
    Quais skills reparar. Default: todas as skills oficiais do payload (subpastas
    com SKILL.md em payload\skills).

.PARAMETER SkipAudit
    Nao invoca Test-XpzSkillsRegistration.ps1 ao final.

.PARAMETER AsJson
    Emite recibo JSON na saida padrao.

.EXAMPLE
    pwsh -NoProfile -File scripts/Invoke-GeneXusForAgentsSetupSafe.ps1 -RepairOnly -AsJson

.EXAMPLE
    pwsh -NoProfile -File scripts/Invoke-GeneXusForAgentsSetupSafe.ps1 -SetupPath "$env:USERPROFILE\Downloads\gx4a-setup.exe"
#>

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$SetupPath,

    [string[]]$SetupArgumentList = @(),

    [switch]$RepairOnly,

    [ValidateSet('compacta', 'expansiva')]
    [string]$Strategy = 'compacta',

    [string[]]$Skills = @(),

    [switch]$SkipAudit,

    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Deteccao de ferramenta instalada compartilhada (auditoria e reparo).
. (Join-Path $PSScriptRoot 'XpzToolDetectionSupport.ps1')
# Suporte compartilhado do manifesto ~/.gemini/config/skills.json (inclui Test-SamePath).
. (Join-Path $PSScriptRoot 'XpzAntigravitySkillsManifestSupport.ps1')

function Get-ProfileRoot {
    if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
        throw 'BLOCK: USERPROFILE nao definido.'
    }
    return $env:USERPROFILE
}

function Get-GeneXus4AgentsRoot {
    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        throw 'BLOCK: LOCALAPPDATA nao definido.'
    }
    return (Join-Path $env:LOCALAPPDATA 'Programs\GeneXus\GeneXus4Agents')
}

function Get-LinkTargetPath {
    param([System.IO.FileSystemInfo]$Item)
    if (-not $Item.LinkType) { return '' }
    $target = $Item.Target
    if ($null -eq $target) { return '' }
    $arr = @($target)
    if ($arr.Count -eq 0) { return '' }
    return [string]$arr[0]
}

function Get-PreferredSkillPath {
    param([Parameter(Mandatory = $true)][string]$SkillName)
    $root = Get-GeneXus4AgentsRoot
    $path = Join-Path $root ('payload\skills\' + $SkillName)
    if (-not (Test-Path -LiteralPath $path -PathType Container)) {
        throw ("BLOCK: payload da skill '{0}' nao encontrado: {1}. Oriente a instalar o GeneXus for Agents SEM marcar harnesses; a skill de setup ajusta os vinculos depois." -f $SkillName, $path)
    }
    $skillMd = Join-Path $path 'SKILL.md'
    if (-not (Test-Path -LiteralPath $skillMd -PathType Leaf)) {
        throw ("BLOCK: SKILL.md ausente no payload: {0}. Oriente a instalar o GeneXus for Agents SEM marcar harnesses; a skill de setup ajusta os vinculos depois." -f $skillMd)
    }
    return (Get-Item -LiteralPath $path).FullName
}

function Get-OfficialGxSkillNames {
    param([Parameter(Mandatory = $true)][string]$PayloadSkillsRoot)

    if (-not (Test-Path -LiteralPath $PayloadSkillsRoot -PathType Container)) {
        throw ("BLOCK: payload de skills do GeneXus for Agents ausente: {0}. Oriente a instalar o GeneXus for Agents SEM marcar harnesses; a skill de setup ajusta os vinculos depois." -f $PayloadSkillsRoot)
    }
    $names = @(
        Get-ChildItem -LiteralPath $PayloadSkillsRoot -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') -PathType Leaf } |
            ForEach-Object { [string]$_.Name } |
            Sort-Object
    )
    if ($names.Count -eq 0) {
        throw ("BLOCK: nenhuma skill oficial com SKILL.md em {0}. Reinstale o GeneXus for Agents SEM marcar harnesses." -f $PayloadSkillsRoot)
    }
    foreach ($n in $names) {
        if ($n -cnotmatch '^[a-z0-9][a-z0-9-]*$') {
            throw ("BLOCK: nome de skill oficial invalido no payload: {0}" -f $n)
        }
    }
    return $names
}

function Get-SkillLinkDestinationRels {
    param(
        [Parameter(Mandatory = $true)][string]$SkillName,
        [Parameter(Mandatory = $true)][string]$StrategyName
    )

    # Mesmo conjunto nas duas estrategias (ver .PARAMETER Strategy). Codex le .agents e .codex.
    # Grok Build le .grok. .cursor e nativo do Cursor (obrigatorio) e recebe o vinculo por ele, nao pelo Grok.
    # Antigravity no Windows usa ~/.gemini/config/skills.json (nao .gemini\config\skills).
    $rels = [System.Collections.Generic.List[string]]::new()
    [void]$rels.Add('.claude\skills')
    [void]$rels.Add('.agents\skills')
    [void]$rels.Add('.codex\skills')
    [void]$rels.Add('.config\opencode\skills')
    [void]$rels.Add('.cursor\skills')
    [void]$rels.Add('.grok\skills')
    [void]$rels.Add('.copilot\skills')

    # Dedup preservando ordem
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $out = [System.Collections.Generic.List[string]]::new()
    foreach ($r in $rels) {
        if ($seen.Add($r)) { [void]$out.Add($r) }
    }
    return @($out)
}

function Get-DirectoryTreeHashMap {
    # Caminho relativo (a partir da raiz) → SHA-256 de cada arquivo.
    param([Parameter(Mandatory = $true)][string]$Root)

    $rootFull = $Root.TrimEnd('\')
    $map = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in @(Get-ChildItem -LiteralPath $rootFull -Recurse -File -Force)) {
        $rel = $f.FullName.Substring($rootFull.Length)
        $map[$rel] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    }
    return $map
}

function Get-DirectoryTreeDifferences {
    # Lista os caminhos relativos que existem so de um lado ou cujo conteudo difere.
    param(
        [Parameter(Mandatory = $true)][string]$Left,
        [Parameter(Mandatory = $true)][string]$Right
    )

    $leftMap = Get-DirectoryTreeHashMap -Root $Left
    $rightMap = Get-DirectoryTreeHashMap -Root $Right
    $diffs = [System.Collections.Generic.List[string]]::new()
    foreach ($k in $leftMap.Keys) {
        if (-not $rightMap.ContainsKey($k) -or $rightMap[$k] -ne $leftMap[$k]) { [void]$diffs.Add($k) }
    }
    foreach ($k in $rightMap.Keys) {
        if (-not $leftMap.ContainsKey($k)) { [void]$diffs.Add($k) }
    }
    return @($diffs | Sort-Object -Unique)
}

function New-SkillLinkToPreferred {
    param(
        [Parameter(Mandatory = $true)][string]$LinkPath,
        [Parameter(Mandatory = $true)][string]$PreferredPath
    )

    $parent = Split-Path -Parent $LinkPath
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    $action = 'create'
    $linkTypeUsed = ''
    $copyDifferences = @()
    $prompt = ("Criar vinculo -> {0}" -f $PreferredPath)
    if (Test-Path -LiteralPath $LinkPath) {
        $item = Get-Item -LiteralPath $LinkPath -Force
        if ($item.LinkType) {
            $current = Get-LinkTargetPath -Item $item
            if (Test-SamePath -A $current -B $PreferredPath) {
                return [ordered]@{
                    path = $LinkPath; action = 'unchanged'; linkType = [string]$item.LinkType
                    target = $PreferredPath; error = ''
                }
            }
            $action = 'retarget'
            $prompt = ("Trocar vinculo desatualizado e criar vinculo -> {0}" -f $PreferredPath)
        }
        else {
            # Pasta real (copia opaca). Nunca seguir para dentro do payload.
            $full = $item.FullName
            if (Test-SamePath -A $full -B $PreferredPath) {
                throw ("BLOCK: recusa apagar a propria fonte preferida: {0}" -f $full)
            }
            # Skills oficiais nao sao editadas por este projeto: a copia e substituida pelo vinculo ao
            # payload, mesmo quando difere. Os arquivos que diferem sao calculados antes da remocao e vao no recibo (differences) depois dela.
            $copyDifferences = @(Get-DirectoryTreeDifferences -Left $full -Right $PreferredPath)
            $action = 'replace-copy'
            $prompt = ("Remover copia e criar vinculo -> {0} ({1} arquivo(s) diferente(s): {2})" -f $PreferredPath, $copyDifferences.Count, (($copyDifferences | Select-Object -First 5) -join ', '))
        }
    }

    # Uma unica confirmacao cobre remocao e criacao: recusar nao deixa a pasta sem vinculo.
    if (-not $PSCmdlet.ShouldProcess($LinkPath, $prompt)) {
        return [ordered]@{
            path = $LinkPath; action = 'skipped'; linkType = ''; target = ''; error = 'ShouldProcess recusou a operacao'
            differences = @($copyDifferences)
        }
    }

    if ($action -eq 'retarget') {
        Remove-Item -LiteralPath $LinkPath -Force -Confirm:$false
    }
    elseif ($action -eq 'replace-copy') {
        Remove-Item -LiteralPath $LinkPath -Recurse -Force -Confirm:$false
    }

    try {
        New-Item -ItemType SymbolicLink -Path $LinkPath -Target $PreferredPath -ErrorAction Stop -Confirm:$false | Out-Null
        $linkTypeUsed = 'SymbolicLink'
    }
    catch {
        New-Item -ItemType Junction -Path $LinkPath -Target $PreferredPath -ErrorAction Stop -Confirm:$false | Out-Null
        $linkTypeUsed = 'Junction'
    }

    return [ordered]@{
        path = $LinkPath; action = $action; linkType = $linkTypeUsed
        target = $PreferredPath; error = ''; differences = @($copyDifferences)
    }
}

function Invoke-Gx4aSetup {
    param(
        [Parameter(Mandatory = $true)][string]$ExePath,
        [string[]]$ArgumentList
    )

    if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
        throw ("BLOCK: SetupPath nao encontrado: {0}" -f $ExePath)
    }
    $full = (Get-Item -LiteralPath $ExePath).FullName
    if (-not $PSCmdlet.ShouldProcess($full, 'Executar GeneXus for Agents setup')) {
        return [ordered]@{ ran = $false; exitCode = $null; path = $full; skipped = $true }
    }

    $args = @()
    if ($null -ne $ArgumentList -and @($ArgumentList).Count -gt 0) {
        $args = @($ArgumentList)
    }

    $p = Start-Process -FilePath $full -ArgumentList $args -Wait -PassThru -NoNewWindow
    return [ordered]@{
        ran = $true
        exitCode = [int]$p.ExitCode
        path = $full
        skipped = $false
    }
}

# --- Main --------------------------------------------------------------------
$profileRoot = Get-ProfileRoot
$gx4aRoot = Get-GeneXus4AgentsRoot
$scriptRoot = $PSScriptRoot
$auditScript = Join-Path $scriptRoot 'Test-XpzSkillsRegistration.ps1'

$setupResult = [ordered]@{ ran = $false; exitCode = $null; path = ''; skipped = $true }
if (-not $RepairOnly) {
    if ([string]::IsNullOrWhiteSpace($SetupPath)) {
        $defaultSetup = Join-Path $gx4aRoot 'payload\gx4a-setup.exe'
        if (Test-Path -LiteralPath $defaultSetup -PathType Leaf) {
            $SetupPath = $defaultSetup
        }
        else {
            throw 'BLOCK: informe -SetupPath ou use -RepairOnly (payload\gx4a-setup.exe nao encontrado).'
        }
    }
    $setupResult = Invoke-Gx4aSetup -ExePath $SetupPath -ArgumentList $SetupArgumentList
    if ([bool]$setupResult.ran -and $null -ne $setupResult.exitCode -and [int]$setupResult.exitCode -ne 0) {
        throw ("BLOCK: setup terminou com exit {0}: {1}" -f $setupResult.exitCode, $setupResult.path)
    }
}

$payloadSkillsRoot = Join-Path $gx4aRoot 'payload\skills'
if (@($Skills).Count -eq 0) {
    $Skills = @(Get-OfficialGxSkillNames -PayloadSkillsRoot $payloadSkillsRoot)
}
else {
    foreach ($s in @($Skills)) {
        if ($s -cnotmatch '^[a-z0-9][a-z0-9-]*$') { throw ("BLOCK: nome de skill invalido: {0}" -f $s) }
    }
}

# Valida todas as skills antes de qualquer remocao: uma skill invalida nao deixa outra ja substituida.
$preferredBySkill = @{}
foreach ($skill in @($Skills)) {
    $preferredBySkill[$skill] = Get-PreferredSkillPath -SkillName $skill
}

$linkResults = [System.Collections.Generic.List[object]]::new()

# Antigravity no Windows: atualiza ~/.gemini/config/skills.json UMA vez antes de limpar .gemini\config\skills.
$antigravityInstalled = Test-XpzToolInstalled -Tool 'Antigravity' -ProfileRoot $profileRoot
$antigravityManifestResult = [ordered]@{
    installed    = $antigravityInstalled
    manifestPath = (Get-AntigravitySkillsManifestPath -ProfileRoot $profileRoot)
    action       = if ($antigravityInstalled) { 'pending' } else { 'skipped-tool-absent' }
    backupPath   = ''
    warnings     = @()
    error        = ''
}

if ($antigravityInstalled) {
    $manifestPath = [string]$antigravityManifestResult.manifestPath
    $manifestWrittenOk = $false
    if ($PSCmdlet.ShouldProcess($manifestPath, ("Registrar payload em {0}" -f $manifestPath))) {
        try {
            $saved = Save-AntigravitySkillsManifest `
                -ProfileRoot $profileRoot `
                -PayloadSkillsRoot $payloadSkillsRoot `
                -IncludeGx4aPayload $true
            $antigravityManifestResult.action = 'updated'
            $antigravityManifestResult.backupPath = [string]$saved.backupPath
            $antigravityManifestResult.warnings = @($saved.warnings)
            $manifestWrittenOk = $true
        }
        catch {
            $antigravityManifestResult.action = 'manifest-write-failed'
            $antigravityManifestResult.error = $_.Exception.Message
            [void]$linkResults.Add([ordered]@{
                path = $manifestPath; action = 'manifest-write-failed'; linkType = ''
                target = $payloadSkillsRoot; error = $_.Exception.Message; skill = 'antigravity-manifest'
            })
        }
    }
    else {
        # Recusa de ShouldProcess / -WhatIf: nao limpar .gemini\config\skills sem gravação confirmada.
        $antigravityManifestResult.action = 'skipped'
    }

    if ($manifestWrittenOk) {
        $manifestAfter = Read-AntigravitySkillsManifest -ProfileRoot $profileRoot
        $geminiSkillsDir = Join-Path $profileRoot '.gemini\config\skills'
        if (Test-Path -LiteralPath $geminiSkillsDir -PathType Container) {
            foreach ($skill in @($Skills)) {
                $geminiItemPath = Join-Path $geminiSkillsDir $skill
                if (-not (Test-Path -LiteralPath $geminiItemPath)) { continue }

                $cov = Test-AntigravityManifestCoversSkill `
                    -Manifest $manifestAfter `
                    -SkillName $skill `
                    -ExpectedParentDir $payloadSkillsRoot
                if (-not [bool]$cov.covered) {
                    [void]$linkResults.Add([ordered]@{
                        path = $geminiItemPath
                        action = 'skipped-not-covered-by-manifest'
                        linkType = ''
                        target = ''
                        error = 'skills.json nao cobre a skill (include_only/exclude/ausencia); limpeza bloqueada'
                        differences = @()
                        skill = $skill
                    })
                    continue
                }

                $item = Get-Item -LiteralPath $geminiItemPath -Force
                $preferred = [string]$preferredBySkill[$skill]
                $copyDiffs = @()
                if (-not $item.LinkType) {
                    if (Test-SamePath -A $item.FullName -B $preferred) {
                        throw ("BLOCK: recusa apagar a propria fonte preferida: {0}" -f $item.FullName)
                    }
                    $copyDiffs = @(Get-DirectoryTreeDifferences -Left $item.FullName -Right $preferred)
                    $prompt = ("Remover copia opaca em .gemini\\config\\skills (coberta via skills.json) ({0} arquivo(s) diferente(s))" -f $copyDiffs.Count)
                    if ($PSCmdlet.ShouldProcess($geminiItemPath, $prompt)) {
                        Remove-Item -LiteralPath $geminiItemPath -Recurse -Force -Confirm:$false
                        [void]$linkResults.Add([ordered]@{
                            path = $geminiItemPath; action = 'removed-opaque-copy'; linkType = 'Directory'
                            target = $preferred; error = ''; differences = @($copyDiffs); skill = $skill
                        })
                    }
                    else {
                        [void]$linkResults.Add([ordered]@{
                            path = $geminiItemPath; action = 'skipped'; linkType = ''; target = ''; error = 'ShouldProcess recusou a operacao'
                            differences = @($copyDiffs); skill = $skill
                        })
                    }
                }
                elseif ($item.LinkType -eq 'Junction' -or $item.LinkType -eq 'SymbolicLink') {
                    $curTarget = Get-LinkTargetPath -Item $item
                    $targetManaged = (-not [string]::IsNullOrWhiteSpace($curTarget)) -and (Test-SamePath -A $curTarget -B $preferred)
                    if (-not $targetManaged) {
                        # Nome de skill oficial com alvo de terceiro (ou alvo ilegivel): preservar.
                        [void]$linkResults.Add([ordered]@{
                            path = $geminiItemPath
                            action = 'skipped-unmanaged-target'
                            linkType = [string]$item.LinkType
                            target = $curTarget
                            error = 'junction/symlink com alvo fora da fonte preferida; limpeza bloqueada'
                            differences = @()
                            skill = $skill
                        })
                    }
                    elseif ($PSCmdlet.ShouldProcess($geminiItemPath, 'Remover vinculo obsoleto/ignorado em .gemini\\config\\skills (coberto via skills.json)')) {
                        $item.Delete()
                        [void]$linkResults.Add([ordered]@{
                            path = $geminiItemPath; action = 'removed-stale-link'; linkType = [string]$item.LinkType
                            target = $curTarget; error = ''; differences = @(); skill = $skill
                        })
                    }
                }
            }
        }
    }
}

foreach ($skill in @($Skills)) {
    $preferred = [string]$preferredBySkill[$skill]
    $destRels = Get-SkillLinkDestinationRels -SkillName $skill -StrategyName $Strategy
    foreach ($rel in $destRels) {
        # So registra em ferramenta instalada, pela mesma regra da auditoria (XpzToolDetectionSupport.ps1).
        $toolRoot = Join-Path $profileRoot (Split-Path -Parent $rel)
        if (-not (Test-XpzSkillRelInstalled -Rel $rel -ProfileRoot $profileRoot)) {
            [void]$linkResults.Add([ordered]@{ path = $toolRoot; action = 'skipped-tool-absent'; linkType = ''; target = ''; error = ''; skill = $skill })
            continue
        }
        $linkPath = Join-Path $profileRoot (Join-Path $rel $skill)
        $one = New-SkillLinkToPreferred -LinkPath $linkPath -PreferredPath $preferred
        $one['skill'] = $skill
        [void]$linkResults.Add($one)
    }
}

$audit = $null
if (-not $SkipAudit) {
    if (-not (Test-Path -LiteralPath $auditScript -PathType Leaf)) {
        throw ("BLOCK: motor de auditoria ausente: {0}" -f $auditScript)
    }
    $json = & $auditScript -Strategy $Strategy -AsJson | Out-String
    $audit = $json | ConvertFrom-Json
}

$failedLinks = @($linkResults | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.error) })
$label = 'GX4A_SETUP_SAFE_OK'
if ($failedLinks.Count -gt 0) {
    $label = 'GX4A_SETUP_SAFE_PARTIAL'
}
if ($null -ne $audit -and [string]$audit.externalOverall -eq 'EXTERNAL_SKILLS_GAPS') {
    $label = 'GX4A_SETUP_SAFE_AUDIT_GAPS'
}

$result = [ordered]@{
    label           = $label
    repairOnly      = [bool]$RepairOnly
    strategy        = $Strategy
    gx4aRoot        = $gx4aRoot
    setup           = $setupResult
    skills          = @($Skills)
    antigravityManifest = $antigravityManifestResult
    links           = @($linkResults)
    failedLinkCount = $failedLinks.Count
    externalOverall = if ($null -ne $audit) { [string]$audit.externalOverall } else { $null }
    note            = 'Se o gx4a-setup rodar fora deste wrapper, as copias opacas podem voltar; use -RepairOnly ou repita o wrapper.'
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 8
    if ($label -ne 'GX4A_SETUP_SAFE_OK') { exit 2 }
    exit 0
}

Write-Output ("LABEL: {0}" -f $label)
Write-Output ("Strategy: {0} | RepairOnly: {1}" -f $Strategy, [bool]$RepairOnly)
if ([bool]$setupResult.ran) {
    Write-Output ("Setup: exit={0} path={1}" -f $setupResult.exitCode, $setupResult.path)
}
elseif ([bool]$setupResult.skipped -and -not $RepairOnly) {
    Write-Output 'Setup: skipped (ShouldProcess)'
}
Write-Output 'Links:'
foreach ($l in $linkResults) {
    Write-Output ("  [{0}] {1,-12} {2} -> {3} ({4})" -f $l.skill, $l.action, $l.path, $l.target, $l.linkType)
    if (-not [string]::IsNullOrWhiteSpace([string]$l.error)) {
        Write-Output ("           error: {0}" -f $l.error)
    }
    # @() em volta: zero diferencas e uma diferenca nao viram $null nem string escalar (StrictMode Latest quebra em .Count).
    $diffList = @(if ($l -is [System.Collections.IDictionary] -and $l.Contains('differences')) { $l['differences'] } else { @() })
    if ($diffList.Count -gt 0) {
        Write-Output ("           copia tem {0} arquivo(s) diferente(s) do payload: {1}" -f $diffList.Count, (($diffList | Select-Object -First 10) -join ', '))
    }
}
if ($null -ne $audit) {
    Write-Output ("Audit externalOverall: {0}" -f $audit.externalOverall)
}
Write-Output $result.note
if ($label -ne 'GX4A_SETUP_SAFE_OK') { exit 2 }
exit 0
