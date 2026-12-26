#requires -Version 7.4

<#
.SYNOPSIS
    Chama o Antigravity CLI (agy) no perfil fixo public-review e devolve a resposta final.
.DESCRIPTION
    Backend antigravity da skill xpz-llm-delegate. O perfil public-review cria um scratch cwd
    descartavel, redireciona o ambiente somente no processo filho e usa exclusivamente `agy -p`,
    `--mode plan`, `--output-format json`, `--print-timeout` e `--model`.

    O perfil e higiene operacional, nao sandbox de seguranca: credenciais do keyring continuam
    globais. CONFIDENCIALIDADE permanece responsabilidade do dispatcher/gate; este adapter nao
    recebe nem classifica sensibilidade do payload.

    O adapter antepoe a todo prompt um aviso fixo de que ferramentas sao negadas na sessao.
.PARAMETER Message
    Prompt a enviar ao Antigravity CLI. Exclusivo com -MessagePath.
.PARAMETER MessagePath
    Caminho de um arquivo UTF-8. Exclusivo com -Message. O adapter continua argument-based;
    acima de 30000 caracteres, ou de 32000 com o aviso e o escape das aspas, bloqueia sem truncar.
.PARAMETER Model
    Modelo aceito pelo Antigravity CLI. Default: gemini-3.6-flash-high.
.PARAMETER Profile
    Perfil fixo. Somente public-review e aceito.
.PARAMETER Mode
    Modo fixo. Somente plan e aceito.
.PARAMETER Cd
    Parametro legado recusado no perfil public-review. O perfil sempre cria o proprio scratch cwd.
.PARAMETER ReceiptPath
    Caminho opcional para o recibo tecnico JSON do perfil. O dispatcher define este caminho;
    invokeArgs de revisores nao podem controla-lo.
.PARAMETER ScratchPath
    SOMENTE TESTE: scratch preparado pelo self-test. Chamadas normais devem omitir.
.PARAMETER SimulateCleanupFailure
    SOMENTE TESTE: injeta resultado degradado/falho para provar a semantica de limpeza.
.PARAMETER AntigravityExe
    Forca caminho do executavel agy.exe.
.PARAMETER TimeoutSec
    Tempo maximo de espera em segundos. Default: 1200.
#>
[CmdletBinding(DefaultParameterSetName = 'Inline')]
param(
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Inline')] [string] $Message,
    [Parameter(Mandatory, ParameterSetName = 'FromFile')] [string] $MessagePath,
    [string] $Model = 'gemini-3.6-flash-high',
    [ValidateSet('public-review')] [string] $Profile = 'public-review',
    [ValidateSet('plan')] [string] $Mode = 'plan',
    [string] $Cd,
    [string] $ReceiptPath,
    # --- SOMENTE TESTE ---
    [string] $ScratchPath,
    [ValidateSet('none', 'degraded', 'failed')] [string] $SimulateCleanupFailure = 'none',
    [string] $AntigravityExe,
    [ValidateRange(1, 3600)] [int] $TimeoutSec = 1200
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }

. (Join-Path $PSScriptRoot 'AntigravityCliSupport.ps1')

$ExpectedCliVersion = '1.6.4'
$MaxArgvPromptChars = 30000
$MaxEscapedArgvChars = 32000
# O modo headless nega ferramentas e encerra com SUCCESS e response vazio. Sem este aviso,
# manuscrito que cita fontes leva o modelo a tentar le-las e o parecer se perde.
$NoToolsNotice = 'Não invoque ferramentas de leitura nem de comando: elas são negadas nesta sessão. Se algo depender delas, declare que não pôde verificar.'
$deniedActions = @()
$executionReason = $null
$executionError = $null
$responseText = $null
$proc = $null
$scratch = $null
$scratchOwned = $false
$scratchRemoved = $false
$scratchWasEmpty = $false
$workspaceDiagnostics = [ordered]@{
    hasGit = $false
    hasReparsePoint = $false
    insideRepository = $false
    insideParallelKb = $false
}
$descendantEnumerationFailed = $false
$observedDescendants = @{}
$aliveDescendantsAfterCleanup = @()
$cleanupIssues = [System.Collections.Generic.List[string]]::new()
$cliVersion = $null
$startedAt = (Get-Date).ToUniversalTime()
$endedAt = $null

function New-PublicReviewException {
    param([string] $Reason, [string] $Detail)
    return [System.InvalidOperationException]::new("BLOCK: Antigravity public-review reason=$Reason; $Detail")
}

function Test-PathIsOrContainsReparsePoint {
    param([string] $Path)
    try {
        $rootItem = Get-Item -LiteralPath $Path -Force
        if (($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { return $true }
        $nested = Get-ChildItem -LiteralPath $Path -Force -Recurse -ErrorAction Stop | Where-Object {
            ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0
        } | Select-Object -First 1
        return ($null -ne $nested)
    } catch {
        throw (New-PublicReviewException -Reason 'unsafeWorkspace' -Detail "nao foi possivel inspecionar reparse points em '$Path': $($_.Exception.Message)")
    }
}

function Get-WorkspaceAncestorDiagnostics {
    param([string] $Path)
    $repo = $false
    $kb = $false
    $cursor = [System.IO.DirectoryInfo]::new($Path)
    while ($null -ne $cursor) {
        if (Test-Path -LiteralPath (Join-Path $cursor.FullName '.git')) { $repo = $true }
        if ((Test-Path -LiteralPath (Join-Path $cursor.FullName 'ObjetosDaKbEmXml') -PathType Container) -or
            (Test-Path -LiteralPath (Join-Path $cursor.FullName 'KbIntelligence') -PathType Container)) {
            $kb = $true
        }
        $cursor = $cursor.Parent
    }
    return [pscustomobject]@{ insideRepository = $repo; insideParallelKb = $kb }
}

function Get-DescendantProcessMap {
    # Devolve PID -> hora de criacao. Raiz com hora conhecida so vale se o PID ainda for o mesmo
    # processo (ou ja tiver terminado): PID reaproveitado pelo SO nao pode puxar processo alheio.
    param([System.Collections.IDictionary] $Roots)
    $all = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $null -ne $_.CreationDate })
    $live = @{}
    foreach ($p in $all) { $live[[int]$p.ProcessId] = [datetime]$p.CreationDate }
    $known = @{}
    foreach ($rootId in @($Roots.Keys)) {
        $rootCreated = $Roots[$rootId]
        if ($null -eq $rootCreated) { $rootCreated = if ($live.ContainsKey([int]$rootId)) { $live[[int]$rootId] } else { [datetime]::MinValue } }
        elseif ($live.ContainsKey([int]$rootId) -and $live[[int]$rootId] -ne $rootCreated) { continue }
        $known[[int]$rootId] = $rootCreated
    }
    $found = @{}
    $changed = $true
    while ($changed) {
        $changed = $false
        foreach ($p in $all) {
            $pidValue = [int]$p.ProcessId
            $parentId = [int]$p.ParentProcessId
            if ($known.ContainsKey($parentId) -and -not $known.ContainsKey($pidValue) -and -not $Roots.Contains($pidValue) -and
                $live[$pidValue] -ge $known[$parentId]) {
                $known[$pidValue] = $live[$pidValue]
                $found[$pidValue] = $live[$pidValue]
                $changed = $true
            }
        }
    }
    return $found
}

function Get-ObservedProcess {
    # Devolve o processo somente se o PID ainda pertence ao que foi observado.
    param([int] $Id, [datetime] $CreatedAt)
    $candidate = Get-Process -Id $Id -ErrorAction SilentlyContinue
    if ($null -eq $candidate) { return $null }
    try { $sameProcess = [math]::Abs(($candidate.StartTime - $CreatedAt).TotalMilliseconds) -lt 50 } catch { $sameProcess = $false }
    if ($sameProcess) { return $candidate }
    return $null
}

function Get-DeniedActionNames {
    param($Envelope)
    $deniedProp = $Envelope.PSObject.Properties['denied_actions']
    if ($null -eq $deniedProp -or $null -eq $deniedProp.Value) { return }
    foreach ($denied in @($deniedProp.Value)) {
        $actionProp = if ($null -ne $denied) { $denied.PSObject.Properties['action'] } else { $null }
        if ($null -ne $actionProp -and -not [string]::IsNullOrWhiteSpace([string]$actionProp.Value)) { [string]$actionProp.Value } else { 'unknown' }
    }
}

function Write-PublicReviewReceipt {
    param([System.Collections.IDictionary] $Receipt)
    if ([string]::IsNullOrWhiteSpace($ReceiptPath)) { return }
    $receiptFull = [System.IO.Path]::GetFullPath($ReceiptPath)
    $parent = Split-Path -Parent $receiptFull
    if ($parent) { [void][System.IO.Directory]::CreateDirectory($parent) }
    $tmpReceipt = "$receiptFull.tmp-$([guid]::NewGuid().ToString('N'))"
    try {
        $Receipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $tmpReceipt -Encoding utf8NoBOM
        Move-Item -LiteralPath $tmpReceipt -Destination $receiptFull -Force
    } finally {
        Remove-Item -LiteralPath $tmpReceipt -Force -ErrorAction SilentlyContinue
    }
}

$out = New-TemporaryFile
$err = New-TemporaryFile
$req = New-TemporaryFile
$runner = [System.IO.Path]::ChangeExtension((New-TemporaryFile).FullName, '.ps1')

try {
    if ($PSCmdlet.ParameterSetName -eq 'FromFile') {
        if (-not (Test-Path -LiteralPath $MessagePath -PathType Leaf)) {
            throw (New-PublicReviewException -Reason 'invalidOutput' -Detail "-MessagePath nao encontrado: $MessagePath")
        }
        $Message = Get-Content -LiteralPath $MessagePath -Raw -Encoding utf8
    }
    if ([string]::IsNullOrWhiteSpace($Message)) {
        throw (New-PublicReviewException -Reason 'invalidOutput' -Detail 'prompt vazio')
    }
    if ($Message.Length -gt $MaxArgvPromptChars) {
        throw (New-PublicReviewException -Reason 'inputTooLarge' -Detail "prompt com $($Message.Length) caracteres excede a margem de $MaxArgvPromptChars; o perfil omite sem truncar")
    }
    # Depois do guard: o teto vale para o prompt do chamador; o aviso cabe na folga ate ~32 KB.
    $Message = "$NoToolsNotice $Message"
    # No argv do Windows cada aspa, e cada barra invertida logo antes dela, ocupa um caractere a mais.
    $escapedLength = 2 * $Message.Length - ($Message -replace '\\*"', '').Length
    if ($escapedLength -gt $MaxEscapedArgvChars) {
        throw (New-PublicReviewException -Reason 'inputTooLarge' -Detail "prompt ocupa $escapedLength caracteres com aviso e escape de aspas, acima de $MaxEscapedArgvChars; o perfil omite sem truncar")
    }
    if ($PSBoundParameters.ContainsKey('Cd')) {
        throw (New-PublicReviewException -Reason 'unsafeWorkspace' -Detail '-Cd e recusado; public-review cria scratch cwd proprio')
    }

    try {
        $exe = Resolve-AntigravityExe -Override $AntigravityExe
    } catch {
        throw (New-PublicReviewException -Reason 'cliMissing' -Detail $_.Exception.Message)
    }
    try {
        $cliVersion = Get-AntigravityCliVersion -AntigravityExe $exe
    } catch {
        throw (New-PublicReviewException -Reason 'cliMissing' -Detail "nao foi possivel obter agy --version: $($_.Exception.Message)")
    }

    if ($ScratchPath) {
        if (-not (Test-Path -LiteralPath $ScratchPath -PathType Container)) {
            throw (New-PublicReviewException -Reason 'unsafeWorkspace' -Detail "scratch de teste nao existe: $ScratchPath")
        }
        $scratch = (Resolve-Path -LiteralPath $ScratchPath).Path
    } else {
        $scratchRoot = Join-Path ([System.IO.Path]::GetTempPath()) 'xpz-agy-public-review'
        [void][System.IO.Directory]::CreateDirectory($scratchRoot)
        $scratch = Join-Path $scratchRoot ([guid]::NewGuid().ToString('N'))
        [void][System.IO.Directory]::CreateDirectory($scratch)
        $scratchOwned = $true
    }

    $itemsBefore = @(Get-ChildItem -LiteralPath $scratch -Force -ErrorAction Stop)
    $scratchWasEmpty = ($itemsBefore.Count -eq 0)
    $workspaceDiagnostics.hasGit = [bool](@(Get-ChildItem -LiteralPath $scratch -Force -Recurse -ErrorAction Stop | Where-Object { $_.Name -eq '.git' }).Count -gt 0)
    $workspaceDiagnostics.hasReparsePoint = Test-PathIsOrContainsReparsePoint -Path $scratch
    $ancestor = Get-WorkspaceAncestorDiagnostics -Path $scratch
    $workspaceDiagnostics.insideRepository = [bool]$ancestor.insideRepository
    $workspaceDiagnostics.insideParallelKb = [bool]$ancestor.insideParallelKb
    if (-not $scratchWasEmpty -or $workspaceDiagnostics.hasGit -or $workspaceDiagnostics.hasReparsePoint -or
        $workspaceDiagnostics.insideRepository -or $workspaceDiagnostics.insideParallelKb) {
        throw (New-PublicReviewException -Reason 'unsafeWorkspace' -Detail "scratch recusado (empty=$scratchWasEmpty git=$($workspaceDiagnostics.hasGit) reparse=$($workspaceDiagnostics.hasReparsePoint) repo=$($workspaceDiagnostics.insideRepository) kb=$($workspaceDiagnostics.insideParallelKb))")
    }

    $profileHome = Join-Path $scratch 'profile'
    $appData = Join-Path $profileHome 'AppData\Roaming'
    $localAppData = Join-Path $profileHome 'AppData\Local'
    $childTemp = Join-Path $scratch 'temp'
    $xdgConfig = Join-Path $profileHome '.config'
    $xdgData = Join-Path $profileHome '.local\share'
    $xdgCache = Join-Path $profileHome '.cache'
    foreach ($dir in @($profileHome, $appData, $localAppData, $childTemp, $xdgConfig, $xdgData, $xdgCache)) {
        [void][System.IO.Directory]::CreateDirectory($dir)
    }

    $rawModel = $Model.Trim()
    if ($rawModel -like 'antigravity/*') { $rawModel = ($rawModel -split '/', 2)[1].Trim() }
    if ([string]::IsNullOrWhiteSpace($rawModel)) { $rawModel = 'gemini-3.6-flash-high' }

    $request = [ordered]@{
        exe = $exe; prompt = $Message; model = $rawModel; mode = $Mode; timeoutSec = $TimeoutSec
        stdoutPath = $out.FullName; stderrPath = $err.FullName
    }
    $request | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $req.FullName -Encoding utf8NoBOM

    @'
param([Parameter(Mandatory)][string]$RequestPath)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$req = Get-Content -LiteralPath $RequestPath -Raw -Encoding utf8 | ConvertFrom-Json
$agyArgs = @(
    '-p', [string]$req.prompt,
    '--mode', [string]$req.mode,
    '--output-format', 'json',
    '--print-timeout', "$([string]$req.timeoutSec)s",
    '--model', [string]$req.model
)
$null | & ([string]$req.exe) @agyArgs 1> ([string]$req.stdoutPath) 2> ([string]$req.stderrPath)
exit $LASTEXITCODE
'@ | Set-Content -LiteralPath $runner -Encoding utf8NoBOM

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = 'pwsh'
    $psi.ArgumentList.Add('-NoProfile')
    $psi.ArgumentList.Add('-File')
    $psi.ArgumentList.Add($runner)
    $psi.ArgumentList.Add($req.FullName)
    $psi.WorkingDirectory = $scratch
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $redirectedEnvironment = [ordered]@{
        USERPROFILE = $profileHome; HOME = $profileHome; APPDATA = $appData; LOCALAPPDATA = $localAppData
        TEMP = $childTemp; TMP = $childTemp; XDG_CONFIG_HOME = $xdgConfig; XDG_DATA_HOME = $xdgData
        XDG_CACHE_HOME = $xdgCache; ANTIGRAVITY_HOME = (Join-Path $profileHome '.antigravity')
        AGY_HOME = (Join-Path $profileHome '.agy')
    }
    foreach ($entry in $redirectedEnvironment.GetEnumerator()) { $psi.Environment[$entry.Key] = [string]$entry.Value }

    $proc = [System.Diagnostics.Process]::Start($psi)
    $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSec)
    $timedOut = $false
    while (-not $proc.HasExited) {
        try {
            $seen = Get-DescendantProcessMap -Roots @{ $proc.Id = $null }
            foreach ($id in @($seen.Keys)) { $observedDescendants[$id] = $seen[$id] }
        } catch {
            $descendantEnumerationFailed = $true
        }
        if ([DateTime]::UtcNow -ge $deadline) {
            $timedOut = $true
            # Matar descendentes (agy) primeiro e deixar o runner flushar 1>/2> nos
            # arquivos temporarios; so entao Kill do runner se ainda vivo.
            try {
                foreach ($id in @((Get-DescendantProcessMap -Roots @{ $proc.Id = $null }).Keys)) {
                    try { Stop-Process -Id $id -Force -ErrorAction Stop } catch { }
                }
            } catch { }
            try { [void]$proc.WaitForExit(10000) } catch { }
            if (-not $proc.HasExited) {
                try { $proc.Kill($true) } catch { }
                try { [void]$proc.WaitForExit(10000) } catch { }
            }
            Start-Sleep -Milliseconds 200
            break
        }
        Start-Sleep -Milliseconds 100
    }
    if (-not $timedOut) { $proc.WaitForExit() }

    $stdoutText = Get-Content -LiteralPath $out.FullName -Raw -ErrorAction SilentlyContinue
    $stderrText = Get-Content -LiteralPath $err.FullName -Raw -ErrorAction SilentlyContinue
    $raw = Get-AntigravityClassificationRaw -StdoutText $stdoutText -StderrText $stderrText

    if ($timedOut) {
        $resolved = Resolve-AntigravityPublicReviewFailureReason -Raw $raw
        if ($null -ne $resolved) {
            throw (New-PublicReviewException -Reason $resolved.Reason -Detail $resolved.Detail)
        }
        throw (New-PublicReviewException -Reason 'timeout' -Detail "limite de $($TimeoutSec)s atingido; arvore do processo foi encerrada")
    }

    if ($proc.ExitCode -ne 0) {
        $errorField = $null
        if (-not [string]::IsNullOrWhiteSpace($stdoutText)) {
            try {
                $errJson = $stdoutText | ConvertFrom-Json
                $deniedActions = @(Get-DeniedActionNames -Envelope $errJson)
                if ($errJson.PSObject.Properties['error']) {
                    $errorField = Normalize-AntigravityErrorField -ErrorField $errJson.error
                }
            } catch { }
        }
        $resolved = if ($null -ne $errorField) {
            Resolve-AntigravityPublicReviewFailureReason -Raw $raw -ErrorField $errorField
        } else {
            Resolve-AntigravityPublicReviewFailureReason -Raw $raw
        }
        if ($null -ne $resolved) {
            throw (New-PublicReviewException -Reason $resolved.Reason -Detail $resolved.Detail)
        }
        $errMsg = Get-AntigravityErrorMessage -StdoutText $stdoutText -StderrText $stderrText
        if ([string]::IsNullOrWhiteSpace($errMsg)) { $errMsg = "processo finalizado com codigo $($proc.ExitCode)" }
        throw (New-PublicReviewException -Reason 'processFailure' -Detail $errMsg)
    }
    if ([string]::IsNullOrWhiteSpace($stdoutText)) {
        $resolved = Resolve-AntigravityPublicReviewFailureReason -Raw $raw
        if ($null -ne $resolved) {
            throw (New-PublicReviewException -Reason $resolved.Reason -Detail $resolved.Detail)
        }
        throw (New-PublicReviewException -Reason 'invalidOutput' -Detail 'CLI retornou stdout vazio')
    }

    try { $jsonResp = $stdoutText | ConvertFrom-Json } catch {
        $resolved = Resolve-AntigravityPublicReviewFailureReason -Raw $raw
        if ($null -ne $resolved) {
            throw (New-PublicReviewException -Reason $resolved.Reason -Detail $resolved.Detail)
        }
        throw (New-PublicReviewException -Reason 'invalidOutput' -Detail 'CLI nao retornou o envelope JSON exigido')
    }
    $deniedActions = @(Get-DeniedActionNames -Envelope $jsonResp)
    $respStatus = [string]$jsonResp.status
    $responseText = [string]$jsonResp.response
    if ($respStatus -ne 'SUCCESS') {
        $reportedError = $null
        if ($jsonResp.PSObject.Properties['error']) {
            $reportedError = Normalize-AntigravityErrorField -ErrorField $jsonResp.error
        }
        $resolved = if ($null -ne $reportedError) {
            Resolve-AntigravityPublicReviewFailureReason -Raw $raw -ErrorField $reportedError
        } else {
            Resolve-AntigravityPublicReviewFailureReason -Raw $raw
        }
        if ($null -ne $resolved) {
            throw (New-PublicReviewException -Reason $resolved.Reason -Detail $resolved.Detail)
        }
        $detail = if (-not [string]::IsNullOrWhiteSpace($reportedError)) {
            "status '$respStatus': $reportedError"
        } else {
            "status '$respStatus'"
        }
        throw (New-PublicReviewException -Reason 'processFailure' -Detail $detail)
    }
    if ([string]::IsNullOrWhiteSpace($responseText)) {
        if ($deniedActions.Count -gt 0) {
            # Detail fixo: nome de acao aqui poderia casar o padrao de cota do dispatcher.
            throw (New-PublicReviewException -Reason 'toolPermissionDenied' -Detail 'a CLI negou ferramenta e encerrou sem resposta; ver DeniedActions no recibo')
        }
        throw (New-PublicReviewException -Reason 'invalidOutput' -Detail 'envelope SUCCESS sem response utilizavel')
    }
    $responseText = $responseText.Trim()
} catch {
    $executionError = $_.Exception
    if ($executionError.Message -match 'reason=([A-Za-z]+)') { $executionReason = $Matches[1] }
    elseif (-not $executionReason) { $executionReason = 'processFailure' }
} finally {
    if ($null -ne $proc) {
        try { if (-not $proc.HasExited) { $proc.Kill($true) } } catch { $cleanupIssues.Add("runner-kill:$($_.Exception.Message)") }
        try { $proc.Dispose() } catch { $cleanupIssues.Add("runner-dispose:$($_.Exception.Message)") }
    }

    # Filho criado entre a ultima sondagem e a saida do pai fica orfao e escapa da arvore do runner:
    # procurar tambem a partir dos descendentes ja observados.
    try {
        $orphans = Get-DescendantProcessMap -Roots $observedDescendants
        foreach ($id in @($orphans.Keys)) { $observedDescendants[$id] = $orphans[$id] }
    } catch { $descendantEnumerationFailed = $true }

    foreach ($id in @($observedDescendants.Keys)) {
        $child = Get-ObservedProcess -Id $id -CreatedAt $observedDescendants[$id]
        if ($null -ne $child) {
            try { Stop-Process -InputObject $child -Force -ErrorAction Stop } catch { $cleanupIssues.Add("descendant-kill-${id}:$($_.Exception.Message)") }
        }
    }
    Start-Sleep -Milliseconds 100
    $aliveDescendantsAfterCleanup = @($observedDescendants.Keys | Where-Object { $null -ne (Get-ObservedProcess -Id $_ -CreatedAt $observedDescendants[$_]) })
    if ($descendantEnumerationFailed) { $cleanupIssues.Add('descendant-enumeration-failed') }
    if ($aliveDescendantsAfterCleanup.Count -gt 0) { $cleanupIssues.Add('descendants-still-alive') }
    if ($SimulateCleanupFailure -eq 'degraded') { $cleanupIssues.Add('simulated-cleanup-degraded') }
    if ($SimulateCleanupFailure -eq 'failed') { $cleanupIssues.Add('simulated-cleanup-failed') }

    if ($scratchOwned -and $scratch) {
        try { Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction Stop } catch { $cleanupIssues.Add("scratch-remove:$($_.Exception.Message)") }
        $scratchRemoved = -not (Test-Path -LiteralPath $scratch)
        if (-not $scratchRemoved) { $cleanupIssues.Add('scratch-still-present') }
    }
    elseif ($scratch) { $scratchRemoved = $false }

    Remove-Item -LiteralPath $out.FullName, $err.FullName, $req.FullName, $runner -Force -ErrorAction SilentlyContinue
    $endedAt = (Get-Date).ToUniversalTime()
    $cleanupStatus = if ($aliveDescendantsAfterCleanup.Count -gt 0 -or $SimulateCleanupFailure -eq 'failed') { 'failed' } elseif ($cleanupIssues.Count -gt 0) { 'degraded' } else { 'clean' }
    if ($cleanupStatus -ne 'clean' -and -not $executionReason) { $executionReason = 'cleanupIncomplete' }
    $receipt = [ordered]@{
        Kind = 'antigravity-public-review-receipt'; SchemaVersion = 1; Backend = 'antigravity'; Profile = $Profile
        Model = $Model; EffectiveMode = $Mode; CliVersion = $cliVersion; ExpectedCliVersion = $ExpectedCliVersion
        CliVersionMatchesBaseline = ($cliVersion -eq $ExpectedCliVersion); ScratchPath = $scratch
        ScratchOwned = $scratchOwned; ScratchWasEmpty = $scratchWasEmpty; Workspace = $workspaceDiagnostics
        EnvironmentRedirected = $true
        RedirectedEnvironmentKeys = @('USERPROFILE','HOME','APPDATA','LOCALAPPDATA','TEMP','TMP','XDG_CONFIG_HOME','XDG_DATA_HOME','XDG_CACHE_HOME','ANTIGRAVITY_HOME','AGY_HOME')
        KeyringIsolation = 'not-isolated-global-keyring'; CleanupStatus = $cleanupStatus
        CleanupIssues = @($cleanupIssues); AliveDescendantsAfterCleanup = @($aliveDescendantsAfterCleanup)
        ScratchRemoved = $scratchRemoved; ResponseAccepted = ($null -eq $executionError -and $cleanupStatus -ne 'failed')
        DeniedActions = @($deniedActions); Reason = $executionReason; StartedAtUtc = $startedAt.ToString('yyyy-MM-ddTHH:mm:ssZ')
        EndedAtUtc = $endedAt.ToString('yyyy-MM-ddTHH:mm:ssZ')
    }
    try { Write-PublicReviewReceipt -Receipt $receipt } catch {
        if ($null -eq $executionError) { $executionError = New-PublicReviewException -Reason 'cleanupIncomplete' -Detail "falha ao gravar recibo: $($_.Exception.Message)" }
    }
    if ($cleanupStatus -eq 'failed' -and $null -eq $executionError) {
        $executionError = New-PublicReviewException -Reason 'cleanupIncomplete' -Detail 'processos descendentes permaneceram vivos apos limpeza best-effort'
    }
}

if ($null -ne $executionError) { throw $executionError }
return $responseText
