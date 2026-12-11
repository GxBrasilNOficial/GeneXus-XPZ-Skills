#requires -Version 7.4

<#
.SYNOPSIS
    Self-test das funcoes puras de GrokCliSupport.ps1.
.DESCRIPTION
    Cobre parse de versao, contrato minimo de flags medido no Grok CLI 2.0.15, filtro do
    ruido do shim do Cursor (.promote-lock) e classificacao tipada de erro auth/quota.
    Nao executa o Grok CLI real: a descoberta viva e provada pelo canario.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'GrokCliSupport.ps1')

$fail = 0
function Assert-Equal {
    param([string]$Label, $Got, $Expected)
    if ([string]$Got -eq [string]$Expected) {
        Write-Host ("PASS  {0}" -f $Label) -ForegroundColor Green
    } else {
        $script:fail++
        Write-Host ("FAIL  {0} -> '{1}' (esperado '{2}')" -f $Label, $Got, $Expected) -ForegroundColor Red
    }
}

Assert-Equal 'parse versao' (ConvertFrom-GrokVersionText 'grok 2.0.15 (f5c6f2a85b5a, public 1.0.106) [unified]') ([version]'2.0.15')
Assert-Equal 'parse invalido -> null' (ConvertFrom-GrokVersionText 'sem versao') $null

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
Assert-Equal 'help com flags exigidas' (Test-GrokHelpSupportsContract $helpOk) $true
Assert-Equal 'help incompleto' (Test-GrokHelpSupportsContract '--prompt-file --model') $false
Assert-Equal 'help sem --verbatim' (Test-GrokHelpSupportsContract ($helpOk -replace '(?m)^--verbatim\s*$', '')) $false

# Ruido do shim do Cursor: aparece em toda chamada com exit 0 e NAO e erro do CLI.
$shimNoise = @'
Get-Item: C:\Users\x\.grok\bin\.promote-lock: Cannot find path because it does not exist.
    + FullyQualifiedErrorId : PathNotFound
'@
Assert-Equal 'ruido do shim -> null' (Get-GrokErrorMessage -StdoutText '' -StderrText $shimNoise) $null
Assert-Equal 'ruido do shim nao vira reason' (Get-GrokErrorReason -StdoutText '' -StderrText $shimNoise) $null

Assert-Equal 'quota' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: 429 Too Many Requests') 'quota'
Assert-Equal 'quota por usage limit' (Get-GrokErrorReason -StdoutText 'usage limit reached' -StderrText '') 'quota'
Assert-Equal 'auth' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: not logged in. Please sign in.') 'unauthenticated'
Assert-Equal 'auth por api key' (Get-GrokErrorReason -StdoutText 'invalid api key' -StderrText '') 'unauthenticated'
Assert-Equal 'auth prompt interativo no stdout' (Get-GrokErrorReason -StdoutText 'Opening authentication page in your browser...' -StderrText '') 'unauthenticated'
Assert-Equal 'erro nao classificado' (Get-GrokErrorReason -StdoutText '' -StderrText 'Error: something broke') $null

$mixed = @('ruido', 'Get-Item: .promote-lock', 'Error: quota exceeded') -join "`n"
$msg = Get-GrokErrorMessage -StdoutText '' -StderrText $mixed
Assert-Equal 'erro acionavel sobrevive ao filtro' ($msg -like '*quota exceeded*') $true

# Fonte .exe ja e o binario real: Get-GrokPreferredExe nao troca.
Assert-Equal 'exe real preservado' (Get-GrokPreferredExe -Source 'C:\fake\grok.exe') 'C:\fake\grok.exe'

if ($fail -gt 0) { throw "BLOCK: $fail caso(s) falharam em Test-GrokCliSupportSelfTest.ps1" }
Write-Host 'OK: Test-GrokCliSupportSelfTest.ps1' -ForegroundColor Cyan
