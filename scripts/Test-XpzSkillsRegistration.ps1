#requires -Version 7.4

<#
.SYNOPSIS
    Auditoria deterministica do registro global das skills XPZ nas ferramentas de
    agente instaladas, mais o freshness do MCP global do Cursor.

.DESCRIPTION
    Mecaniza os passos de inventario, deteccao de instalacao e classificação do
    WORKFLOW de xpz-skills-setup. NÃO cria nem remove vinculos: apenas audita e
    classifica. As ações de resolucao continuam a cargo do agente, após confirmacao
    explicita do usuário.

    Classificação por skill x ferramenta instalada:
      OK                          vinculo valido em diretório nativo da ferramenta
      coberta_por_compatibilidade vinculo valido apenas em diretório lido por compat
      ausente                     nenhum vinculo valido encontrado
      quebrada                    vinculo presente, mas alvo inexistente
      copia_opaca                 pasta real (nao link) onde deveria haver vinculo
      fonte_desatualizada         link valido, mas alvo != fonte preferida atual

    Regras especiais (espelham xpz-skills-setup/SKILL.md):
      - Codex indexa DOIS ambitos USER (.codex/skills e .agents/skills); presenca
        em qualquer um conta como OK.
      - OpenCode exige vinculo nativo (.config/opencode/skills ou .agents/skills);
        não conta compatibilidade com .claude/skills.
      - Cursor: nativo obrigatorio apenas em ~/.cursor/skills; .agents/.claude/.codex
        sao compat e coberta_por_compatibilidade marca REGISTRATION_GAPS.
      - Grok: nativo obrigatorio em ~/.grok/skills (independente do Cursor; ~/.cursor/skills nao conta).
      - Copilot: nativo obrigatorio em ~/.copilot/skills.

    Orfas: vinculos sob um diretório de skills cujo alvo aponta para DENTRO do
    repositório de skills XPZ, mas cujo nome não está mais no inventario da raiz.
    Vinculos para outros repositórios não contam como orfas do repo XPZ.

    Skills oficiais do GeneXus for Agents em externalSkills / externalOverall:
      - Descoberta: subpastas de %LOCALAPPDATA%\Programs\GeneXus\GeneXus4Agents\payload\skills
        com SKILL.md. Fonte unica = o payload (sem From-Zip, desde 2026-12-02).
      - Payload ausente → EXTERNAL_SKILLS_GAPS; o agente orienta a instalar o GeneXus
        for Agents SEM marcar harnesses (a skill de setup ajusta os vinculos depois).
      - Destinos GX: Claude Code, Codex (.agents e .codex), OpenCode, Antigravity,
        Cursor (.cursor), Grok (.grok) e Copilot (.copilot).
      - Copia opaca (Directory) ou link para alvo != preferida → EXTERNAL_SKILLS_GAPS.
      - Marcadores .skill-managed-<skill> (quando existirem) sao
        evidencia corroborante exposta no recibo; nao substituem a classificacao.

    Freshness do MCP do Cursor (Candidato B): compara o server.py instalado com o
    canonico do repositório e valida config.json/registro em mcp.json.

    Agente reviewer-ro GLOBAL do OpenCode (opencodeReviewerRo): checagem estatica do bloco
    agent.reviewer-ro em ~/.config/opencode/opencode.jsonc, com as funcoes do guard da
    xpz-llm-delegate (-GlobalOnly). Labels: REVIEWER_RO_NOT_APPLICABLE (OpenCode nao instalado),
    REVIEWER_RO_OK, REVIEWER_RO_MISSING (nao marca gap; oferta), REVIEWER_RO_STALE (gap; o
    instalador corrige) e REVIEWER_RO_NOT_AUTOFIXABLE (gap; o instalador recusaria o arquivo).
    Nao chama o CLI e nunca imprime o conteudo do arquivo.

.OUTPUTS
    Texto legivel por padrão; objeto JSON com -AsJson. Campos "overall" e os
    "label" são destinados a interpretacao por agente.
#>

[CmdletBinding()]
param(
    [string]$RepoRoot,

    [ValidateSet('compacta', 'expansiva')]
    [string]$Strategy = 'compacta',

    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -Name XpzNativeLong -Namespace Xpz -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll", CharSet = System.Runtime.InteropServices.CharSet.Auto)]
public static extern uint GetLongPathName(string lpszShortPath, System.Text.StringBuilder lpszLongPath, uint cchBuffer);
'@ -ErrorAction SilentlyContinue | Out-Null

function ConvertTo-LongPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $Path }
    try {
        $sb = New-Object System.Text.StringBuilder 1024
        $n = [Xpz.XpzNativeLong]::GetLongPathName($Path, $sb, [uint32]1024)
        if ($n -gt 0 -and $n -lt 1024) { return $sb.ToString() }
    }
    catch { }
    return $Path
}

function Resolve-RepoRoot {
    param([string]$Requested)
    if (-not [string]::IsNullOrWhiteSpace($Requested)) {
        return (Resolve-Path -LiteralPath $Requested).Path
    }
    if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        throw 'BLOCK: nao foi possivel inferir a raiz do repositorio a partir de PSScriptRoot.'
    }
    return (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
}

function Get-ProfileRoot {
    if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
        throw 'BLOCK: USERPROFILE nao definido.'
    }
    return $env:USERPROFILE
}

function Test-UsableCliOnPath {
    param([string]$Name)
    $cmds = Get-Command $Name -ErrorAction SilentlyContinue
    if ($null -eq $cmds) { return $false }
    foreach ($cmd in @($cmds)) {
        if ([string]::IsNullOrWhiteSpace($cmd.Source)) { continue }
        if ($cmd.Source -match '\\WindowsApps\\') { continue }
        if (Test-Path -LiteralPath $cmd.Source -PathType Leaf) {
            try {
                if ((Get-Item -LiteralPath $cmd.Source).Length -gt 0) {
                    return $true
                }
            } catch {}
        }
    }
    return $false
}

function Test-ToolInstalled {
    param([string]$Tool)
    $profileRoot = Get-ProfileRoot
    switch ($Tool) {
        'ClaudeCode' {
            if (Test-UsableCliOnPath -Name 'claude') { return $true }
            if (Test-Path -LiteralPath (Join-Path $profileRoot '.claude\settings.json') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $profileRoot '.claude\CLAUDE.md') -PathType Leaf) { return $true }
            return $false
        }
        'Codex' {
            if (Test-UsableCliOnPath -Name 'codex') { return $true }
            if (Test-Path -LiteralPath (Join-Path $profileRoot '.codex\config.toml') -PathType Leaf) { return $true }
            return $false
        }
        'Cursor' {
            if (Test-UsableCliOnPath -Name 'cursor') { return $true }
            $cursorRoot = Join-Path $profileRoot '.cursor'
            if (-not (Test-Path -LiteralPath $cursorRoot -PathType Container)) { return $false }
            foreach ($name in @('mcp.json', 'skills-cursor', 'rules')) {
                if (Test-Path -LiteralPath (Join-Path $cursorRoot $name)) { return $true }
            }
            return $false
        }
        'OpenCode' {
            if (Test-UsableCliOnPath -Name 'opencode') { return $true }
            $configDir = Join-Path $profileRoot '.config\opencode'
            if (Test-Path -LiteralPath (Join-Path $configDir 'opencode.json') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $configDir 'opencode.jsonc') -PathType Leaf) { return $true }
            return $false
        }
        'Grok' {
            # So ~/.grok: .cursor\skills existe com qualquer Cursor e nao indica Grok instalado.
            if (Test-Path -LiteralPath (Join-Path $profileRoot '.grok') -PathType Container) { return $true }
            return $false
        }
        'Copilot' {
            if (Test-UsableCliOnPath -Name 'copilot') { return $true }
            if (Test-Path -LiteralPath (Join-Path $profileRoot '.copilot') -PathType Container) { return $true }
            return $false
        }
        'Antigravity' {
            if (Test-UsableCliOnPath -Name 'agy') { return $true }
            if (Test-UsableCliOnPath -Name 'antigravity') { return $true }
            $geminiConfigDir = Join-Path $profileRoot '.gemini\config'
            if (Test-Path -LiteralPath (Join-Path $geminiConfigDir 'config.json') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $geminiConfigDir 'AGENTS.md') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $geminiConfigDir 'GEMINI.md') -PathType Leaf) { return $true }
            $geminiDir = Join-Path $profileRoot '.gemini'
            if (Test-Path -LiteralPath (Join-Path $geminiDir 'AGENTS.md') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $geminiDir 'GEMINI.md') -PathType Leaf) { return $true }
            return $false
        }
    }
    return $false
}

function Get-LinkTarget {
    param([System.IO.FileSystemInfo]$Item)
    $target = $Item.Target
    if ($null -eq $target) { return '' }
    $arr = @($target)
    if ($arr.Count -eq 0) { return '' }
    return [string]$arr[0]
}

function Get-EntryInfo {
    param([string]$DirPath, [string]$Name)

    $full = Join-Path $DirPath $Name
    $info = [ordered]@{
        present     = $false
        linkType    = ''
        target      = ''
        targetValid = $false
    }
    if (-not (Test-Path -LiteralPath $full)) { return $info }

    $info.present = $true
    $item = Get-Item -LiteralPath $full -Force
    if ($item.LinkType) {
        $info.linkType = [string]$item.LinkType
        $info.target = Get-LinkTarget -Item $item
        $info.targetValid = (-not [string]::IsNullOrWhiteSpace($info.target)) -and (Test-Path -LiteralPath $info.target)
    }
    else {
        # Pasta/arquivo real (não e link). Conta como presente e valido.
        $info.linkType = 'Directory'
        $info.target = $full
        $info.targetValid = $true
    }
    return $info
}

function Get-SkillToolStatus {
    # Classifica UMA skill em UMA ferramenta, aplicando as mesmas regras nativo/compat
    # do loop interno. Usado para as skills externas gerenciadas (ex.: nexa), que vivem
    # fora do repo XPZ mas são auditadas por nome.
    param(
        [Parameter(Mandatory = $true)][string]$Skill,
        [Parameter(Mandatory = $true)]$ToolDef,
        [Parameter(Mandatory = $true)][string]$ProfileRoot
    )

    $status = 'ausente'; $linkType = ''; $target = ''

    foreach ($rel in $ToolDef.Native) {
        $entry = Get-EntryInfo -DirPath (Join-Path $ProfileRoot $rel) -Name $Skill
        if ($entry.present) {
            if ($entry.targetValid) {
                return [ordered]@{ status = 'OK'; linkType = $entry.linkType; target = $entry.target }
            }
            else {
                $status = 'quebrada'; $linkType = $entry.linkType; $target = $entry.target
            }
        }
    }

    if ($status -eq 'ausente') {
        foreach ($rel in $ToolDef.Compat) {
            $entry = Get-EntryInfo -DirPath (Join-Path $ProfileRoot $rel) -Name $Skill
            if ($entry.present -and $entry.targetValid) {
                return [ordered]@{ status = 'coberta_por_compatibilidade'; linkType = $entry.linkType; target = $entry.target }
            }
        }
    }

    return [ordered]@{ status = $status; linkType = $linkType; target = $target }
}

function Get-GeneXus4AgentsRoot {
    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { return '' }
    return (Join-Path $env:LOCALAPPDATA 'Programs\GeneXus\GeneXus4Agents')
}

function Test-SamePath {
    param([string]$A, [string]$B)
    if ([string]::IsNullOrWhiteSpace($A) -or [string]::IsNullOrWhiteSpace($B)) { return $false }
    try {
        $pa = [System.IO.Path]::GetFullPath($A)
        $pb = [System.IO.Path]::GetFullPath($B)
        return [string]::Equals($pa, $pb, [System.StringComparison]::OrdinalIgnoreCase)
    }
    catch {
        return $false
    }
}

function Get-SkillMdVersion {
    param([string]$SkillDir)
    $skillMd = Join-Path $SkillDir 'SKILL.md'
    if (-not (Test-Path -LiteralPath $skillMd -PathType Leaf)) { return '' }
    $lines = @(Get-Content -LiteralPath $skillMd -TotalCount 40 -ErrorAction SilentlyContinue)
    if ($lines.Count -eq 0) { return '' }
    $inFm = $false
    foreach ($line in $lines) {
        if ($line -eq '---') {
            if (-not $inFm) { $inFm = $true; continue }
            break
        }
        if (-not $inFm) { continue }
        if ($line -match '^\s*version:\s*["'']?([^"''\s]+)["'']?\s*$') {
            return [string]$Matches[1]
        }
    }
    return ''
}

function Get-SkillSourceCandidate {
    param(
        [AllowEmptyString()][string]$SkillDir,
        [Parameter(Mandatory = $true)][string]$Kind
    )
    $info = [ordered]@{
        path           = $SkillDir
        kind           = $Kind
        present        = $false
        version        = ''
        skillMdTimeUtc = $null
    }
    if ([string]::IsNullOrWhiteSpace($SkillDir)) { return $info }
    if (-not (Test-Path -LiteralPath $SkillDir -PathType Container)) { return $info }
    $skillMd = Join-Path $SkillDir 'SKILL.md'
    if (-not (Test-Path -LiteralPath $skillMd -PathType Leaf)) { return $info }
    $info.present = $true
    $info.version = Get-SkillMdVersion -SkillDir $SkillDir
    $info.skillMdTimeUtc = (Get-Item -LiteralPath $skillMd).LastWriteTimeUtc
    return $info
}

function Resolve-GxPayloadSource {
    # Fonte unica de qualquer skill oficial: payload\skills\<nome> do GeneXus for Agents.
    param([Parameter(Mandatory = $true)][string]$SkillName)

    $gx4aRoot = Get-GeneXus4AgentsRoot
    $payloadDir = if ([string]::IsNullOrWhiteSpace($gx4aRoot)) { '' } else { Join-Path $gx4aRoot ('payload\skills\' + $SkillName) }
    $payload = Get-SkillSourceCandidate -SkillDir $payloadDir -Kind 'gx4a-payload'
    return [ordered]@{
        preferredPath    = if ([bool]$payload.present) { [string]$payload.path } else { '' }
        preferredKind    = if ([bool]$payload.present) { 'gx4a-payload' } else { 'missing' }
        preferredVersion = [string]$payload.version
        gx4aRoot         = $gx4aRoot
    }
}

function Get-Gx4aSkillManagedPaths {
    param([Parameter(Mandatory = $true)][string]$SkillName)
    $root = Get-GeneXus4AgentsRoot
    if ([string]::IsNullOrWhiteSpace($root)) { return @() }
    $marker = Join-Path $root ('.skill-managed-' + $SkillName)
    if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) { return @() }
    $paths = [System.Collections.Generic.List[string]]::new()
    foreach ($line in @(Get-Content -LiteralPath $marker -ErrorAction SilentlyContinue)) {
        $t = ([string]$line).Trim()
        if ($t -match '^[A-Za-z]:\\' -or $t -match '^\\\\') {
            [void]$paths.Add($t)
        }
    }
    return @($paths)
}

function Refine-ExternalToolStatus {
    param(
        [Parameter(Mandatory = $true)][string]$Status,
        [string]$LinkType,
        [string]$Target,
        [string]$PreferredPath
    )

    if ($Status -ne 'OK' -and $Status -ne 'coberta_por_compatibilidade') {
        return [ordered]@{ status = $Status; linkType = $LinkType; target = $Target; reason = '' }
    }
    if ([string]::IsNullOrWhiteSpace($PreferredPath)) {
        return [ordered]@{ status = $Status; linkType = $LinkType; target = $Target; reason = '' }
    }
    if ($LinkType -eq 'Directory') {
        return [ordered]@{ status = 'copia_opaca'; linkType = $LinkType; target = $Target; reason = 'directory-not-link' }
    }
    if (-not (Test-SamePath -A $Target -B $PreferredPath)) {
        return [ordered]@{ status = 'fonte_desatualizada'; linkType = $LinkType; target = $Target; reason = 'target-not-preferred' }
    }
    return [ordered]@{ status = $Status; linkType = $LinkType; target = $Target; reason = '' }
}

# --- Setup --------------------------------------------------------------------
$root = Resolve-RepoRoot -Requested $RepoRoot
$profileRoot = Get-ProfileRoot

# Excecoes do inventario: as duas skills de setup sao operadas somente a partir deste
# repositorio (ver AGENTS.md). Seus efeitos valem globalmente, mas elas nao sao vinculadas
# nos harnesses; um vinculo delas num harness aparece como orfao e deve ser removido.
$registryExcluded = @('xpz-skills-setup', 'xpz-mcp-integrations-setup')

# Inventario: subpastas da raiz que contem SKILL.md, sem as excecoes acima
$inventory = @(
    Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') -PathType Leaf } |
        Where-Object { $registryExcluded -cnotcontains $_.Name } |
        ForEach-Object { $_.Name } | Sort-Object
)
$inventorySet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($s in $inventory) { [void]$inventorySet.Add($s) }

# Mapa de diretórios por ferramenta (nativo + compatibilidade)
# Cursor: nativo exigido e so ~/.cursor/skills (compacta e expansiva). .agents/.claude/.codex
# entram como compat — coberta_por_compatibilidade conta como REGISTRATION_GAPS.
# Grok e Copilot (XPZ): so o nativo (.grok\skills e .copilot\skills). .cursor\skills nao conta
# para Grok, porque a leitura desse diretorio por ele nao e garantida.
$toolDefs = @(
    [ordered]@{ Name = 'ClaudeCode'; Native = @('.claude\skills'); Compat = @() },
    [ordered]@{ Name = 'Codex'; Native = @('.codex\skills', '.agents\skills'); Compat = @() },
    [ordered]@{ Name = 'Cursor'; Native = @('.cursor\skills'); Compat = @('.agents\skills', '.claude\skills', '.codex\skills') },
    [ordered]@{ Name = 'OpenCode'; Native = @('.config\opencode\skills', '.agents\skills'); Compat = @() },
    [ordered]@{ Name = 'Antigravity'; Native = @('.gemini\config\skills', '.agents\skills'); Compat = @() },
    [ordered]@{ Name = 'Grok'; Native = @('.grok\skills'); Compat = @() },
    [ordered]@{ Name = 'Copilot'; Native = @('.copilot\skills'); Compat = @() }
)

# Destinos das skills oficiais GX: as mesmas ferramentas da matriz XPZ acima (Grok e Copilot ja estao
# em $toolDefs). Grok Build le .grok, independente do Cursor (.cursor e o nativo do Cursor, nao do Grok).
$gxToolDefs = @($toolDefs)

$toolsReport = @()
$sumOk = 0; $sumMissing = 0; $sumBroken = 0; $sumCompat = 0

foreach ($def in $toolDefs) {
    $installed = Test-ToolInstalled -Tool $def.Name
    $skillsStatus = @()

    if ($installed) {
        foreach ($skill in $inventory) {
            $status = 'ausente'; $linkType = ''; $target = ''

            foreach ($rel in $def.Native) {
                $dir = Join-Path $profileRoot $rel
                $entry = Get-EntryInfo -DirPath $dir -Name $skill
                if ($entry.present) {
                    if ($entry.targetValid) { $status = 'OK'; $linkType = $entry.linkType; $target = $entry.target; break }
                    else { $status = 'quebrada'; $linkType = $entry.linkType; $target = $entry.target }
                }
            }

            if ($status -eq 'ausente') {
                foreach ($rel in $def.Compat) {
                    $dir = Join-Path $profileRoot $rel
                    $entry = Get-EntryInfo -DirPath $dir -Name $skill
                    if ($entry.present -and $entry.targetValid) {
                        $status = 'coberta_por_compatibilidade'; $linkType = $entry.linkType; $target = $entry.target; break
                    }
                }
            }

            switch ($status) {
                'OK' { $sumOk++ }
                'coberta_por_compatibilidade' { $sumCompat++ }
                'quebrada' { $sumBroken++ }
                'ausente' { $sumMissing++ }
            }

            $skillsStatus += [ordered]@{ name = $skill; status = $status; linkType = $linkType; target = $target }
        }
    }

    $toolsReport += [ordered]@{
        name      = $def.Name
        installed = $installed
        native    = @($def.Native | ForEach-Object { Join-Path $profileRoot $_ })
        compat    = @($def.Compat | ForEach-Object { Join-Path $profileRoot $_ })
        skills    = $skillsStatus
    }
}

# Orfas: varrer cada diretório de skills conhecido uma única vez (deduplicado por caminho canonico)
$rootNorm = (ConvertTo-LongPath -Path $root).TrimEnd('\').ToLowerInvariant()
$allDirs = [System.Collections.Generic.List[string]]::new()
$seenCanonical = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($rel in @('.claude\skills', '.codex\skills', '.agents\skills', '.cursor\skills', '.grok\skills', '.copilot\skills', '.config\opencode\skills', '.gemini\config\skills')) {
    $fullDir = Join-Path $profileRoot $rel
    if (Test-Path -LiteralPath $fullDir -PathType Container) {
        $canonical = (Resolve-Path -LiteralPath $fullDir).Path
        $canonLong = (ConvertTo-LongPath -Path $canonical).TrimEnd('\').ToLowerInvariant()
        if (-not $seenCanonical.Contains($canonLong)) {
            [void]$seenCanonical.Add($canonLong)
            [void]$allDirs.Add($fullDir)
        }
    }
}
$orphans = @()
foreach ($dir in $allDirs) {
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { continue }
    foreach ($child in (Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)) {
        if ($inventorySet.Contains($child.Name)) { continue }
        $childItem = Get-Item -LiteralPath $child.FullName -Force -ErrorAction SilentlyContinue
        if ($null -eq $childItem) { continue }
        $tgt = Get-LinkTarget -Item $childItem
        if ([string]::IsNullOrWhiteSpace($tgt)) { continue }
        # Normaliza o alvo para caminho longo (expande short names 8.3) antes de comparar.
        $tgtResolved = (ConvertTo-LongPath -Path $tgt).TrimEnd('\').ToLowerInvariant()
        if ($tgtResolved.StartsWith($rootNorm)) {
            $orphans += [ordered]@{ dir = $dir; name = $child.Name; target = $tgt }
        }
    }
}

# --- Freshness do MCP do Cursor (Candidato B) ---------------------------------
function Get-CursorMcpReport {
    param([string]$ProfileRoot, [string]$RepoRoot)

    $report = [ordered]@{
        label              = 'MCP_NOT_INSTALLED'
        serverHashMatches  = $false
        agentsPath         = ''
        agentsPathValid    = $false
        registeredInMcpJson = $false
    }

    $mcpDir = Join-Path $ProfileRoot '.cursor\xpz-global-instructions-mcp'
    $installedServer = Join-Path $mcpDir 'server.py'
    $configPath = Join-Path $mcpDir 'config.json'
    $mcpJsonPath = Join-Path $ProfileRoot '.cursor\mcp.json'
    $repoServer = Join-Path $RepoRoot 'scripts\cursor-global-instructions-mcp\server.py'

    if (-not (Test-Path -LiteralPath $installedServer -PathType Leaf)) {
        return $report
    }

    # registro em mcp.json
    if (Test-Path -LiteralPath $mcpJsonPath -PathType Leaf) {
        try {
            $mcpJson = Get-Content -LiteralPath $mcpJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($null -ne $mcpJson.mcpServers -and
                $null -ne $mcpJson.mcpServers.PSObject.Properties['xpz-global-instructions']) {
                $report.registeredInMcpJson = $true
            }
        }
        catch { }
    }

    # agentsPath
    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        try {
            $cfg = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($null -ne $cfg.agentsPath -and -not [string]::IsNullOrWhiteSpace([string]$cfg.agentsPath)) {
                $report.agentsPath = [string]$cfg.agentsPath
                $report.agentsPathValid = Test-Path -LiteralPath $report.agentsPath -PathType Leaf
            }
        }
        catch { }
    }

    # hash do server
    if (Test-Path -LiteralPath $repoServer -PathType Leaf) {
        $installedHash = (Get-FileHash -LiteralPath $installedServer).Hash
        $repoHash = (Get-FileHash -LiteralPath $repoServer).Hash
        $report.serverHashMatches = ($installedHash -eq $repoHash)
    }

    if (-not $report.registeredInMcpJson -or -not $report.agentsPathValid) {
        $report.label = 'MCP_CONFIG_INVALID'
    }
    elseif (-not $report.serverHashMatches) {
        $report.label = 'MCP_SERVER_STALE'
    }
    else {
        $report.label = 'MCP_OK'
    }
    return $report
}

$cursorMcp = Get-CursorMcpReport -ProfileRoot $profileRoot -RepoRoot $root

# --- Agente reviewer-ro GLOBAL do OpenCode -------------------------------------
# So leitura e so estatico: le o bloco agent.reviewer-ro do opencode.jsonc global com as funcoes do
# guard da xpz-llm-delegate (-GlobalOnly: independe do cwd, que da raiz deste repositorio cairia no
# project-local). Nao chama o CLI; o allow-set efetivo (`debug agents`) e conferido pelo WORKFLOW com
# Test-OpenCodeReviewerRoInstalledCompatibility.ps1 -ExpectGlobal numa pasta neutra. Nunca imprime o
# conteudo do opencode.jsonc (pode conter chaves de provedor).
. (Join-Path $PSScriptRoot 'OpenCodeReviewerRoGuard.ps1')

function Get-OpenCodeReviewerRoReport {
    param([string]$ProfileRoot, [bool]$OpenCodeInstalled)

    $configDir = Join-Path $ProfileRoot '.config\opencode'
    $jsoncPath = Join-Path $configDir 'opencode.jsonc'
    $report = [ordered]@{
        label               = 'REVIEWER_RO_NOT_APPLICABLE'
        jsoncPath           = $jsoncPath
        jsoncExists         = $false
        opencodeJsonPresent = (Test-Path -LiteralPath (Join-Path $configDir 'opencode.json') -PathType Leaf)
        source              = ''
        detail              = ''
        divergences         = @()
        autoFixable         = $false
        editableDetail      = ''
        installerPath       = (Join-Path $PSScriptRoot 'Install-OpenCodeReviewerRoAgent.ps1')
        diagnosticPath      = (Join-Path $PSScriptRoot 'Test-OpenCodeReviewerRoInstalledCompatibility.ps1')
    }
    if (-not $OpenCodeInstalled) { return $report }

    $report.jsoncExists = Test-Path -LiteralPath $jsoncPath -PathType Leaf
    $raw = ''
    if ($report.jsoncExists) { $raw = Get-Content -LiteralPath $jsoncPath -Raw -Encoding utf8 }
    if ($null -eq $raw) { $raw = '' }

    # Mesma regra de recusa do instalador: o que nao e editavel, o instalador nao corrige.
    $editable = Test-OpenCodeReviewerRoJsoncEditable -Raw $raw
    $report.autoFixable = [bool]$editable.ok
    $report.editableDetail = [string]$editable.detail

    $static = Test-OpenCodeReviewerRoStatic -GlobalOnly -GlobalJsoncPath $jsoncPath
    $report.source = [string]$static.source
    $report.detail = [string]$static.detail
    if ($static.Contains('divergences')) { $report.divergences = @($static.divergences) }

    # Ausente = arquivo inexistente/vazio ou sem agent.reviewer-ro (o leitor devolve $null).
    $absent = $false
    if (-not $report.jsoncExists -or [string]::IsNullOrWhiteSpace($raw)) {
        $absent = $true
    }
    else {
        try { $absent = ($null -eq (Get-OpenCodeReviewerRoPermissionFromJsonc -Path $jsoncPath)) }
        catch { $absent = $false }   # forma antiga `tools:` ou JSONC invalido: presente, nao canonico
    }

    if ($static.ok) { $report.label = 'REVIEWER_RO_OK' }
    elseif (-not $editable.ok) { $report.label = 'REVIEWER_RO_NOT_AUTOFIXABLE' }
    elseif ($absent) { $report.label = 'REVIEWER_RO_MISSING' }
    else { $report.label = 'REVIEWER_RO_STALE' }
    return $report
}

$openCodeInstalled = [bool](@($toolsReport | Where-Object { $_.name -eq 'OpenCode' -and $_.installed }).Count -gt 0)
$opencodeReviewerRo = Get-OpenCodeReviewerRoReport -ProfileRoot $profileRoot -OpenCodeInstalled $openCodeInstalled

# --- Skills oficiais do GeneXus for Agents (payload) --------------------------
# Fonte unica: payload\skills (sem From-Zip). Descoberta = subpastas com SKILL.md.
$gx4aRootAudit = Get-GeneXus4AgentsRoot
$payloadSkillsRootAudit = if ([string]::IsNullOrWhiteSpace($gx4aRootAudit)) { '' } else { Join-Path $gx4aRootAudit 'payload\skills' }
$gx4aPayloadPresent = (-not [string]::IsNullOrWhiteSpace($payloadSkillsRootAudit)) -and (Test-Path -LiteralPath $payloadSkillsRootAudit -PathType Container)
$externalSkillDefs = @()
if ($gx4aPayloadPresent) {
    foreach ($dir in @(Get-ChildItem -LiteralPath $payloadSkillsRootAudit -Directory -ErrorAction SilentlyContinue | Sort-Object Name)) {
        if ([string]$dir.Name -cnotmatch '^[a-z0-9][a-z0-9-]*$') { continue }
        if (-not (Test-Path -LiteralPath (Join-Path $dir.FullName 'SKILL.md') -PathType Leaf)) { continue }
        $externalSkillDefs += [ordered]@{ name = [string]$dir.Name; repo = 'GeneXus4Agents'; officialUrl = ''; kind = 'gx4a-payload' }
    }
}

$externalSkills = @()
# Payload ausente ou sem nenhuma skill com SKILL.md e gap: o agente orienta a instalar o GeneXus for Agents
# sem marcar harnesses (o wrapper de reparo bloqueia no mesmo caso).
$anyExtHasGap = (-not $gx4aPayloadPresent) -or ($externalSkillDefs.Count -eq 0)
foreach ($ext in $externalSkillDefs) {
    $preferred = Resolve-GxPayloadSource -SkillName $ext.name

    $managedPaths = @(Get-Gx4aSkillManagedPaths -SkillName $ext.name)
    $perTool = @()
    $extHasRegistration = $false
    $extHasOpaqueOrStale = $false
    $extHasGap = $false
    $preferredKind = [string]$preferred.preferredKind
    $preferredPath = [string]$preferred.preferredPath

    foreach ($def in $gxToolDefs) {
        $installed = Test-ToolInstalled -Tool $def.Name
        if (-not $installed) {
            $perTool += [ordered]@{
                name = $def.Name; installed = $false; status = 'nao_avaliada'
                linkType = ''; target = ''; reason = ''
            }
            continue
        }
        $cls = Get-SkillToolStatus -Skill $ext.name -ToolDef $def -ProfileRoot $profileRoot
        $refined = Refine-ExternalToolStatus -Status $cls.status -LinkType $cls.linkType -Target $cls.target -PreferredPath $preferredPath
        if ($refined.status -eq 'ausente' -or $refined.status -eq 'quebrada') {
            if ($preferredKind -ne 'missing') { $extHasGap = $true }
            elseif ($refined.status -eq 'quebrada') { $extHasGap = $true }
        }
        if ($refined.status -eq 'copia_opaca' -or $refined.status -eq 'fonte_desatualizada') {
            $extHasOpaqueOrStale = $true
            $extHasGap = $true
        }
        # Cursor exige vinculo nativo em ~/.cursor/skills; compat (.agents/.claude/.codex) e gap.
        if ($refined.status -eq 'coberta_por_compatibilidade' -and $def.Name -eq 'Cursor') {
            $extHasGap = $true
        }
        if ($refined.status -eq 'OK' -or $refined.status -eq 'coberta_por_compatibilidade' -or
            $refined.status -eq 'copia_opaca' -or $refined.status -eq 'fonte_desatualizada') {
            $extHasRegistration = $true
        }
        $perTool += [ordered]@{
            name      = $def.Name
            installed = $true
            status    = $refined.status
            linkType  = $refined.linkType
            target    = $refined.target
            reason    = $refined.reason
        }
    }

    if ($extHasOpaqueOrStale) { $extHasGap = $true }

    $resolveAction = 'none'
    if ($preferredKind -eq 'missing') {
        # Sem fonte preferida: nao inventar origem. Sinaliza bloqueio quando ha
        # registro ou gap que pediria restore (copia_opaca/fonte_desatualizada
        # exigem PreferredPath nao-vazio e nao nascem neste ramo).
        if ($extHasGap -or $extHasRegistration) {
            $resolveAction = 'blocked-no-preferred-source'
        }
    }
    elseif ($extHasOpaqueOrStale -or $extHasGap) {
        $resolveAction = 'replace-with-junction-to-preferred'
    }

    $externalSkills += [ordered]@{
        name             = $ext.name
        repo             = $ext.repo
        kind             = $ext.kind
        preferredPath    = $preferredPath
        preferredKind    = $preferredKind
        preferredVersion = [string]$preferred.preferredVersion
        gx4aManagedPaths = @($managedPaths)
        resolveAction    = $resolveAction
        tools            = $perTool
    }
    if ($extHasGap) { $anyExtHasGap = $true }
}
if ($anyExtHasGap) { $externalOverall = 'EXTERNAL_SKILLS_GAPS' } else { $externalOverall = 'EXTERNAL_SKILLS_OK' }

# --- Veredito -----------------------------------------------------------------
$mcpIsGap = @('MCP_SERVER_STALE', 'MCP_CONFIG_INVALID') -contains $cursorMcp.label
# reviewer-ro global presente e fora do contrato bloqueia os revisores opencode fora do repositorio:
# gap. Ausente (REVIEWER_RO_MISSING) nao e gap (pode ser intencional), mas gera a oferta no WORKFLOW.
$reviewerRoIsGap = @('REVIEWER_RO_STALE', 'REVIEWER_RO_NOT_AUTOFIXABLE') -contains $opencodeReviewerRo.label
# coberta_por_compatibilidade no Cursor (falta ~/.cursor/skills) conta como gap —
# registro nativo em ~/.cursor/skills e obrigatorio quando o Cursor esta instalado.
$hasGaps = ($sumMissing -gt 0) -or ($sumBroken -gt 0) -or ($sumCompat -gt 0) -or (@($orphans).Count -gt 0) -or $mcpIsGap -or $reviewerRoIsGap
if ($hasGaps) { $overall = 'REGISTRATION_GAPS' } else { $overall = 'REGISTRATION_OK' }

$result = [ordered]@{
    overall         = $overall
    externalOverall = $externalOverall
    repoRoot        = $root
    strategy        = $Strategy
    skillsInventory = @($inventory)
    tools           = $toolsReport
    orphans         = @($orphans)
    externalSkills  = @($externalSkills)
    gx4aPayloadPresent = [bool]$gx4aPayloadPresent
    cursorMcp       = $cursorMcp
    opencodeReviewerRo = $opencodeReviewerRo
    summary         = [ordered]@{
        ok              = $sumOk
        coveredByCompat = $sumCompat
        missing         = $sumMissing
        broken          = $sumBroken
        orphans         = @($orphans).Count
        cursorMcp       = $cursorMcp.label
        opencodeReviewerRo = $opencodeReviewerRo.label
        externalOverall = $externalOverall
    }
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 8 | Write-Output
    return
}

# Saida legivel
Write-Output ("OVERALL: {0}" -f $overall)
Write-Output ("Repo: {0}" -f $root)
Write-Output ("Inventario: {0} skills | Estrategia: {1}" -f @($inventory).Count, $Strategy)
Write-Output ''
foreach ($t in $toolsReport) {
    if (-not $t.installed) {
        Write-Output ("[{0}] nao instalada" -f $t.name)
        continue
    }
    Write-Output ("[{0}] instalada" -f $t.name)
    foreach ($s in $t.skills) {
        if ($s.status -ne 'OK') {
            Write-Output ("    {0,-28} {1}" -f $s.name, $s.status)
        }
    }
    $okCount = @($t.skills | Where-Object { $_.status -eq 'OK' }).Count
    Write-Output ("    ({0} OK; demais listadas acima, se houver)" -f $okCount)
}
Write-Output ''
if (@($orphans).Count -gt 0) {
    Write-Output 'Orfas (vinculo para o repo sem skill correspondente):'
    foreach ($o in $orphans) { Write-Output ("    {0}  ->  {1}" -f $o.name, $o.target) }
}
else {
    Write-Output 'Orfas: nenhuma'
}
Write-Output ("MCP Cursor: {0} (server atualizado={1}; registrado={2}; agentsPath valido={3})" -f `
        $cursorMcp.label, $cursorMcp.serverHashMatches, $cursorMcp.registeredInMcpJson, $cursorMcp.agentsPathValid)
Write-Output ("reviewer-ro global (OpenCode): {0} (fonte={1}; corrigivel pelo instalador={2})" -f `
        $opencodeReviewerRo.label, $opencodeReviewerRo.source, $opencodeReviewerRo.autoFixable)
foreach ($d in @($opencodeReviewerRo.divergences)) { Write-Output ("    divergencia: {0}" -f $d) }
Write-Output ''
Write-Output ("Skills externas gerenciadas (payload GeneXus for Agents): {0}" -f $externalOverall)
if (-not $gx4aPayloadPresent) {
    Write-Output 'GX4A payload ausente: instale o GeneXus for Agents SEM marcar harnesses; a skill de setup ajusta os vinculos depois.'
}
elseif ($externalSkillDefs.Count -eq 0) {
    Write-Output 'GX4A payload presente, mas sem nenhuma skill com SKILL.md: reinstale o GeneXus for Agents SEM marcar harnesses; a skill de setup ajusta os vinculos depois.'
}
foreach ($ext in $externalSkills) {
    Write-Output ("  [{0}] preferred={1} ({2} v={3}) | resolve={4}" -f `
            $ext.name, $ext.preferredKind, $ext.preferredPath, $ext.preferredVersion, $ext.resolveAction)
    if (@($ext.gx4aManagedPaths).Count -gt 0) {
        Write-Output ("      gx4a-managed: {0}" -f ((@($ext.gx4aManagedPaths) | Select-Object -First 4) -join '; '))
    }
    foreach ($pt in $ext.tools) {
        if (-not $pt.installed) { continue }
        if ($pt.status -eq 'OK') {
            Write-Output ("      {0,-12} {1}" -f $pt.name, $pt.status)
        }
        else {
            Write-Output ("      {0,-12} {1} {2}" -f $pt.name, $pt.status, $pt.reason)
        }
    }
}
Write-Output ''
Write-Output ("Resumo: OK={0} compat={1} ausentes={2} quebradas={3} orfas={4} | externas={5}" -f `
        $sumOk, $sumCompat, $sumMissing, $sumBroken, @($orphans).Count, $externalOverall)
