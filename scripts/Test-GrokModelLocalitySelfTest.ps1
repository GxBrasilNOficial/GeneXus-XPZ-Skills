#requires -Version 7.4

<#
.SYNOPSIS
    Self-test do resolvedor Resolve-GrokModelLocality.ps1 e da tabela D2map no ramo grok/.
.DESCRIPTION
    Cobre as seis linhas do D2map (grok-*, composer-*, gpt-*, claude-*, gemini-*, muse-*),
    o drop fail-closed de slug fora da tabela (inclusive os listados por `grok models`),
    a recusa de auto/default/vazio e o strip do prefixo grok/ no argv.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot 'Resolve-GrokModelLocality.ps1'

$passed = 0
$failed = 0

function Assert-Equal($Actual, $Expected, [string]$Message) {
    if ($Actual -eq $Expected) {
        $script:passed++
        Write-Host "[PASS] $Message" -ForegroundColor Green
    } else {
        $script:failed++
        Write-Host "[FAIL] $Message (esperado '$Expected', obtido '$Actual')" -ForegroundColor Red
    }
}

function Assert-Throws([scriptblock]$Block, [string]$Message) {
    try {
        & $Block | Out-Null
        $script:failed++
        Write-Host "[FAIL] $Message (nao lancou)" -ForegroundColor Red
    } catch {
        $script:passed++
        Write-Host "[PASS] $Message" -ForegroundColor Green
    }
}

# D2map: as seis linhas da tabela.
$cases = @(
    @{ Id = 'grok-4.7';      Family = 'xai' },
    @{ Id = 'composer-2.5';  Family = 'anysphere' },
    @{ Id = 'gpt-5.6';       Family = 'openai' },
    @{ Id = 'claude-sonnet-4-6'; Family = 'anthropic' },
    @{ Id = 'gemini-3-flash'; Family = 'google' },
    @{ Id = 'muse-spark-1.3'; Family = 'meta' }
)
foreach ($c in $cases) {
    $r = & $script -Model $c.Id | ConvertFrom-Json
    Assert-Equal $r.provider 'grok' "provider grok para $($c.Id)"
    Assert-Equal $r.canonicalModel "grok/$($c.Id)" "canonicalModel grok/<id> para $($c.Id)"
    Assert-Equal $r.modelId $c.Id "modelId sem prefixo para $($c.Id)"
    Assert-Equal $r.family $c.Family "familia D2map para $($c.Id)"
    Assert-Equal $r.locality 'external' "locality external para $($c.Id)"
}

# Prefixo grok/ aceito e removido do modelId; canonicalModel nao duplica.
$rPref = & $script -Model 'grok/grok-4.7' | ConvertFrom-Json
Assert-Equal $rPref.modelId 'grok-4.7' 'strip de grok/ no modelId'
Assert-Equal $rPref.canonicalModel 'grok/grok-4.7' 'canonicalModel sem duplicar o prefixo'

# Drop fail-closed: prefixos reais do catalogo fora da tabela -> family null (nao 'google').
foreach ($id in @('kimi-k2', 'glm-5', 'deepseek-v4', 'stealth-model')) {
    $r = & $script -Model $id | ConvertFrom-Json
    Assert-Equal $null $r.family "slug fora do D2map dropa ($id)"
    Assert-Equal $r.locality 'external' "slug fora do D2map continua external ($id)"
}

# Recusas fail-closed.
Assert-Throws { & $script -Model '' } 'modelo vazio recusado'
Assert-Throws { & $script -Model 'auto' } 'auto recusado'
Assert-Throws { & $script -Model 'default' } 'default recusado'
Assert-Throws { & $script -Model 'grok/AUTO' } 'auto com prefixo e caixa mista recusado'

Write-Host "Resultado do autoteste: $passed passou, $failed falhou."
if ($failed -gt 0) { exit 1 }
Write-Host 'OK: Test-GrokModelLocalitySelfTest.ps1' -ForegroundColor Cyan
