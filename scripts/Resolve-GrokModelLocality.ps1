#requires -Version 7.4

<#
.SYNOPSIS
    Classifica o destino de uma chamada ao Grok CLI (backend grok da xpz-llm-delegate).
.DESCRIPTION
    O Grok CLI (medido 2.0.15) fala com o servico externo do provedor (login cursor.com ou
    XAI_API_KEY); portanto, a localidade e sempre external. A chave canonica usada pelo gate
    e grok/<modelo>, nunca cursor/<modelo> nem xai/<modelo>: o destino operacional e o backend
    grok, e a policy v1 e tudo-ou-nada em grok/*.

    A chave <modelo> mantem o prefixo (destino). O argv do adapter recebe so <modelo> depois do
    strip de grok/ em Invoke-Grok.ps1 (locality != argv), espelhando o Antigravity.

    `auto`, `default` e modelo vazio sao recusados fail-closed: o default implicito do CLI
    (medido: `Default model: default`) furaria a recusa do dispatcher (D2painel).

    Familia: Get-LlmDelegateTargetFamily aplica a tabela do D2map. Slug fora da tabela devolve
    family=$null de proposito (o painel descarta; nao e erro de localidade).

    Saida: objeto JSON de maquina no stdout.
.PARAMETER Model
    Modelo solicitado ao Grok CLI. Obrigatorio: nao ha default, porque o default do CLI e
    justamente o valor recusado pela policy. Aceita `grok/<id>` ou `<id>`.
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)] [string] $Model = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'LlmDelegateTargetFamilySupport.ps1')

$raw = $Model.Trim()
$modelId = $raw
if ($raw -ilike 'grok/*') {
    $modelId = ($raw -split '/', 2)[1].Trim()
}

if ([string]::IsNullOrWhiteSpace($modelId)) {
    throw 'BLOCK: modelo do Grok CLI vazio; informe -Model explicito (nao ha default aceito).'
}
if ($modelId -ieq 'auto' -or $modelId -ieq 'default') {
    throw "BLOCK: modelo '$modelId' recusado para o backend grok; o default implicito do CLI furaria a policy. Informe -Model explicito."
}

$canonicalModel = "grok/$modelId"
$family = Get-LlmDelegateTargetFamily -TargetModelKey $canonicalModel

[pscustomobject]@{
    model          = $Model
    modelId        = $modelId
    provider       = 'grok'
    family         = $family
    baseUrl        = $null
    locality       = 'external'
    canonicalModel = $canonicalModel
    reason         = 'Grok CLI usa servico externo; chave por destino grok/<modelo>'
} | ConvertTo-Json -Compress
