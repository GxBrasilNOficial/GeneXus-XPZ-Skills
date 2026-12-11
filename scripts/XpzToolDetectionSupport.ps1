# Deteccao unica de "ferramenta instalada" usada pela auditoria (Test-XpzSkillsRegistration.ps1)
# e pelo reparo de skills oficiais (Invoke-GeneXusForAgentsSetupSafe.ps1).
# Este arquivo so define funcoes. Mudar a regra aqui muda os dois motores ao mesmo tempo.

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

# Instalada = CLI resolvel no PATH, ou marcador de configuracao da ferramenta (ver xpz-skills-setup/SKILL.md, DETECCAO DE INSTALACAO).
function Test-XpzToolInstalled {
    param(
        [Parameter(Mandatory = $true)][string]$Tool,
        [Parameter(Mandatory = $true)][string]$ProfileRoot
    )
    switch ($Tool) {
        'ClaudeCode' {
            if (Test-UsableCliOnPath -Name 'claude') { return $true }
            if (Test-Path -LiteralPath (Join-Path $ProfileRoot '.claude\settings.json') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $ProfileRoot '.claude\CLAUDE.md') -PathType Leaf) { return $true }
            return $false
        }
        'Codex' {
            if (Test-UsableCliOnPath -Name 'codex') { return $true }
            if (Test-Path -LiteralPath (Join-Path $ProfileRoot '.codex\config.toml') -PathType Leaf) { return $true }
            return $false
        }
        'Cursor' {
            if (Test-UsableCliOnPath -Name 'cursor') { return $true }
            $cursorRoot = Join-Path $ProfileRoot '.cursor'
            if (-not (Test-Path -LiteralPath $cursorRoot -PathType Container)) { return $false }
            foreach ($name in @('mcp.json', 'skills-cursor', 'rules')) {
                if (Test-Path -LiteralPath (Join-Path $cursorRoot $name)) { return $true }
            }
            return $false
        }
        'OpenCode' {
            if (Test-UsableCliOnPath -Name 'opencode') { return $true }
            $configDir = Join-Path $ProfileRoot '.config\opencode'
            if (Test-Path -LiteralPath (Join-Path $configDir 'opencode.json') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $configDir 'opencode.jsonc') -PathType Leaf) { return $true }
            return $false
        }
        'Grok' {
            # So ~/.grok: .cursor\skills existe com qualquer Cursor e nao indica Grok instalado.
            if (Test-Path -LiteralPath (Join-Path $ProfileRoot '.grok') -PathType Container) { return $true }
            return $false
        }
        'Copilot' {
            if (Test-UsableCliOnPath -Name 'copilot') { return $true }
            if (Test-Path -LiteralPath (Join-Path $ProfileRoot '.copilot') -PathType Container) { return $true }
            return $false
        }
        'Antigravity' {
            if (Test-UsableCliOnPath -Name 'agy') { return $true }
            if (Test-UsableCliOnPath -Name 'antigravity') { return $true }
            $geminiConfigDir = Join-Path $ProfileRoot '.gemini\config'
            if (Test-Path -LiteralPath (Join-Path $geminiConfigDir 'config.json') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $geminiConfigDir 'AGENTS.md') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $geminiConfigDir 'GEMINI.md') -PathType Leaf) { return $true }
            $geminiDir = Join-Path $ProfileRoot '.gemini'
            if (Test-Path -LiteralPath (Join-Path $geminiDir 'AGENTS.md') -PathType Leaf) { return $true }
            if (Test-Path -LiteralPath (Join-Path $geminiDir 'GEMINI.md') -PathType Leaf) { return $true }
            return $false
        }
    }
    return $false
}

# Ferramenta dona de um destino de skills, pela pasta raiz (pai de skills). $null se nao mapeado.
# .agents nao entra aqui: e destino compartilhado (ver Test-XpzSkillRelInstalled).
function Get-XpzToolForSkillRel {
    param([Parameter(Mandatory = $true)][string]$Rel)
    $root = Split-Path -Parent $Rel
    switch -Regex ($root) {
        '^\.claude$'           { return 'ClaudeCode' }
        '^\.codex$'            { return 'Codex' }
        '^\.config\\opencode$' { return 'OpenCode' }
        '^\.gemini\\config$'   { return 'Antigravity' }
        '^\.cursor$'           { return 'Cursor' }
        '^\.grok$'             { return 'Grok' }
        '^\.copilot$'          { return 'Copilot' }
        default                { return $null }
    }
}

# Destino instalado: .agents e lido por Codex e OpenCode (xpz-skills-setup/SKILL.md, matriz de destinos);
# Antigravity no Windows ignora Junction em .agents e usa ~/.gemini/config/skills.json.
# Os demais destinos seguem a ferramenta dona.
function Test-XpzSkillRelInstalled {
    param(
        [Parameter(Mandatory = $true)][string]$Rel,
        [Parameter(Mandatory = $true)][string]$ProfileRoot
    )
    if ((Split-Path -Parent $Rel) -eq '.agents') {
        foreach ($tool in @('Codex', 'OpenCode')) {
            if (Test-XpzToolInstalled -Tool $tool -ProfileRoot $ProfileRoot) { return $true }
        }
        return $false
    }
    $owner = Get-XpzToolForSkillRel -Rel $Rel
    if ($null -eq $owner) { return $false }
    return (Test-XpzToolInstalled -Tool $owner -ProfileRoot $ProfileRoot)
}