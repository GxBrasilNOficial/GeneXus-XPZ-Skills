#requires -Version 7.4

<#
.SYNOPSIS
    Self-test comportamental do adapter Invoke-Grok.ps1 contra um fake-exe.
.DESCRIPTION
    Prova, sem chamar o provedor: cwd efetivo = scratch (nao o repo), argv fixo de contencao,
    modelo sem o prefixo grok/, prompt-file UTF-8 sem BOM, limpeza do scratch, recusa de
    auto/default, erro tipado do envelope JSON e ruido do shim do Cursor (exit 0) que NAO
    deve virar falha.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot 'Invoke-Grok.ps1'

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

function Assert-True([bool]$Condition, [string]$Message) {
    if ($Condition) {
        $script:passed++
        Write-Host "[PASS] $Message" -ForegroundColor Green
    } else {
        $script:failed++
        Write-Host "[FAIL] $Message" -ForegroundColor Red
    }
}

function Assert-ThrowsMatch([scriptblock]$Block, [string]$Pattern, [string]$Message) {
    try {
        & $Block | Out-Null
        $script:failed++
        Write-Host "[FAIL] $Message (nao lancou)" -ForegroundColor Red
    } catch {
        $msg = $_.Exception.Message
        if ($msg -match $Pattern) {
            $script:passed++
            Write-Host "[PASS] $Message" -ForegroundColor Green
        } else {
            $script:failed++
            Write-Host "[FAIL] $Message (mensagem nao casou '$Pattern': $msg)" -ForegroundColor Red
        }
    }
}

$root = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-grok-invoke-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[void][System.IO.Directory]::CreateDirectory($root)
$fake = Join-Path $root 'fake-grok.cmd'
$env:FAKE_CWD_FILE = Join-Path $root 'cwd.txt'
$env:FAKE_ARGS_FILE = Join-Path $root 'args.txt'
$env:FAKE_PROMPT_COPY = Join-Path $root 'prompt-copy.md'
$scratchRoot = Join-Path ([System.IO.Path]::GetTempPath()) 'xpz-grok-prompt'

try {
    @'
@echo off
if /I "%~1"=="--version" goto ver
if /I "%~1"=="--help" goto help
echo %CD%>"%FAKE_CWD_FILE%"
echo %*>"%FAKE_ARGS_FILE%"
copy /b /y "%~2" "%FAKE_PROMPT_COPY%" >nul
if /I "%FAKE_GROK_MODE%"=="errorjson" (
  echo {"type":"error","message":"modelo invalido de teste"}
  echo Error: modelo invalido de teste 1>&2
  exit /b 1
)
if /I "%FAKE_GROK_MODE%"=="authquota" (
  echo {"type":"error","message":"401 Unauthorized - not logged in. quota exceeded"}
  echo Error: 401 Unauthorized - not logged in. quota exceeded 1>&2
  exit /b 1
)
if /I "%FAKE_GROK_MODE%"=="quota402" (
  echo {"type":"error","message":"402 Payment Required"}
  echo Error: 402 Payment Required 1>&2
  exit /b 1
)
if /I "%FAKE_GROK_MODE%"=="quotaunderscore" (
  echo {"type":"error","message":"insufficient_quota"}
  echo Error: insufficient_quota 1>&2
  exit /b 1
)
if /I "%FAKE_GROK_MODE%"=="auth" (
  echo Opening authentication page in your browser...
  exit /b 0
)
if /I "%FAKE_GROK_MODE%"=="garbage" (
  echo texto humano sem json
  exit /b 0
)
if /I "%FAKE_GROK_MODE%"=="noise" (
  echo Get-Item: C:\x\.promote-lock: Cannot find path because it does not exist. 1>&2
  echo {"type":"result","subtype":"success","is_error":false,"result":"FAKE-OK"}
  exit /b 0
)
if /I "%FAKE_GROK_MODE%"=="slow" (
  ping -n 2 127.0.0.1 >nul
  echo {"type":"result","subtype":"success","is_error":false,"result":"FAKE-OK"}
  exit /b 0
)
if /I "%FAKE_GROK_MODE%"=="readonly" (
  attrib +R "%~2"
  echo {"type":"result","subtype":"success","is_error":false,"result":"FAKE-OK"}
  exit /b 0
)
echo {"type":"result","subtype":"success","is_error":false,"result":"FAKE-OK"}
exit /b 0
:ver
echo grok 2.0.15
exit /b 0
:help
echo --prompt-file
echo --permission-mode
echo --tools
echo --output-format
echo --model
echo --no-subagents
echo --disable-web-search
echo --verbatim
exit /b 0
'@ | Set-Content -LiteralPath $fake -Encoding ascii

    # (1) Sucesso: cwd, argv, prompt-file e limpeza.
    $env:FAKE_GROK_MODE = 'ok'
    $promptText = "linha 1`nAcao com acento: cao, coracao`n"
    $out = & $script -Message $promptText -Model 'grok/grok-4.7' -RoundId 'r1' -PromptIndex 7 -GrokExe $fake
    Assert-Equal $out 'FAKE-OK' 'sucesso devolve o field result do envelope'
    $cwd = (Get-Content -LiteralPath $env:FAKE_CWD_FILE -Raw).Trim()
    $cwdPrefix = Join-Path $scratchRoot 'r1\07-'
    Assert-True ($cwd.StartsWith($cwdPrefix, [System.StringComparison]::OrdinalIgnoreCase)) 'cwd fica sob RoundId e NN-'
    Assert-True ($cwd.EndsWith('\work') -or $cwd.EndsWith('/work')) 'cwd e a pasta work da chamada'
    Assert-True (-not ((Get-Content -LiteralPath $env:FAKE_CWD_FILE -Raw).Trim()).StartsWith((Get-Location).Path)) 'cwd efetivo != repo'

    $args = (Get-Content -LiteralPath $env:FAKE_ARGS_FILE -Raw).Trim()
    Assert-True ($args -match '--prompt-file ') 'argv usa --prompt-file'
    Assert-True ($args -match '--permission-mode plan') 'argv fixa --permission-mode plan'
    Assert-True ($args -match '--tools Read,Grep,Glob') 'argv fixa --tools Read,Grep,Glob'
    Assert-True ($args -match '--no-subagents') 'argv fixa --no-subagents'
    Assert-True ($args -match '--disable-web-search') 'argv fixa --disable-web-search'
    Assert-True ($args -match '--verbatim') 'argv fixa --verbatim'
    Assert-True ($args -match '--output-format json') 'argv fixa --output-format json'
    Assert-True ($args -match '--model grok-4\.7') 'argv recebe o modelo sem prefixo'
    Assert-True ($args -notmatch 'grok/grok') 'argv nao repassa o prefixo grok/'
    Assert-True ($args -notmatch '--sandbox') 'argv nao usa --sandbox na v1'
    Assert-True ($args -notmatch '(?i)(^|\s)-{1,2}cd(\s|$)') 'argv nao aceita -Cd/--cd'

    $bytes = [System.IO.File]::ReadAllBytes($env:FAKE_PROMPT_COPY)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    Assert-Equal $hasBom $false 'prompt-file gravado sem BOM'
    $copyText = [System.IO.File]::ReadAllText($env:FAKE_PROMPT_COPY, [System.Text.UTF8Encoding]::new($false))
    Assert-Equal $copyText $promptText 'prompt-file preserva o texto exato'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $scratchRoot 'r1')) $false 'scratch da rodada removido no finally'

    # (2) -MessagePath com BOM na origem: normaliza para sem BOM.
    $src = Join-Path $root 'origem-bom.md'
    [System.IO.File]::WriteAllText($src, "texto com BOM`n", [System.Text.UTF8Encoding]::new($true))
    $env:FAKE_GROK_MODE = 'ok'
    $null = & $script -MessagePath $src -Model 'grok-4.7' -RoundId 'r2' -PromptIndex 1 -GrokExe $fake
    $bytes2 = [System.IO.File]::ReadAllBytes($env:FAKE_PROMPT_COPY)
    $hasBom2 = ($bytes2.Length -ge 3 -and $bytes2[0] -eq 0xEF -and $bytes2[1] -eq 0xBB -and $bytes2[2] -eq 0xBF)
    Assert-Equal $hasBom2 $false 'MessagePath com BOM e normalizado para sem BOM'
    Assert-Equal ([System.IO.File]::ReadAllText($env:FAKE_PROMPT_COPY, [System.Text.UTF8Encoding]::new($false))) "texto com BOM`n" 'MessagePath preserva o conteudo'

    # (3) Envelope de erro tipado: mensagem do JSON vira BLOCK.
    $env:FAKE_GROK_MODE = 'errorjson'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r3' -GrokExe $fake } 'modelo invalido de teste' 'envelope type=error vira BLOCK com a mensagem'

    # (3b) Envelope type=error com sinais mistos auth+cota: auth vence; Detail sanitizado
    # nao realimenta o probe de cota do dispatcher.
    $env:FAKE_GROK_MODE = 'authquota'
    try {
        & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r3b' -GrokExe $fake | Out-Null
        $script:failed++
        Write-Host '[FAIL] envelope auth+cota deveria lancar' -ForegroundColor Red
    } catch {
        $mixedMsg = $_.Exception.Message
        Assert-True ($mixedMsg -match '\[unauthenticated\]') 'envelope auth+cota anexa [unauthenticated]'
        Assert-True ($mixedMsg -notmatch '(?i)\bquota\b') 'envelope auth+cota nao deixa token quota no BLOCK'
        Assert-True ($mixedMsg -match 'Unauthorized|authentication failure|not logged in') 'envelope auth+cota preserva sinal de auth'
    }

    # (3c) Envelope 402 Payment Required: vira [quota], nao auth.
    $env:FAKE_GROK_MODE = 'quota402'
    try {
        & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r3c' -GrokExe $fake | Out-Null
        $script:failed++
        Write-Host '[FAIL] envelope 402 deveria lancar' -ForegroundColor Red
    } catch {
        $quota402Msg = $_.Exception.Message
        Assert-True ($quota402Msg -match '\[quota\]') 'envelope 402 anexa [quota]'
        Assert-True ($quota402Msg -notmatch '\[unauthenticated\]') 'envelope 402 nao vira auth'
        Assert-True ($quota402Msg -match 'Payment Required') 'envelope 402 preserva o detalhe'
    }

    # (3d) Envelope insufficient_quota: vira [quota] e preserva a variante com underscore.
    $env:FAKE_GROK_MODE = 'quotaunderscore'
    try {
        & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r3d' -GrokExe $fake | Out-Null
        $script:failed++
        Write-Host '[FAIL] envelope insufficient_quota deveria lancar' -ForegroundColor Red
    } catch {
        $quotaUnderscoreMsg = $_.Exception.Message
        Assert-True ($quotaUnderscoreMsg -match '\[quota\]') 'envelope insufficient_quota anexa [quota]'
        Assert-True ($quotaUnderscoreMsg -notmatch '\[unauthenticated\]') 'envelope insufficient_quota nao vira auth'
        Assert-True ($quotaUnderscoreMsg -match 'insufficient_quota') 'envelope insufficient_quota preserva o detalhe'
    }

    # (4) Prompt de auth no stdout com exit 0: vira erro de auth, NUNCA parecer.
    $env:FAKE_GROK_MODE = 'auth'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r4' -GrokExe $fake } 'unauthenticated' 'auth prompt no stdout e classificado como unauthenticated'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r4b' -GrokExe $fake } 'Grok CLI retornou erro' 'auth prompt nao e reportado como JSON invalido'

    # (5) Texto humano sem JSON: diagnostico de contrato quebrado, com amostra.
    $env:FAKE_GROK_MODE = 'garbage'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok-4.7' -RoundId 'r5' -GrokExe $fake } 'JSON invalido' 'stdout ilegivel vira JSON invalido com amostra'

    # (6) Ruido do shim do Cursor no stderr com exit 0 nao derruba a resposta.
    $env:FAKE_GROK_MODE = 'noise'
    Assert-Equal (& $script -Message 'x' -Model 'grok-4.7' -RoundId 'r6' -GrokExe $fake) 'FAKE-OK' 'ruido do shim nao vira falha'

    # (7) Modelo obrigatorio e sem auto/default/vazio apos strip.
    $env:FAKE_GROK_MODE = 'ok'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'auto' -RoundId 'r7' -GrokExe $fake } 'recusado' 'auto recusado no adapter'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok/default' -RoundId 'r8' -GrokExe $fake } 'recusado' 'default com prefixo recusado no adapter'
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok/' -RoundId 'r8e' -GrokExe $fake } 'vazio' 'grok/ (vazio apos strip) recusado no adapter'

    # (8) TEMP com espacos: ProcessStartInfo.ArgumentList preserva -File/-RequestPath.
    $spaceTemp = Join-Path $root 'temp with spaces'
    [void][System.IO.Directory]::CreateDirectory($spaceTemp)
    $prevTemp = $env:TEMP
    $prevTmp = $env:TMP
    try {
        $env:TEMP = $spaceTemp
        $env:TMP = $spaceTemp
        $env:FAKE_GROK_MODE = 'ok'
        $spaceOut = & $script -Message 'espacos' -Model 'grok-4.7' -RoundId 'r9spaces' -PromptIndex 1 -GrokExe $fake
        Assert-Equal $spaceOut 'FAKE-OK' 'TEMP com espacos: adapter inicia e devolve resultado'
        $spaceScratchRoot = Join-Path $spaceTemp 'xpz-grok-prompt'
        Assert-equal (Test-Path -LiteralPath (Join-Path $spaceScratchRoot 'r9spaces')) $false 'TEMP com espacos: scratch limpo no finally'
    } finally {
        $env:TEMP = $prevTemp
        $env:TMP = $prevTmp
        Remove-Item -LiteralPath (Join-Path $spaceTemp 'xpz-grok-prompt') -Recurse -Force -ErrorAction SilentlyContinue
    }

    # (9b) Pasta vazia preexistente, que o adaptador nao criou, permanece.
    $pre = Join-Path $scratchRoot 'preempty'
    [void][System.IO.Directory]::CreateDirectory($pre)
    $env:FAKE_GROK_MODE = 'ok'
    $preOut = & $script -Message 'preexistente' -Model 'grok-4.7' -RoundId 'preempty' -PromptIndex 1 -GrokExe $fake
    Assert-Equal $preOut 'FAKE-OK' 'chamada em pasta preexistente devolve resultado'
    Assert-True (Test-Path -LiteralPath $pre) 'pasta vazia preexistente permanece'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $scratchRoot 'preempty.xpz-grok-round')) $false 'pasta preexistente nao ganha marcador do adaptador'

    # (9) Arquivo preexistente no caminho da rodada nao e apagado.
    $blocker = Join-Path $scratchRoot 'rownfile'
    Set-Content -LiteralPath $blocker -Value 'KEEP-FILE' -Encoding ascii
    Assert-ThrowsMatch { & $script -Message 'x' -Model 'grok-4.7' -RoundId 'rownfile' -PromptIndex 1 -GrokExe $fake } 'ja e um arquivo' 'arquivo no caminho da rodada recusado'
    Assert-True (Test-Path -LiteralPath $blocker) 'arquivo preexistente no caminho da rodada sobrevive'
    Assert-Equal (Get-Content -LiteralPath $blocker -Raw).Trim() 'KEEP-FILE' 'conteudo do arquivo preexistente preservado'

    # (10) Duas chamadas com o mesmo RoundId e PromptIndex nao apagam o scratch uma da outra.
    $env:FAKE_GROK_MODE = 'slow'
    $parallel = @(1..2 | ForEach-Object -Parallel {
            $localScript = $using:script
            $localFake = $using:fake
            try {
                & $localScript -Message "paralelo $_" -Model 'grok-4.7' -RoundId 'rrace' -PromptIndex 3 -GrokExe $localFake
            } catch {
                "ERR: $($_.Exception.Message)"
            }
        } -ThrottleLimit 2)
    Assert-Equal $parallel.Count 2 'duas chamadas paralelas'
    Assert-Equal $parallel[0] 'FAKE-OK' 'primeira chamada paralela devolve resultado'
    Assert-Equal $parallel[1] 'FAKE-OK' 'segunda chamada paralela devolve resultado'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $scratchRoot 'rrace')) $false 'pasta da rodada rrace nao fica vazia depois das duas chamadas'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $scratchRoot 'rrace.xpz-grok-round')) $false 'marcador da rodada rrace sai junto com a pasta'
    $env:FAKE_GROK_MODE = 'readonly'
    $ro = & $script -Message 'somente-leitura' -Model 'grok-4.7' -RoundId 'rro' -PromptIndex 1 -GrokExe $fake
    Assert-Equal $ro 'FAKE-OK' 'prompt somente leitura ainda devolve resultado'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $scratchRoot 'rro')) $false 'pasta exclusiva com prompt somente leitura e removida'
    $env:FAKE_GROK_MODE = 'ok'

    # (11) Guarda estrutural: prep do prompt dentro do try/finally; ArgumentList.Add (nao
    # Start-Process -ArgumentList array, que corta paths com espacos).
    $srcText = Get-Content -LiteralPath $script -Raw -Encoding utf8
    Assert-True ($srcText -match 'ProcessStartInfo') 'fonte usa ProcessStartInfo'
    Assert-True ($srcText -match 'ArgumentList\.Add\(') 'fonte usa ArgumentList.Add'
    Assert-True ($srcText -notmatch 'Start-Process\s+-FilePath\s+''pwsh''\s+-ArgumentList') 'fonte nao usa Start-Process -ArgumentList array'
    Assert-True ($srcText -match '\$callRootOwned') 'finally so remove a pasta da chamada criada nesta execucao'
    Assert-True ($srcText -notmatch 'createdFiles\.Add') 'fonte nao reserva caminho antes de criar o arquivo'
    $finallyText = $srcText.Substring($srcText.LastIndexOf('finally {'))
    $finallyCode = [regex]::Replace($finallyText, '(?m)#.*$', '')
    Assert-True ($finallyCode -match 'Remove-Item -LiteralPath \$callRoot -Recurse -Force') 'pasta exclusiva sai com Remove-Item -Recurse -Force'
    Assert-True ($finallyCode -notmatch 'Delete\(\$callRoot') 'pasta exclusiva nao usa Directory.Delete'
    Assert-True ($finallyCode -match '\[System\.IO\.Directory\]::Delete\(\$roundDir, \$false\)') 'pasta da rodada sai com Directory.Delete nao recursivo'
    Assert-True ($finallyCode -notmatch 'Remove-Item -LiteralPath \$roundDir') 'pasta compartilhada nao usa Remove-Item'
    Assert-True ($finallyCode -notmatch 'Get-ChildItem') 'finally nao lista a pasta compartilhada antes de apagar'

    $occupiedRound = Join-Path $root 'occupied-round'
    $occupiedChild = Join-Path $occupiedRound 'other-call'
    $occupiedPrompt = Join-Path $occupiedChild 'prompt.md'
    [void][System.IO.Directory]::CreateDirectory($occupiedChild)
    Set-Content -LiteralPath $occupiedPrompt -Value 'KEEP-PROMPT' -Encoding ascii
    $deleteRefused = $false
    try { [System.IO.Directory]::Delete($occupiedRound, $false) } catch { $deleteRefused = $true }
    Assert-True $deleteRefused 'Directory.Delete nao recursivo recusa diretorio ocupado'
    Assert-True (Test-Path -LiteralPath $occupiedPrompt) 'prompt da outra chamada sobrevive ao Delete nao recursivo'
    Assert-Equal (Get-Content -LiteralPath $occupiedPrompt -Raw).Trim() 'KEEP-PROMPT' 'conteudo do prompt vizinho preservado'
    $writeIdx = $srcText.IndexOf('[System.IO.File]::WriteAllText($promptFile')
    $tryIdx = $srcText.IndexOf("try {`n    if (Test-Path -LiteralPath `$roundDir -PathType Leaf)")
    if ($tryIdx -lt 0) {
        $tryIdx = $srcText.IndexOf("try {`r`n    if (Test-Path -LiteralPath `$roundDir -PathType Leaf)")
    }
    $finallyIdx = $srcText.LastIndexOf('finally {')
    Assert-True ($writeIdx -gt 0 -and $tryIdx -gt 0 -and $finallyIdx -gt $writeIdx) 'WriteAllText do prompt e finally existem'
    Assert-True ($writeIdx -gt $tryIdx -and $writeIdx -lt $finallyIdx) 'WriteAllText do prompt esta dentro do try/finally'
} finally {
    foreach ($name in @('FAKE_GROK_MODE', 'FAKE_CWD_FILE', 'FAKE_ARGS_FILE', 'FAKE_PROMPT_COPY')) {
        Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
    }
    foreach ($r in @('r1', 'r2', 'r3', 'r3b', 'r3c', 'r3d', 'r4', 'r4b', 'r5', 'r6', 'r7', 'r8', 'r8e', 'r9spaces', 'rownfile', 'rrace', 'rro', 'preempty')) {
        Remove-Item -LiteralPath (Join-Path $scratchRoot $r) -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath (Join-Path $scratchRoot ($r + '.xpz-grok-round')) -Force -ErrorAction SilentlyContinue
    }
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "Resultado do autoteste: $passed passou, $failed falhou."
if ($failed -gt 0) { exit 1 }
Write-Host 'OK: Test-GrokInvokeSelfTest.ps1' -ForegroundColor Cyan
