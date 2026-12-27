#requires -Version 7.4

<#
.SYNOPSIS
    Self-test das funcoes puras de GrokCliSupport.ps1.
.DESCRIPTION
    Cobre parse de versao, contrato minimo de flags medido no Grok CLI 2.0.15, filtro do
    ruido do shim do Cursor (.promote-lock) e classificacao tipada de erro auth/quota
    (auth vence cota; Detail de auth sanitizado contra o probe do dispatcher).
    Nao executa o Grok CLI real: a descoberta viva e provada pelo canario.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'GrokCliSupport.ps1')

$fail = 0
function Assert-equal {
    param([string]$Label, $Got, $Expected)
    if ([string]$Got -eq [string]$Expected) {
        Write-Host ("PASS  {0}" -f $Label) -ForegroundColor Green
    } else {
        $script:fail++
        Write-Host ("FAIL  {0} -> '{1}' (esperado '{2}')" -f $Label, $Got, $Expected) -ForegroundColor Red
    }
}

Assert-equal 'parse versao' (ConvertFrom-GrokVersionText 'grok 2.0.15 (f5c6f2a85b5a, public 1.0.106) [unified]') ([version]'2.0.15')
Assert-equal 'parse invalido -> null' (ConvertFrom-GrokVersionText 'sem versao') $null

$helpOk = @'
--prompt-file
--permission-mode
--tools
--output-format
--model
--no-subagents
--disable-web-search
--verbatim
'@
Assert-equal 'help com flags exigidas' (Test-GrokHelpSupportsContract $helpOk) $true
Assert-equal 'help incompleto' (Test-GrokHelpSupportsContract '--prompt-file --model') $false
Assert-equal 'help sem --verbatim' (Test-GrokHelpSupportsContract ($helpOk -replace '(?m)^--verbatim\s*$', '')) $false

# Ruido do shim do Cursor: aparece em toda chamada com exit 0 e NAO e erro do CLI.
$shimNoise = @'
Get-Item: C:\Users\x\.grok\bin\.promote-lock: Cannot find path because it does not exist.
    + FullyQualifiedErrorId : PathNotFound
'@
Assert-equal 'ruido do shim -> null' (Get-GrokErrorMessage -StdoutText '' -StderrText $shimNoise) $null
Assert-equal 'ruido do shim nao vira reason' (Get-GrokErrorReason -StdoutText '' -StderrText $shimNoise) $null

Assert-equal 'quota' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: 429 Too Many Requests') 'quota'
Assert-equal 'quota por usage limit' (Get-GrokErrorReason -StdoutText 'usage limit reached' -StderrText '') 'quota'
Assert-equal 'auth' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: not logged in. Please sign in.') 'unauthenticated'
Assert-equal 'auth por api key' (Get-GrokErrorReason -StdoutText 'invalid api key' -StderrText '') 'unauthenticated'
Assert-equal 'auth prompt interativo no stdout' (Get-GrokErrorReason -StdoutText 'Opening authentication page in your browser...' -StderrText '') 'unauthenticated'
Assert-equal 'erro nao classificado' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: something broke') $null

# Caso misto: auth vence cota (paridade Antigravity / SKILL / 09).
$mixedAuthQuota = 'Error: 401 Unauthorized - not logged in. quota exceeded'
Assert-equal 'misto auth+cota -> unauthenticated' (Get-GrokErrorReason -StdoutText '' -StderrText $mixedAuthQuota) 'unauthenticated'
Assert-equal 'misto via -Message' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message $mixedAuthQuota) 'unauthenticated'

$authBlock = Format-GrokTypedErrorBlock -Detail $mixedAuthQuota -Reason 'unauthenticated'
Assert-equal 'BLOCK misto traz marcador auth' ($authBlock -match '\[unauthenticated\]') $true
Assert-equal 'BLOCK misto nao realimenta probe de cota' ($authBlock -notmatch $script:GrokDispatcherQuotaProbePattern) $true

$quotaBlock = Format-GrokTypedErrorBlock -Detail 'Error: 429 Too Many Requests' -Reason 'quota'
Assert-equal 'BLOCK de cota traz marcador' ($quotaBlock -match '\[quota\]') $true

# Cota: vocabulario alinhado ao probe do dispatcher (402/429, Payment Required,
# resource_exhausted, credits/balance/saldo exhausted) e variantes de quota com underscore.
Assert-equal 'quota por 402' (Get-GrokErrorReason -StdoutText '' -StderrText '402 Payment Required') 'quota'
Assert-equal 'quota por Payment Required' (Get-GrokErrorReason -StdoutText 'Payment Required' -StderrText '') 'quota'
Assert-equal 'quota por resource_exhausted' (Get-GrokErrorReason -StdoutText '' -StderrText 'resource_exhausted') 'quota'
Assert-equal 'quota por credits exhausted' (Get-GrokErrorReason -StdoutText '' -StderrText 'credits exhausted for this billing cycle') 'quota'
Assert-equal 'quota por balance exhausted' (Get-GrokErrorReason -StdoutText '' -StderrText 'balance exhausted') 'quota'
Assert-equal 'quota por saldo insuficiente' (Get-GrokErrorReason -StdoutText '' -StderrText 'saldo insuficiente') 'quota'
Assert-equal 'quota por insufficient_quota' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: insufficient_quota') 'quota'
Assert-equal 'quota por quota_exceeded' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: quota_exceeded') 'quota'
Assert-equal 'quota por quotaExceeded via Message' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message 'quotaExceeded') 'quota'

# Negativos: nao transformar ruido em cota. Usar -Message/Error: para atravessar o filtro
# de Get-GrokErrorMessage e exercitar o classificador de fato.
Assert-equal 'quotation nao e quota' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message 'quotation marks') $null
Assert-equal 'quotation com Error nao e quota' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: quotation marks') $null
Assert-equal 'insufficient quotation nao e quota' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message 'insufficient quotation marks') $null
Assert-equal 'insufficient quotation com Error nao e quota' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: insufficient quotation marks') $null
Assert-equal '1402 nao e 402' (Get-GrokErrorReason -StdoutText '' -StderrText 'error 1402') $null
Assert-equal '4020 nao e 402' (Get-GrokErrorReason -StdoutText '' -StderrText 'error 4020') $null
Assert-equal 'retries exhausted nao e cota' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message 'retries exhausted after 3 attempts') $null
Assert-equal 'connection pool exhausted nao e cota' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message 'connection pool exhausted') $null
Assert-equal 'context window exhausted nao e cota' (Get-GrokErrorReason -StdoutText '' -StderrText '' -Message 'context window exhausted') $null

# Paridade de string do probe (copia literal do dispatcher) — NAO usar para classificar cota.
$dispatcherLiteral = '(?i)(^|[^0-9])(402|429)([^0-9]|$)|Payment Required|insufficient coding plan balance|quota(?!tion)|rate limit|resource_exhausted|(?:credits?|balance|saldo)\s+exhausted|too many requests|(?:weekly|hit your) usage limit|limite de uso|sem quota|saldo insuficiente'
Assert-equal 'probe literal do dispatcher' ($script:GrokDispatcherQuotaProbePattern -ceq $dispatcherLiteral) $true

$mixed = @('ruido', 'Get-Item: .promote-lock', 'Error: quota exceeded') -join "`n"
$msg = Get-GrokErrorMessage -StdoutText '' -StderrText $mixed
Assert-equal 'erro acionavel sobrevive ao filtro' ($msg -like '*quota exceeded*') $true

# Truncamento so no detalhe: 8 linhas de 429 + auth na 9a. Classificar sobre o conjunto
# completo (auth vence); Get-GrokErrorMessage continua limitado a 8 linhas.
$quotaThenAuthLines = [System.Collections.Generic.List[string]]::new()
for ($i = 1; $i -le 8; $i++) { [void]$quotaThenAuthLines.Add("Error: 429 Too Many Requests line $i") }
[void]$quotaThenAuthLines.Add('Error: not logged in. Please sign in.')
$quotaThenAuth = ($quotaThenAuthLines -join "`n")
Assert-equal 'auth apos 8 linhas de cota -> unauthenticated' (
    Get-GrokErrorReason -StdoutText '' -StderrText $quotaThenAuth
) 'unauthenticated'
$displayTrunc = Get-GrokErrorMessage -StdoutText '' -StderrText $quotaThenAuth
Assert-equal 'detalhe exibido trunca em 8 linhas' (@($displayTrunc -split "`n").Count) 8
Assert-equal 'detalhe truncado nao inclui a 9a (auth)' ($displayTrunc -notmatch '(?i)logged\s+in') $true

# Fonte .exe ja e o binario real: Get-GrokPreferredExe nao troca.
Assert-equal 'exe real preservado' (Get-GrokPreferredExe -Source 'C:\fake\grok.exe') 'C:\fake\grok.exe'

if ($fail -gt 0) { throw "BLOCK: $fail caso(s) falharam em Test-GrokCliSupportSelfTest.ps1" }
Write-Host 'OK: Test-GrokCliSupportSelfTest.ps1' -ForegroundColor Cyan
