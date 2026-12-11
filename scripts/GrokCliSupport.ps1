#requires -Version 7.4

<#
.SYNOPSIS
    Funcoes compartilhadas do backend grok da skill xpz-llm-delegate.
.DESCRIPTION
    Resolve o comando grok, valida o contrato minimo de flags usado pelo adapter e extrai
    mensagens de erro da saida do Grok CLI.

    Descoberta fail-closed: prefere o executavel real (agent-host.exe) quando o `grok` do PATH
    e o shim do Cursor (.ps1/.cmd). Medido em 2026-12-11: o shim escreve um erro nao-fatal de
    .promote-lock no stderr em TODA chamada (exit 0), o que contaminaria o parse de erro se o
    shim fosse usado como alvo.

    CONFIDENCIALIDADE: este script NAO decide se o payload pode ir ao provedor. Antes de enviar
    payload sensivel, passe por Resolve-LlmDelegateAuthorization.ps1 -Backend grok.
#>

Set-StrictMode -Version Latest

function ConvertFrom-GrokVersionText {
    param([string]$Text)
    $m = [regex]::Match([string]$Text, '(\d+)\.(\d+)\.(\d+)')
    if (-not $m.Success) { return $null }
    return [version]::new([int]$m.Groups[1].Value, [int]$m.Groups[2].Value, [int]$m.Groups[3].Value)
}

# Contrato minimo MEDIDO no Grok CLI 2.0.15 (`grok --help`, 2026-12-11). Inclui as flags de
# contencao fixas do adapter (D4): sem --no-subagents/--disable-web-search/--verbatim o argv
# fixo nao existe, entao a descoberta falha ANTES de qualquer chamada de parecer.
function Test-GrokHelpSupportsContract {
    param([string]$HelpText)
    $required = @(
        '--prompt-file',
        '--permission-mode',
        '--tools',
        '--output-format',
        '--model',
        '--no-subagents',
        '--disable-web-search',
        '--verbatim'
    )
    foreach ($flag in $required) {
        if ($HelpText -notmatch [regex]::Escape($flag)) { return $false }
    }
    return $true
}

# Prefere o binario real ao shim. O shim do Cursor (grok.ps1/grok.cmd) apenas repassa para
# ~/.grok/bin/agent-host.exe; usar o .exe direto evita o ruido de stderr do promote-lock.
function Get-GrokPreferredExe {
    param([string]$Source)

    if ([string]::IsNullOrWhiteSpace($Source)) { return $Source }
    $ext = [System.IO.Path]::GetExtension($Source)
    if ($ext -ieq '.exe') { return $Source }

    $hostExe = Join-Path $HOME '.grok/bin/agent-host.exe'
    if (Test-Path -LiteralPath $hostExe -PathType Leaf) { return $hostExe }

    # Sem o binario real, .ps1 nao e executavel por Start-Process; prefere o .cmd irmao.
    if ($ext -ieq '.ps1') {
        $cmdSibling = [System.IO.Path]::ChangeExtension($Source, '.cmd')
        if (Test-Path -LiteralPath $cmdSibling -PathType Leaf) { return $cmdSibling }
    }
    return $Source
}

function Resolve-GrokExe {
    param(
        [string]$Override,
        [version]$MinimumVersion = ([version]'2.0.15'),
        [switch]$SkipContractCheck
    )

    if ($Override) {
        if (-not (Test-Path -LiteralPath $Override -PathType Leaf)) {
            throw "BLOCK: grok informado em -GrokExe nao existe: $Override"
        }
        $exe = (Resolve-Path -LiteralPath $Override).Path
    } else {
        $cmd = Get-Command grok -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd -or -not $cmd.Source) {
            throw 'BLOCK: grok CLI nao encontrado no PATH. Instale/autentique o Grok CLI ou passe -GrokExe.'
        }
        $exe = Get-GrokPreferredExe -Source $cmd.Source
    }

    $versionText = ''
    try { $versionText = (& $exe --version 2>&1 | Out-String).Trim() } catch { $versionText = '' }
    $version = ConvertFrom-GrokVersionText $versionText
    if ($null -eq $version) {
        throw "BLOCK: nao foi possivel ler a versao do Grok CLI em $exe. Saida: $versionText"
    }
    if ($version -lt $MinimumVersion) {
        throw "BLOCK: Grok CLI $version e anterior ao minimo validado $MinimumVersion para este adapter."
    }

    if (-not $SkipContractCheck) {
        $helpText = ''
        try { $helpText = (& $exe --help 2>&1 | Out-String) } catch { $helpText = '' }
        if (-not (Test-GrokHelpSupportsContract -HelpText $helpText)) {
            throw 'BLOCK: Grok CLI encontrado, mas nao expoe as flags exigidas pelo adapter.'
        }
    }

    return $exe
}

# Extrai a linha de erro acionavel. O ruido do shim (.promote-lock) e descartado ANTES da
# varredura: ele aparece em toda chamada com exit 0 e nao e erro do CLI. `credential` sozinho
# fica fora de proposito (fluxo normal pode cita-lo); o que interessa e login/auth/token/quota.
function Get-GrokErrorMessage {
    param([string]$StdoutText, [string]$StderrText)

    $combined = @($StderrText, $StdoutText) -join "`n"
    if ([string]::IsNullOrWhiteSpace($combined)) { return $null }

    $lines = @($combined -split "`r?`n")
    $lines = @($lines | Where-Object {
        $_ -notmatch '(?i)promote-lock|FullyQualifiedErrorId\s*:\s*PathNotFound|Get-Item\s*:'
    })

    $interesting = @($lines | Where-Object {
        $_ -match '(?i)(unauthori[sz]ed|forbidden|not\s+logged\s+in|please\s+(log|sign)\s*in|api[-\s_]?key|invalid\s+(token|api[-\s_]?key|credential)|token\s+(expired|invalid)|quota|rate[-\s_]?limit|too\s+many\s+requests|\b429\b|usage\s+limit|out\s+of\s+(credits|tokens|requests)|limit\s+reached|insufficient\s+(credits|quota)|authenticat\w*|authoriz\w*|\bsign[-\s]?in\b|\blog[-\s]?in\b|\berror\b|\bfailed\b|\bdenied\b|not\s+available)'
    })
    if ($interesting.Count -gt 0) {
        return (($interesting | Select-Object -First 8) -join "`n").Trim()
    }
    return $null
}

# Classificacao tipada usada pelo adapter (Reason=quota|unauthenticated), no mesmo espirito do
# Antigravity. Devolve $null quando nao ha marcador reconhecivel: o adapter reporta erro generico.
function Get-GrokErrorReason {
    param([string]$StdoutText, [string]$StderrText)

    $msg = Get-GrokErrorMessage -StdoutText $StdoutText -StderrText $StderrText
    if (-not $msg) { return $null }

    if ($msg -match '(?i)(quota|rate[-\s_]?limit|too\s+many\s+requests|\b429\b|usage\s+limit|out\s+of\s+(credits|tokens|requests)|limit\s+reached|insufficient\s+(credits|quota))') {
        return 'quota'
    }
    if ($msg -match '(?i)(unauthori[sz]ed|forbidden|not\s+logged\s+in|please\s+(log|sign)\s*in|api[-\s_]?key|invalid\s+(token|api[-\s_]?key|credential)|token\s+(expired|invalid)|authenticat\w*)') {
        return 'unauthenticated'
    }
    return $null
}
