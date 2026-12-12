#requires -Version 7.4

<#
.SYNOPSIS
    Chama o Grok CLI (sincrono) e devolve a resposta final em texto.
.DESCRIPTION
    Backend grok da skill xpz-llm-delegate. Transporte file-prompt: o prompt e escrito num
    arquivo UTF-8 sem BOM e passado por `--prompt-file` (nativo), NUNCA rejogado no argv. Por
    isso este adapter nao tem o teto ~32KB dos adapters argument-based.

    Perfil semantic-only (v1): argv fixo de contencao `--permission-mode plan`,
    `--tools Read,Grep,Glob`, `--no-subagents`, `--disable-web-search`, `--verbatim`. O
    adapter NAO expoe -PermissionMode, -Tools, -Cd, -ScratchPath, -ReceiptPath nem
    -SimulateCleanupFailure. `--sandbox` fica residual na v1 (ver SKILL).

    Cwd do processo: `%TEMP%\xpz-grok-prompt\<RoundId-or-guid>\<NN>-<guid>\work\`, o mesmo
    diretorio do prompt-file. Pedido, runner e fluxos ficam na pasta da chamada, fora de
    `work`. A pasta exclusiva sai com Remove-Item -Recurse -Force, que remove arquivo
    somente leitura. A pasta compartilhada da rodada so sai com Directory.Delete(caminho,
    false) quando o adaptador a criou (marcador `<RoundId>.xpz-grok-round`).

    -Model e OBRIGATORIO e sem default (excecao deliberada frente aos demais adapters CLI,
    que aceitam -Model opcional com default): o default implicito do CLI e `default`, que o
    dispatcher recusa. Se o
    chamador passar `grok/<id>`, o prefixo e removido antes de `--model`.

    CONFidencialidade: este script NAO decide se o payload pode ir ao provedor. Antes de
    enviar payload sensivel, passe por Resolve-LlmDelegateAuthorization.ps1 -Backend grok.
    A v1 do painel so aceita payload public.
.PARAMETER Message
    Prompt inline. Exclusivo com -MessagePath.
.PARAMETER MessagePath
    Arquivo de onde ler o prompt (UTF-8). Exclusivo com -Message. O conteudo e normalizado
    para UTF-8 sem BOM no prompt-file do scratch.
.PARAMETER Model
    Modelo efetivo. Obrigatorio. Aceita `grok/<id>` (o prefixo e removido) ou `<id>`.
    `auto`, `default` e vazio sao recusados fail-closed.
.PARAMETER RoundId
    Identificador da rodada usado no scratch. Opcional; ausente -> guid. Seguro apenas
    letras, numeros, ponto, hifen e underscore.
.PARAMETER PromptIndex
    Indice do revisor no painel, vira o prefixo `<NN>-<guid>` da pasta da chamada. Default 1.
.PARAMETER GrokExe
    SOMENTE TESTE: forca o caminho do executavel grok. Nunca via invokeArgs do painel.
.PARAMETER TimeoutSec
    Tempo maximo de espera. Default 1200 (mesmo default do painel).
#>
[CmdletBinding(DefaultParameterSetName = 'Inline')]
param(
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Inline')] [string] $Message,
    [Parameter(Mandatory, ParameterSetName = 'FromFile')] [string] $MessagePath,
    [Parameter(Mandatory)] [string] $Model,
    [string] $RoundId,
    [ValidateRange(0, 99)] [int] $PromptIndex = 1,
    [string] $GrokExe,
    [ValidateRange(1, 3600)] [int] $TimeoutSec = 1200
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }

. (Join-Path $PSScriptRoot 'GrokCliSupport.ps1')

# Modelo: obrigatorio, sem default, e o prefixo de destino grok/ nao chega ao CLI.
$modelId = $Model.Trim()
if ($modelId -ilike 'grok/*') { $modelId = ($modelId -split '/', 2)[1].Trim() }
if ([string]::IsNullOrWhiteSpace($modelId)) {
    throw 'BLOCK: -Model vazio; o backend grok exige modelo explicito (sem default).'
}
if ($modelId -ieq 'auto' -or $modelId -ieq 'default') {
    throw "BLOCK: modelo '$modelId' recusado; o default implicito do Grok CLI nao e aceito (D2painel)."
}

# Prompt: inline ou arquivo (UTF-8). A leitura normaliza BOM antes de gravar o prompt-file.
if ($PSCmdlet.ParameterSetName -eq 'FromFile') {
    if (-not (Test-Path -LiteralPath $MessagePath -PathType Leaf)) {
        throw "BLOCK: -MessagePath nao encontrado: $MessagePath"
    }
    $Message = Get-Content -LiteralPath $MessagePath -Raw -Encoding utf8
}
if ($null -eq $Message) { $Message = '' }

# RoundId entra em path: mesmo fail-closed do dispatcher.
if ([string]::IsNullOrWhiteSpace($RoundId)) {
    $RoundId = [guid]::NewGuid().ToString('N')
}
if ($RoundId -match '[^A-Za-z0-9._-]' -or $RoundId -match '\.\.' -or $RoundId -match '[/\\]') {
    throw "BLOCK: RoundId inseguro: '$RoundId'. Use apenas letras, numeros, ponto, hifen e underscore."
}

$exe = Resolve-GrokExe -Override $GrokExe

$scratchRoot = Join-Path ([System.IO.Path]::GetTempPath()) 'xpz-grok-prompt'
$roundDir = Join-Path $scratchRoot $RoundId
$callName = '{0:D2}-{1}' -f $PromptIndex, ([guid]::NewGuid().ToString('N'))
$callRoot = Join-Path $roundDir $callName
$scratch = Join-Path $callRoot 'work'
$promptFile = Join-Path $scratch 'prompt.md'
# Artefatos do runner ficam FORA do cwd do agente, na pasta exclusiva da chamada.
$out = Join-Path $callRoot 'stdout.txt'
$err = Join-Path $callRoot 'stderr.txt'
$req = Join-Path $callRoot 'request.json'
$runner = Join-Path $callRoot 'runner.ps1'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$roundMarker = Join-Path $scratchRoot ($RoundId + '.xpz-grok-round')
$p = $null
$callRootOwned = $false
$roundCreated = $false

# try cobre desde a primeira gravacao. A pasta <NN>-<guid> so entra na limpeza depois que
# New-Item a cria. Arquivo preexistente no caminho da rodada nao e apagado.
# O marcador ao lado da pasta da rodada so nasce quando o adaptador a cria. Sem ele,
# Directory.Delete(caminho, false) nao roda e uma pasta vazia preexistente permanece.
# ProcessStartInfo.ArgumentList.Add preserva -File/-RequestPath com espacos em TEMP.
try {
    if (Test-Path -LiteralPath $roundDir -PathType Leaf) {
        throw "BLOCK: scratch recusado porque o caminho da rodada ja e um arquivo: $roundDir"
    }
    if (-not (Test-Path -LiteralPath $roundDir -PathType Container)) {
        try {
            $null = New-Item -ItemType Directory -Path $roundDir -ErrorAction Stop
            $roundCreated = $true
            $markerStream = $null
            try {
                $markerStream = [System.IO.File]::Open(
                    $roundMarker,
                    [System.IO.FileMode]::CreateNew,
                    [System.IO.FileAccess]::Write,
                    [System.IO.FileShare]::Read)
            } catch { }
            finally {
                if ($null -ne $markerStream) { $markerStream.Dispose() }
            }
        } catch {
            if (Test-Path -LiteralPath $roundDir -PathType Leaf) {
                throw "BLOCK: scratch recusado porque o caminho da rodada ja e um arquivo: $roundDir"
            }
            if (-not (Test-Path -LiteralPath $roundDir -PathType Container)) { throw }
        }
    }
    try {
        $null = New-Item -ItemType Directory -Path $callRoot -ErrorAction Stop
        $callRootOwned = $true
    } catch {
        throw "BLOCK: scratch recusado porque a pasta da chamada ja existe e nao sera apagada: $callRoot"
    }
    $null = New-Item -ItemType Directory -Path $scratch -ErrorAction Stop

    [System.IO.File]::WriteAllText($promptFile, $Message, $utf8NoBom)

    $request = [ordered]@{
        exe        = $exe
        promptFile = $promptFile
        model      = $modelId
        stdoutPath = $out
        stderrPath = $err
    }
    $request | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $req -Encoding utf8

    @'
param([Parameter(Mandatory)][string]$RequestPath)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$req = Get-Content -LiteralPath $RequestPath -Raw -Encoding utf8 | ConvertFrom-Json
$gkArgs = @(
    '--prompt-file', [string]$req.promptFile,
    '--permission-mode', 'plan',
    '--tools', 'Read,Grep,Glob',
    '--no-subagents',
    '--disable-web-search',
    '--verbatim',
    '--output-format', 'json',
    '--model', [string]$req.model
)
# stdin fechado ($null = EOF puro, sem bytes) para o grok nao travar lendo o stdin herdado de
# uma shell headless sem TTY. Depende deste runner ser 'pwsh -File' (nao -Command).
$null | & ([string]$req.exe) @gkArgs 1> ([string]$req.stdoutPath) 2> ([string]$req.stderrPath)
exit $LASTEXITCODE
'@ | Set-Content -LiteralPath $runner -Encoding utf8

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = 'pwsh'
    $psi.ArgumentList.Add('-NoProfile')
    $psi.ArgumentList.Add('-File')
    $psi.ArgumentList.Add($runner)
    $psi.ArgumentList.Add('-RequestPath')
    $psi.ArgumentList.Add($req)
    $psi.WorkingDirectory = $scratch
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        try { $p.Kill($true) } catch { try { $p.Kill() } catch { } }
        throw "BLOCK: Grok CLI excedeu ${TimeoutSec}s e foi encerrado."
    }

    $stdoutText = Get-Content -LiteralPath $out -Raw -Encoding utf8 -ErrorAction SilentlyContinue
    $stderrText = Get-Content -LiteralPath $err -Raw -Encoding utf8 -ErrorAction SilentlyContinue
    if ($null -eq $stdoutText) { $stdoutText = '' }
    if ($null -eq $stderrText) { $stderrText = '' }

    $json = $null
    $parseError = $null
    if (-not [string]::IsNullOrWhiteSpace($stdoutText)) {
        try { $json = $stdoutText | ConvertFrom-Json } catch { $parseError = $_.Exception.Message }
    }

    $jsonMessage = $null
    $jsonType = $null
    $jsonIsError = $false
    if ($null -ne $json) {
        if ($json.PSObject.Properties['message']) { $jsonMessage = [string]$json.message }
        if ($json.PSObject.Properties['type']) { $jsonType = [string]$json.type }
        if ($json.PSObject.Properties['is_error']) { $jsonIsError = [bool]$json.is_error }
    }

    # Sucesso: exit 0 + envelope type=result com texto final e sem is_error.
    if ($p.ExitCode -eq 0 -and $null -ne $json -and -not $jsonIsError -and $jsonType -ne 'error') {
        $final = $null
        if ($json.PSObject.Properties['result']) { $final = [string]$json.result }
        elseif ($json.PSObject.Properties['text']) { $final = [string]$json.text }
        if (-not [string]::IsNullOrWhiteSpace($final)) {
            return $final.TrimEnd("`r", "`n")
        }
    }

    # Falha tipada do envelope (medido: modelo invalido sai exit 1 com {"type":"error","message"}).
    # Classifica e anexa [quota]/[unauthenticated] (auth vence cota); Detail de auth e
    # sanitizado contra o probe de cota do dispatcher.
    if ($jsonType -eq 'error' -or $jsonIsError) {
        if ([string]::IsNullOrWhiteSpace($jsonMessage)) {
            $jsonMessage = Get-GrokErrorMessage -StdoutText $stdoutText -StderrText $stderrText
        }
        if ([string]::IsNullOrWhiteSpace($jsonMessage)) { $jsonMessage = 'erro sem mensagem no envelope JSON' }
        $envelopeReason = Get-GrokErrorReason -StdoutText $stdoutText -StderrText $stderrText -Message $jsonMessage
        throw (Format-GrokTypedErrorBlock -Detail $jsonMessage -Reason $envelopeReason)
    }

    $errMsg = Get-GrokErrorMessage -StdoutText $stdoutText -StderrText $stderrText
    $reason = Get-GrokErrorReason -StdoutText $stdoutText -StderrText $stderrText

    if ($parseError -and $p.ExitCode -eq 0) {
        if ($errMsg) { throw (Format-GrokTypedErrorBlock -Detail $errMsg -Reason $reason) }
        $amostra = ([string]$stdoutText).Trim()
        if ($amostra.Length -gt 400) { $amostra = $amostra.Substring(0, 400) + '...' }
        throw "BLOCK: Grok CLI retornou JSON invalido: $parseError`nstdout:`n$amostra"
    }
    if ($errMsg) { throw (Format-GrokTypedErrorBlock -Detail $errMsg -Reason $reason) }
    if ($p.ExitCode -ne 0) {
        throw "BLOCK: Grok CLI saiu com codigo $($p.ExitCode) sem resposta.`nstderr:`n$($stderrText.Trim())"
    }
    throw 'BLOCK: Grok CLI nao produziu resultado no envelope JSON.'
}
finally {
    if ($null -ne $p) {
        try { if (-not $p.HasExited) { $p.Kill($true) } } catch { }
        try { $p.Dispose() } catch { }
    }
    # Pasta exclusiva: Remove-Item -Recurse -Force tira somente leitura. Directory.Delete
    # recursivo deixa prompt.md somente leitura no disco. Pasta da rodada: Delete(path,
    # false) so se o adaptador a criou. Diretorio ocupado e recusado; o marcador sai
    # depois que a pasta some.
    if ($callRootOwned) {
        Remove-Item -LiteralPath $callRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    $adapterRound = $roundCreated -or (Test-Path -LiteralPath $roundMarker -PathType Leaf)
    if ($adapterRound) {
        try { [System.IO.Directory]::Delete($roundDir, $false) } catch { }
        if (-not (Test-Path -LiteralPath $roundDir)) {
            Remove-Item -LiteralPath $roundMarker -Force -ErrorAction SilentlyContinue
        }
    }
}
