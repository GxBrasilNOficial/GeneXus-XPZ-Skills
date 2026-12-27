#requires -Version 7.4

<#
.SYNOPSIS
    Autoteste do modulo AntigravityCliSupport.ps1 e prova comportamental de Invoke-Antigravity.ps1.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'AntigravityCliSupport.ps1')

$passed = 0
$failed = 0

function Assert-True([bool]$Condition, [string]$Message) {
    if ($Condition) {
        $script:passed++
        Write-Host "[PASS] $Message" -ForegroundColor Green
    } else {
        $script:failed++
        Write-Host "[FAIL] $Message" -ForegroundColor Red
    }
}

# 1. Test-AntigravityHelpSupportsContract
$helpValid = "Usage of agy: -p Run a prompt --mode Set agent mode"
Assert-True (Test-AntigravityHelpSupportsContract -HelpText $helpValid) "Reconhece help com -p e --mode"

$helpSubstringOnly = "Usage of agy: --project Add project --prompt-interactive Run prompt"
Assert-True (-not (Test-AntigravityHelpSupportsContract -HelpText $helpSubstringOnly)) "Rejeita help com -p apenas como substring em --project"

# 2. Get-AntigravityErrorMessage
$errText = Get-AntigravityErrorMessage -StdoutText "" -StderrText "Error 429: rate limit exceeded for resource"
Assert-True ($errText -like "*429*") "Extrai mensagem de erro de cota/rate limit"

# 2b. Formas flexionadas de auth. `\bauth\b` isolado NAO casa "authentication"/"authenticating" —
# as palavras exatas das duas falhas reais medidas em 2026-08-06 no CLI irmao (Gemini). Aqui o
# custo do falso negativo continua alto: texto de auth deve virar unauthenticated, nunca parecer (caso 8).
$authPrompt = Get-AntigravityErrorMessage -StdoutText "Opening authentication page in your browser. Do you want to continue? [Y/n]:" -StderrText ""
Assert-True ($null -ne $authPrompt) "Reconhece prompt interativo de autenticacao no stdout"
$authErr = Get-AntigravityErrorMessage -StdoutText "" -StderrText "Error authenticating: IneligibleTierError: client no longer supported"
Assert-True ($null -ne $authErr) "Reconhece erro de autenticacao no stderr"
$semRuido = Get-AntigravityErrorMessage -StdoutText "Loaded cached credentials" -StderrText ""
Assert-True ($null -eq $semRuido) "NAO trata 'Loaded cached credentials' (linha informativa de execucao normal) como erro"

# 3. Quota failure pattern (support — diferente do dispatcher por eixo; nao afirmar paridade/ordem total)
Assert-True ("quota exceeded" -match $quotaFailurePattern) "Regex de cota reconhece 'quota exceeded'"
Assert-True ("Individual Quota Reached" -match $quotaFailurePattern) "Regex de cota reconhece caixa mista 'Individual Quota Reached'"
Assert-True ("429 Too Many Requests" -match $quotaFailurePattern) "Regex de cota reconhece 429 / Too Many Requests"
Assert-True ("Payment Required" -match $quotaFailurePattern) "Regex de cota reconhece Payment Required"
Assert-True ("insufficient coding plan balance" -match $quotaFailurePattern) "Regex de cota reconhece insufficient coding plan balance"
Assert-True ("You've hit your usage limit" -match $quotaFailurePattern) "Regex de cota reconhece hit your usage limit"
Assert-True ("weekly usage limit" -match $quotaFailurePattern) "Regex de cota reconhece weekly usage limit"
Assert-True ("limite de uso" -match $quotaFailurePattern) "Regex de cota reconhece limite de uso"
Assert-True ("sem quota" -match $quotaFailurePattern) "Regex de cota reconhece sem quota"
Assert-True ("saldo insuficiente" -match $quotaFailurePattern) "Regex de cota reconhece saldo insuficiente"
Assert-True ("HTTP 402" -match $quotaFailurePattern) "Regex de cota reconhece 402 com word-boundary"
Assert-True ("resource_exhausted" -match $quotaFailurePattern) "Regex de cota reconhece resource_exhausted"
Assert-True ("credits exhausted for this billing cycle" -match $quotaFailurePattern) "Regex de cota reconhece 'credits exhausted'"

# Casos NEGATIVOS: `exhausted` solto e falsos positivos de fronteira numerica/palavra.
Assert-True (-not ("retries exhausted after 3 attempts" -match $quotaFailurePattern)) "NAO trata 'retries exhausted' (rede) como cota"
Assert-True (-not ("connection pool exhausted" -match $quotaFailurePattern)) "NAO trata 'connection pool exhausted' como cota"
Assert-True (-not ("context window exhausted" -match $quotaFailurePattern)) "NAO trata 'context window exhausted' como cota"
Assert-True (-not ("quotation marks" -match $quotaFailurePattern)) "NAO trata 'quotation' como cota"
Assert-True (-not ("error 14029" -match $quotaFailurePattern)) "NAO trata 14029 como 429"
Assert-True (-not ("error 1402" -match $quotaFailurePattern)) "NAO trata 1402 como 402"
Assert-True (-not ("error 4020" -match $quotaFailurePattern)) "NAO trata 4020 como 402"

# Paridade de string do probe (copia literal do dispatcher) — NAO usar para classificar cota.
$dispatcherLiteral = '(?i)(^|[^0-9])(402|429)([^0-9]|$)|Payment Required|insufficient coding plan balance|quota(?!tion)|rate limit|resource_exhausted|(?:credits?|balance|saldo)\s+exhausted|too many requests|(?:weekly|hit your) usage limit|limite de uso|sem quota|saldo insuficiente'
Assert-True ($DispatcherQuotaProbePattern -ceq $dispatcherLiteral) "DispatcherQuotaProbePattern e copia literal do dispatcher"

# Resolve tipado: auth vence cota; Detail de quota vem do raw; extrator nao e o corpo.
$q1 = Resolve-AntigravityPublicReviewFailureReason -Raw "prefix`nIndividual quota reached for model X`nsuffix"
Assert-True ($q1.Reason -eq 'quota' -and $q1.Detail -match 'quota' -and $q1.Detail.Length -le 400) "Resolve classifica Individual quota reached como quota com Detail curto"
$authWins = Resolve-AntigravityPublicReviewFailureReason -Raw "quota exceeded and also unauthorized token" -ErrorField "Error authenticating: unauthorized"
Assert-True ($authWins.Reason -eq 'unauthenticated') "Resolve: auth no ErrorField vence cota no raw"
Assert-True ($authWins.Detail -notmatch $DispatcherQuotaProbePattern) "Detail de auth sanitizado nao casa probe do dispatcher"
$authFromRaw = Resolve-AntigravityPublicReviewFailureReason -Raw "Opening authentication page in your browser" -ErrorField "generic failure"
Assert-True ($authFromRaw.Reason -eq 'unauthenticated') "ErrorField generico nao esconde auth no raw"
$objErr = Normalize-AntigravityErrorField -ErrorField ([pscustomobject]@{ message = 'Opening authentication page' })
Assert-True ($objErr -eq 'Opening authentication page') "Normalize-AntigravityErrorField le .message de objeto"
$retries = Resolve-AntigravityPublicReviewFailureReason -Raw "retries exhausted after 3 attempts"
Assert-True ($null -eq $retries) "Resolve NAO classifica retries exhausted como quota"


# 4. Resolve-AntigravityExe — sonda opcional do binario real (maquina sem agy NAO falha a suite;
#    a prova fail-closed do contrato e dos adapters esta nos casos 5-7 com fake-exe).
try {
    $exe = Resolve-AntigravityExe
    Assert-True (Test-Path -LiteralPath $exe -PathType Leaf) "Resolve executavel agy.exe no sistema ($exe)"
} catch {
    Write-Host "[SKIP] Resolve-AntigravityExe (agy nao instalado nesta maquina): $($_.Exception.Message)" -ForegroundColor Yellow
}

# 5. Prova Comportamental: Injeção de fake-exe (JSON) via -AntigravityExe para Invoke-Antigravity.ps1
$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ('agy-fake-test-' + [System.Guid]::NewGuid().ToString('N'))
[void][System.IO.Directory]::CreateDirectory($tempDir)

try {
    $fakePs1 = Join-Path $tempDir 'fake-agy-reader.ps1'
    @'
param()
if ($args -contains '--version') { 'agy 1.6.4'; exit 0 }
if ($args -contains '--help') {
    "Usage of agy: -p Run a prompt --mode Set agent mode --output-format json"
    exit 0
}
$promptIdx = [array]::IndexOf($args, '-p')
$promptVal = if ($promptIdx -ge 0 -and $promptIdx + 1 -lt $args.Count) { $args[$promptIdx + 1] } else { '' }
$resp = @{
    status = "SUCCESS"
    response = "FAKE_AGY_RESPONSE: $promptVal"
} | ConvertTo-Json -Compress
Write-Output $resp
exit 0
'@ | Set-Content -LiteralPath $fakePs1 -Encoding utf8

    $fakeCmd = Join-Path $tempDir 'fake-agy.cmd'
    @'
@echo off
pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0fake-agy-reader.ps1" %*
'@ | Set-Content -LiteralPath $fakeCmd -Encoding ascii

    $invokeScript = Join-Path $PSScriptRoot 'Invoke-Antigravity.ps1'
    $promptFile = Join-Path $tempDir 'prompt.txt'
    Set-Content -LiteralPath $promptFile -Value 'Teste de prompt via MessagePath' -Encoding utf8

    $output = & $invokeScript -AntigravityExe $fakeCmd -MessagePath $promptFile -Model 'gemini-3.6-flash-high' -Mode plan
    Assert-True ($output -like 'FAKE_AGY_RESPONSE: *Teste de prompt via MessagePath') "Invoke-Antigravity.ps1 via fake-exe parseou JSON e retornou resposta (.response)"

    # 6. Prova Comportamental: Injeção de fake-exe que retorna TEXTO PURO (não-JSON) para validar rejeição fail-closed como invalidOutput
    $fakeRawPs1 = Join-Path $tempDir 'fake-agy-raw.ps1'
    @'
param()
if ($args -contains '--version') { 'agy 1.6.4'; exit 0 }
if ($args -contains '--help') {
    "Usage of agy: -p Run a prompt --mode Set agent mode"
    exit 0
}
Write-Output "RESPOSTA_EM_TEXTO_BRUTO_SEM_JSON"
exit 0
'@ | Set-Content -LiteralPath $fakeRawPs1 -Encoding utf8

    $fakeRawCmd = Join-Path $tempDir 'fake-agy-raw.cmd'
    @'
@echo off
pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0fake-agy-raw.ps1" %*
'@ | Set-Content -LiteralPath $fakeRawCmd -Encoding ascii

    $rawBlocked = $false
    try { $null = & $invokeScript -AntigravityExe $fakeRawCmd -Message 'Teste texto puro' -Model 'gemini-3.6-flash-high' -Mode plan }
    catch { $rawBlocked = ($_.Exception.Message -match 'reason=invalidOutput') }
    Assert-True $rawBlocked "public-review rejeita texto puro sem envelope JSON com invalidOutput"

    # 7. Prova Comportamental: Injeção de fake-exe que retorna JSON com status != SUCCESS (N5 fix validation)
    $fakeErrPs1 = Join-Path $tempDir 'fake-agy-err.ps1'
    @'
param()
if ($args -contains '--version') { 'agy 1.6.4'; exit 0 }
if ($args -contains '--help') {
    "Usage of agy: -p Run a prompt --mode Set agent mode"
    exit 0
}
@{
    status = "ERROR"
    response = "nao deveria ser usado"
} | ConvertTo-Json -Compress
exit 0
'@ | Set-Content -LiteralPath $fakeErrPs1 -Encoding utf8

    $fakeErrCmd = Join-Path $tempDir 'fake-agy-err.cmd'
    @'
@echo off
pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0fake-agy-err.ps1" %*
'@ | Set-Content -LiteralPath $fakeErrCmd -Encoding ascii

    $n5ErrorCaught = $false
    try {
        $null = & $invokeScript -AntigravityExe $fakeErrCmd -Message 'Teste status ERROR' -Model 'gemini-3.6-flash-high' -Mode plan
    } catch {
        if ($_.Exception.Message -match 'reason=processFailure' -and $_.Exception.Message -like "*status 'ERROR'*") {
            $n5ErrorCaught = $true
        }
    }
    Assert-True $n5ErrorCaught "Invoke-Antigravity.ps1 lanca excecao BLOCK com status ERROR sem engolir pelo catch"

    # 8. Prova Comportamental: REJEIÇÃO DE TEXTO NÃO-JSON E CLASSIFICAÇÃO DE ERRO DE AUTENTICAÇÃO.
    # Reproduz o estado medido em 2026-08-06 no Gemini CLI (mesma familia, sem credencial em cache):
    # prompt interativo de login no STDOUT e exit 0. Sem o guard, esse texto era devolvido como
    # PARECER do modelo e, como `responded` no dispatcher e mecanico (texto nao-vazio basta), a
    # falha de auth entrava no recibo do painel como revisor que RESPONDEU. O caso 6 acima prova
    # que texto não-JSON genérico vira invalidOutput; este caso distingue auth como unauthenticated.
    $fakeAuthPs1 = Join-Path $tempDir 'fake-agy-auth.ps1'
    @'
param()
if ($args -contains '--version') { 'agy 1.6.4'; exit 0 }
if ($args -contains '--help') {
    "Usage of agy: -p Run a prompt --mode Set agent mode"
    exit 0
}
Write-Output "Opening authentication page in your browser. Do you want to continue? [Y/n]:"
exit 0
'@ | Set-Content -LiteralPath $fakeAuthPs1 -Encoding utf8

    $fakeAuthCmd = Join-Path $tempDir 'fake-agy-auth.cmd'
    @'
@echo off
pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0fake-agy-auth.ps1" %*
'@ | Set-Content -LiteralPath $fakeAuthCmd -Encoding ascii

    $authBlockCaught = $false
    $authReturned = $null
    try {
        $authReturned = & $invokeScript -AntigravityExe $fakeAuthCmd -Message 'ping' -Model 'gemini-3.6-flash-high' -Mode plan
    } catch {
        if ($_.Exception.Message -match 'reason=unauthenticated') { $authBlockCaught = $true }
    }
    Assert-True $authBlockCaught "Stdout de auth com exit 0 deve virar BLOCK unauthenticated, nao parecer"
    Assert-True ([string]::IsNullOrEmpty([string]$authReturned)) "Stdout de auth nao pode ser devolvido como resposta do modelo"

    # --- Get-AntigravityCliVersion: os tres ramos ---
    # A versao virou dependencia dura do recibo public-review, e falha aqui derruba o
    # backend inteiro (cliMissing -> unavailable). Os fake-exes do self-test do perfil
    # sempre devolvem 'agy 1.6.4', entao os ramos de erro nao tinham cobertura alguma.
    $fakeVerOk = Join-Path $tempDir 'fake-agy-ver-ok.cmd'
    "@echo off`r`necho agy 1.6.4" | Set-Content -LiteralPath $fakeVerOk -Encoding ascii
    Assert-True ((Get-AntigravityCliVersion -AntigravityExe $fakeVerOk) -eq '1.6.4') "Get-AntigravityCliVersion extrai a versao de 'agy 1.6.4'"

    $fakeVerEmpty = Join-Path $tempDir 'fake-agy-ver-empty.cmd'
    "@echo off`r`nexit /b 0" | Set-Content -LiteralPath $fakeVerEmpty -Encoding ascii
    $verEmptyBlocked = $false
    try { [void](Get-AntigravityCliVersion -AntigravityExe $fakeVerEmpty) } catch { $verEmptyBlocked = ($_.Exception.Message -match 'retornou vazio') }
    Assert-True $verEmptyBlocked "Get-AntigravityCliVersion bloqueia saida vazia de --version"

    $fakeVerJunk = Join-Path $tempDir 'fake-agy-ver-junk.cmd'
    "@echo off`r`necho garbage" | Set-Content -LiteralPath $fakeVerJunk -Encoding ascii
    $verJunkBlocked = $false
    try { [void](Get-AntigravityCliVersion -AntigravityExe $fakeVerJunk) } catch { $verJunkBlocked = ($_.Exception.Message -match 'nao reconhecida') }
    Assert-True $verJunkBlocked "Get-AntigravityCliVersion bloqueia saida que nao casa versao"

    # --- Test-AntigravityAuthenticationFailure: positivo e negativo ---
    # O negativo trava a regressao de classificar linha informativa de execucao normal
    # como falha de autenticacao.
    Assert-True (Test-AntigravityAuthenticationFailure -Text 'Error authenticating: token expired') "Detector de auth casa mensagem de autenticacao"
    Assert-True (-not (Test-AntigravityAuthenticationFailure -Text 'Loaded cached credentials')) "Detector de auth NAO casa linha informativa de credencial em cache"

} finally {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "Resultado do autoteste: $passed passou, $failed falhou."
if ($failed -gt 0) { exit 1 }
Write-Host "OK: Test-AntigravityCliSupportSelfTest.ps1"
