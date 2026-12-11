#requires -Version 7.4

<#
.SYNOPSIS
    Resolve o Criador do Modelo (familia estrutural de fundacao) para avaliacao do piso de diversidade.
.DESCRIPTION
    Extrai o Criador do Modelo (familia estrutural) do targetModelKey.

    Modelos sob provedores agregadores colapsam no Criador do Modelo:
      - nvidia/<criador>/<modelo> (3 niveis) -> resolve o 2o segmento (<criador>) com normalizacao canonica
        (ex.: deepseek-ai -> deepseek, mistralai -> mistral, qwen -> alibaba, meta-llama/facebook -> meta,
        thudm/glm -> z-ai, minimax/minimaxai -> minimaxai, moonshotai -> moonshot; desconhecido -> 2o segmento as-is).
      - nvidia/<modelo> (2 niveis) -> nemotron-* -> nvidia, llama-* -> meta, fallback -> nvidia.
      - commandcode/<criador>/<modelo> (3 niveis) -> mesma normalizacao do nvidia (+ zai-org -> z-ai);
        commandcode/stealth/* e commandcode/<modelo> (2 niveis) nao contam no piso.
      - antigravity/* (2 niveis) -> antigravity/claude-* -> anthropic, antigravity/gpt-* -> openai,
        antigravity/gemini-* ou modelo padrao -> google.
      - grok/<modelo> (backend CLI Grok) -> tabela por prefixo: grok-* -> xai, composer-* -> anysphere,
        gpt-* -> openai, claude-* -> anthropic, gemini-* -> google, muse-* -> meta. Slug fora da
        tabela (inclusive os listados por `grok models` como kimi-*/glm-*/deepseek-*) -> $null/drop.

    Para agregadores de 2 niveis sem criador no path (ex.: ollama-cloud/*, opencode-go/*), retorna o prefixo
    do provedor (limite conhecido documentado para preservacao dos semaforos de concorrencia do dispatcher).

    Chaves sem barra (ex: 'unknown', 'gpt-5') preservam a própria chave como familia,
    salvo slugs de harness Cursor que mapeiam para o Criador do Modelo (ex.: cursor-grok-* -> xai,
    cursor-composer-* -> anysphere). Criador = quem treinou os pesos, nao o dono societario:
    Composer (Anysphere) e Grok (xAI) sao criadores distintos e somam no piso.

    Test-LlmDelegateFamilyKnown: allowlist versionada de criadores que contam no piso de diversidade.
    Familia derivada fora da lista e unknown para o piso (nao colapsa no helper Get-*).
#>

# Lista normativa inicial (case-insensitive). Ampliar so com decisao humana + docs.
$script:LlmDelegateKnownFamilies = @(
    'openai', 'anthropic', 'google', 'moonshot', 'z-ai', 'deepseek', 'mistral', 'alibaba',
    'meta', 'minimaxai', 'nvidia', 'ollama-cloud', 'opencode-go', 'atlas-cloud',
    'github-copilot', 'microsoft', 'xai', 'anysphere'
)

function Test-LlmDelegateFamilyKnown {
    [CmdletBinding()]
    param(
        [string]$Family
    )
    Set-StrictMode -Version Latest
    if ([string]::IsNullOrWhiteSpace($Family)) { return $false }
    $trim = $Family.Trim()
    foreach ($f in $script:LlmDelegateKnownFamilies) {
        if ($f.Equals($trim, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

# Chave de harness Cursor nas duas grafias: 'cursor/<modelo>' (com barra) e 'cursor-<modelo>'
# (slug sem barra, ex. cursor-grok-*, cursor-composer-*). Esses modelos so existem dentro do
# Cursor: legitimos como titular nativo com Criador conhecido, nunca como alvo de backend CLI
# nem como elo de fallbackChain. Predicado compartilhado pelo escritor (Set-) e pelo leitor
# (Resolve-) da curadoria, para os dois lados nao divergirem.
function Test-LlmDelegateCursorHarnessKey {
    [CmdletBinding()]
    param(
        [string]$TargetModelKey
    )
    Set-StrictMode -Version Latest
    if ([string]::IsNullOrWhiteSpace($TargetModelKey)) { return $false }
    $t = $TargetModelKey.Trim()
    if ($t -notmatch '/') { return $t.StartsWith('cursor-', [System.StringComparison]::OrdinalIgnoreCase) }
    $first = @($t -split '/')[0]
    return $first.Equals('cursor', [System.StringComparison]::OrdinalIgnoreCase)
}

# Harness ao qual a chave pertence, quando a propria chave o identifica ('cursor/grok-4' e
# 'cursor-grok-*' -> 'cursor'). Devolve $null quando a chave nao carrega essa informacao
# (ex.: 'moonshot/kimi-k3-max', que pode ser o nativo de qualquer harness) — por isso o
# enforcing de harness x orquestrador e PARCIAL por natureza, e isso esta declarado no 15.
function Get-LlmDelegateKeyHarness {
    [CmdletBinding()]
    param(
        [string]$TargetModelKey
    )
    Set-StrictMode -Version Latest
    if (Test-LlmDelegateCursorHarnessKey -TargetModelKey $TargetModelKey) { return 'cursor' }
    return $null
}

# Normalizacao canonica do segmento <criador> em agregadores de 3 niveis (nvidia/*, commandcode/*).
# Compartilhada para os ramos nao divergirem. Segmento vazio -> $null; desconhecido -> as-is (minusculo),
# que so conta no piso se estiver em Test-LlmDelegateFamilyKnown.
function ConvertTo-LlmDelegateCanonicalCreator {
    [CmdletBinding()]
    param(
        [string]$CreatorSegment
    )
    Set-StrictMode -Version Latest
    if ([string]::IsNullOrWhiteSpace($CreatorSegment)) { return $null }
    $creatorRaw = $CreatorSegment.Trim().ToLowerInvariant()
    # Os slugs canonicos adotados refletem a convencao oficial do catalogo de modelos
    switch ($creatorRaw) {
        'deepseek-ai' { return 'deepseek' }
        'mistralai'   { return 'mistral' }
        'qwen'        { return 'alibaba' }
        'meta-llama'  { return 'meta' }
        'facebook'    { return 'meta' }
        'thudm'       { return 'z-ai' }
        'glm'         { return 'z-ai' }
        'zai-org'     { return 'z-ai' }
        'minimax'     { return 'minimaxai' }
        'moonshotai'  { return 'moonshot' }
        default       { return $creatorRaw }
    }
}

function Get-LlmDelegateTargetFamily {
    [CmdletBinding()]
    param(
        [string]$TargetModelKey
    )
    Set-StrictMode -Version Latest
    if ([string]::IsNullOrWhiteSpace($TargetModelKey)) { return $null }

    $trimmed = $TargetModelKey.Trim()

    # Slugs nativos do Cursor (harness) sem barra: mapeiam para o Criador dos pesos.
    if ($trimmed -ilike 'cursor-grok-*')     { return 'xai' }
    if ($trimmed -ilike 'cursor-composer-*') { return 'anysphere' }

    if ($trimmed -notmatch '/') { return $trimmed }

    $parts = @($trimmed -split '/')
    $fam = $parts[0].Trim()

    # cursor/grok-* e cursor/composer-* (forma com barra) -> Criador dos pesos
    if ($fam -ieq 'cursor') {
        $modelId = if ($parts.Count -gt 1) { ($parts[1..($parts.Count - 1)] -join '/').Trim() } else { '' }
        if ($modelId -ilike 'grok-*')     { return 'xai' }
        if ($modelId -ilike 'composer-*') { return 'anysphere' }
    }

    if ($fam -ieq 'antigravity') {
        $modelId = if ($parts.Count -gt 1) { ($parts[1..($parts.Count - 1)] -join '/').Trim() } else { '' }
        if ($modelId -ilike 'claude-*') { return 'anthropic' }
        if ($modelId -ilike 'gpt-*')    { return 'openai' }
        return 'google'
    }

    # grok/<modelo>: destino do backend CLI Grok. Criador = quem treinou os pesos, nao o gateway.
    # Slug fora da tabela devolve $null de proposito (drop fail-closed na v1): nunca default
    # 'google'/'xai'. `grok models` lista kimi-*/glm-*/deepseek-*; eles tambem caem aqui, e o SKILL
    # documenta esse drop.
    if ($fam -ieq 'grok') {
        $modelId = if ($parts.Count -gt 1) { ($parts[1..($parts.Count - 1)] -join '/').Trim() } else { '' }
        if ($modelId -ilike 'grok-*')     { return 'xai' }
        if ($modelId -ilike 'composer-*') { return 'anysphere' }
        if ($modelId -ilike 'gpt-*')      { return 'openai' }
        if ($modelId -ilike 'claude-*')   { return 'anthropic' }
        if ($modelId -ilike 'gemini-*')   { return 'google' }
        if ($modelId -ilike 'muse-*')     { return 'meta' }
        return $null
    }

    if ($fam -ieq 'nvidia') {
        if ($parts.Count -ge 3) {
            $creator = ConvertTo-LlmDelegateCanonicalCreator -CreatorSegment $parts[1]
            if ($creator) { return $creator }
            return 'nvidia'
        }
        elseif ($parts.Count -eq 2) {
            $modelId = $parts[1].Trim()
            if ($modelId -ilike 'nemotron-*') { return 'nvidia' }
            if ($modelId -ilike 'llama-*')    { return 'meta' }
            return 'nvidia'
        }
        return 'nvidia'
    }

    # commandcode/<org>/<modelo> (3 niveis, catalogo Command Code via opencode): <org> e o prefixo
    # do id nativo do Command Code, cujo campo 'vendor' confirma o laboratorio (ex.: deepseek,
    # meta, Qwen, MiniMaxAI, moonshotai, zai-org, z-ai). 'stealth' e criador oculto por desenho:
    # resolve as-is e fica fora da allowlist. 2 niveis (sem org no path) -> 'commandcode', que
    # tambem fica fora da allowlist (sem regra para gpt-*/claude-* ate haver evidencia no catalogo).
    if ($fam -ieq 'commandcode') {
        if ($parts.Count -ge 3) {
            $creator = ConvertTo-LlmDelegateCanonicalCreator -CreatorSegment $parts[1]
            if ($creator) { return $creator }
        }
        return 'commandcode'
    }

    return $fam
}
