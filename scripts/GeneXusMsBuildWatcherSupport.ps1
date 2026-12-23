#requires -Version 7.4
Set-StrictMode -Version Latest

function New-GeneXusMsBuildWatcherContext {
    param([bool]$StartWatcherRequested)

    return [ordered]@{
        startWatcherRequested = $StartWatcherRequested
        watcherLaunched       = $false
        watcherPid            = $null
        watcherMonitorLogPath = $null
        watcherScriptPath     = $null
        watcherLaunchError    = $null
    }
}

function Test-GeneXusMsBuildWatcherParameters {
    param(
        [bool]$StartWatcherRequested,
        [string]$MonitorLogPath
    )

    if ($StartWatcherRequested -and [string]::IsNullOrWhiteSpace($MonitorLogPath)) {
        return [ordered]@{
            ok       = $false
            causeId  = 'watcher-sem-monitor-log'
            reason   = '-StartWatcher requer -MonitorLogPath. Forneca o caminho do log do monitor para que watcher e execucao MSBuild possam ser conectados.'
            summary  = '-StartWatcher requer -MonitorLogPath. Execute novamente informando -MonitorLogPath com o caminho do log do monitor.'
        }
    }

    return [ordered]@{
        ok       = $true
        causeId  = $null
        reason   = $null
        summary  = $null
    }
}

function Add-GeneXusMsBuildWatcherWarning {
    param([string]$Message)

    if (Get-Command -Name Add-WarningMessage -ErrorAction SilentlyContinue) {
        Add-WarningMessage -Message $Message
        return
    }

    Write-Warning $Message
}

function Add-GeneXusMsBuildWatcherTrace {
    param([string]$Message)

    if (Get-Command -Name Add-StrategyTrace -ErrorAction SilentlyContinue) {
        Add-StrategyTrace -Message $Message
    }
}

# Citacao de um argumento pela regra de CommandLineToArgvW (CRT do Windows).
# Valor vazio vira "" (senao some ao juntar a linha). Valor sem espaco/tabulacao nem aspa
# sai como esta. Caso contrario: envolve em aspas, dobra as barras que precedem uma aspa
# e as barras finais, e escapa cada aspa interna com \.
function ConvertTo-GeneXusMsBuildWatcherProcessArgument {
    param([string]$Value)

    if ([string]::IsNullOrEmpty($Value)) { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $r = $Value -replace '(\\*)"', '$1$1\"'
    $r = $r -replace '(\\+)$', '$1$1'
    return '"' + $r + '"'
}

# Junta uma lista de argumentos numa unica linha, citando cada item. Usada pelos lancadores
# de MSBuild e pelo watcher como argumento de Start-Process -ArgumentList (que nao cita
# array). Nao decide nada sobre o processo: so monta a linha.
function ConvertTo-GeneXusProcessArgumentLine {
    param([object[]]$Arguments)

    return (@($Arguments) | ForEach-Object { ConvertTo-GeneXusMsBuildWatcherProcessArgument -Value ([string]$_) }) -join ' '
}

function Start-GeneXusMsBuildWatcherProcess {
    param(
        [System.Collections.Specialized.OrderedDictionary]$WatcherContext,
        [string]$ScriptsDirectory,
        [string]$LogFilePath,
        [string]$MonitorLogFilePath,
        [int]$IntervalSeconds,
        [int]$SilenceThresholdSeconds
    )

    # O watcher roda em outro processo, sem os PSDrives nem a localizacao deste: recebe o caminho
    # absoluto em disco. Sem resolucao, segue o texto original e a falha aparece como hoje.
    $resolvedMonitorLogPath = Resolve-GeneXusMsBuildMonitorLogPath -MonitorLogFilePath $MonitorLogFilePath
    if ($null -ne $resolvedMonitorLogPath) { $MonitorLogFilePath = $resolvedMonitorLogPath }

    $watcherScript = Join-Path $ScriptsDirectory 'Watch-GeneXusMsBuildLog.ps1'
    $WatcherContext['watcherScriptPath'] = $watcherScript
    $WatcherContext['watcherMonitorLogPath'] = $MonitorLogFilePath

    if (-not (Test-Path -LiteralPath $watcherScript -PathType Leaf)) {
        Add-GeneXusMsBuildWatcherWarning -Message ('Watch-GeneXusMsBuildLog.ps1 nao localizado em: {0}. Watcher nao iniciado.' -f $watcherScript)
        $WatcherContext['watcherLaunchError'] = 'script nao localizado'
        return
    }

    try {
        $watchArgs = @(
            '-NoExit', '-NoProfile',
            '-File', $watcherScript,
            '-ProcessId', $PID,
            '-LogPath', $LogFilePath,
            '-MonitorLog', $MonitorLogFilePath,
            '-IntervalSeconds', $IntervalSeconds,
            '-SilenceThresholdSeconds', $SilenceThresholdSeconds
        )
        $watchProc = Start-Process pwsh -ArgumentList (ConvertTo-GeneXusProcessArgumentLine -Arguments $watchArgs) -PassThru
        $WatcherContext['watcherLaunched'] = $true
        $WatcherContext['watcherPid'] = $watchProc.Id
        Add-GeneXusMsBuildWatcherTrace -Message ('Watcher iniciado automaticamente: PID={0}, script={1}' -f $watchProc.Id, $watcherScript)
    } catch {
        Add-GeneXusMsBuildWatcherWarning -Message ('Falha ao iniciar watcher: {0}. A continuidade sem watcher segue a politica do wrapper chamador.' -f $_.Exception.Message)
        $WatcherContext['watcherLaunchError'] = $_.Exception.Message
    }
}

function Get-GeneXusMsBuildNowIso {
    return [DateTime]::Now.ToString('yyyy-MM-ddTHH:mm:sszzz')
}

function Get-GeneXusMsBuildDurationSeconds {
    param([string]$StartIso, [string]$EndIso)

    if ([string]::IsNullOrWhiteSpace($StartIso) -or [string]::IsNullOrWhiteSpace($EndIso)) {
        return $null
    }

    return [int]([DateTime]::Parse($EndIso) - [DateTime]::Parse($StartIso)).TotalSeconds
}

function Wait-GeneXusMsBuildWatcherDrain {
    param(
        [string]$MonitorLogPath,
        [int]$Seconds = 6
    )

    if (-not [string]::IsNullOrWhiteSpace($MonitorLogPath)) {
        Start-Sleep -Seconds $Seconds
    }
}

function Get-GeneXusMsBuildWatcherPhaseTimings {
    param([string]$MonitorLogPath)

    if ([string]::IsNullOrWhiteSpace($MonitorLogPath) -or
        -not (Test-Path -LiteralPath $MonitorLogPath -PathType Leaf)) {
        return @()
    }
    # FileStream resolve relativo pelo diretorio do processo, nao pela localizacao do PowerShell.
    $fullPath = Resolve-GeneXusMsBuildMonitorLogPath -MonitorLogFilePath $MonitorLogPath
    if ($null -eq $fullPath) { return @() }

    try {
        $lines = [System.Collections.Generic.List[string]]::new()
        $fs = [System.IO.FileStream]::new(
            $fullPath,
            [System.IO.FileMode]::Open,
            [System.IO.FileAccess]::Read,
            [System.IO.FileShare]::ReadWrite
        )
        $reader = [System.IO.StreamReader]::new($fs, [System.Text.Encoding]::UTF8)
        try {
            $line = $reader.ReadLine()
            while ($null -ne $line) {
                [void]$lines.Add($line)
                $line = $reader.ReadLine()
            }
        } finally {
            $reader.Dispose()
            $fs.Dispose()
        }

        $starts = [ordered]@{}
        $phases = [System.Collections.ArrayList]::new()

        foreach ($line in $lines) {
            if ($line -match '^\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\]\s+={3,}\s+(.+?)\s+(iniciado|terminado)\s+={3,}') {
                $ts = $Matches[1]
                $rawName = $Matches[2].Trim()
                $normName = $rawName -replace '\s+', ''
                $state = $Matches[3]
                if ($state -eq 'iniciado') {
                    $starts[$normName] = @{ ts = $ts; rawName = $rawName }
                } elseif ($state -eq 'terminado' -and $starts.Contains($normName)) {
                    [void]$phases.Add([ordered]@{
                        name            = $rawName
                        start           = $starts[$normName].ts
                        end             = $ts
                        durationSeconds = Get-GeneXusMsBuildDurationSeconds -StartIso $starts[$normName].ts -EndIso $ts
                    })
                    $starts.Remove($normName)
                }
            }
        }

        return @($phases)
    } catch {
        Add-GeneXusMsBuildWatcherWarning -Message ('Get-GeneXusMsBuildWatcherPhaseTimings falhou: {0}' -f $_.Exception.Message)
        return @()
    }
}

function Get-GeneXusMsBuildTimingSection {
    param(
        [System.Collections.Specialized.OrderedDictionary]$TimingLog,
        [string]$MonitorLogPath
    )

    $scriptEnd = Get-GeneXusMsBuildNowIso
    Wait-GeneXusMsBuildWatcherDrain -MonitorLogPath $MonitorLogPath

    return [ordered]@{
        scriptStart            = $TimingLog['scriptStart']
        probeStart             = $TimingLog['probeStart']
        probeEnd               = $TimingLog['probeEnd']
        probeDurationSeconds   = Get-GeneXusMsBuildDurationSeconds -StartIso $TimingLog['probeStart'] -EndIso $TimingLog['probeEnd']
        msbuildStart           = $TimingLog['msbuildStart']
        msbuildEnd             = $TimingLog['msbuildEnd']
        msbuildDurationSeconds = Get-GeneXusMsBuildDurationSeconds -StartIso $TimingLog['msbuildStart'] -EndIso $TimingLog['msbuildEnd']
        scriptEnd              = $scriptEnd
        totalDurationSeconds   = Get-GeneXusMsBuildDurationSeconds -StartIso $TimingLog['scriptStart'] -EndIso $scriptEnd
        phases                 = @(Get-GeneXusMsBuildWatcherPhaseTimings -MonitorLogPath $MonitorLogPath)
    }
}

function Resolve-GeneXusMsBuildMonitorLogPath {
    # Caminho absoluto em disco do log do monitor, relativo ao local do PowerShell, ou $null
    # quando nao resolve (unidade inexistente, provedor que nao e de arquivos, texto invalido).
    param([string]$MonitorLogFilePath)

    $provider = $null
    $drive = $null
    try {
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($MonitorLogFilePath, [ref]$provider, [ref]$drive)
    } catch {
        return $null
    }
    if ($null -eq $provider -or $provider.Name -ne 'FileSystem') { return $null }
    return $fullPath
}

function Get-GeneXusMsBuildMonitorLogLength {
    # Tamanho atual do log do monitor (0 se nao existir). O watcher grava em modo append;
    # medir antes de abri-lo separa o cabecalho desta execucao dos anteriores.
    param([string]$MonitorLogFilePath)

    $fullPath = Resolve-GeneXusMsBuildMonitorLogPath -MonitorLogFilePath $MonitorLogFilePath
    if (-not [System.IO.File]::Exists($fullPath)) { return [long]0 }
    return [long][System.IO.FileInfo]::new($fullPath).Length
}

# Confirma que o watcher concluiu a inicializacao: o cabecalho com o PID deste processo aparece
# no trecho novo do log do monitor. Processo vivo nao serve de prova, porque a janela e aberta
# com -NoExit e sobrevive a falha do script. Uso opt-in: hoje so a importacao real exige.
# Grava watcherReady no contexto e, na falha, watcherLaunchError. Devolve $true/$false.
function Wait-GeneXusMsBuildWatcherReady {
    param(
        [System.Collections.Specialized.OrderedDictionary]$WatcherContext,
        [string]$MonitorLogFilePath,
        [long]$InitialLength = 0,
        [int]$TimeoutSeconds = 20
    )

    $WatcherContext['watcherReady'] = $false
    if (-not [bool]$WatcherContext['watcherLaunched']) { return $false }

    $fullPath = Resolve-GeneXusMsBuildMonitorLogPath -MonitorLogFilePath $MonitorLogFilePath
    if ($null -eq $fullPath) {
        $WatcherContext['watcherLaunchError'] = 'caminho do log do monitor nao resolve para arquivo em disco: {0}' -f $MonitorLogFilePath
        return $false
    }
    $headerPattern = 'ProcessId\s+: {0}\b' -f $PID
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($true) {
        # Estado do processo lido antes do log: cabecalho gravado ate o encerramento ainda e visto.
        $processAlive = $null -ne (Get-Process -Id ([int]$WatcherContext['watcherPid']) -ErrorAction SilentlyContinue)
        $newText = ''
        if ([System.IO.File]::Exists($fullPath)) {
            try {
                $stream = [System.IO.FileStream]::new($fullPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                try {
                    [void]$stream.Seek($InitialLength, [System.IO.SeekOrigin]::Begin)
                    $newText = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::UTF8).ReadToEnd()
                } finally {
                    $stream.Dispose()
                }
            } catch {
                # Arquivo indisponivel: nova tentativa ate o limite.
                $newText = ''
            }
        }
        if (-not $processAlive) {
            $WatcherContext['watcherLaunchError'] = 'processo do watcher encerrou logo apos a abertura'
            return $false
        }
        if ($newText -match $headerPattern) {
            $WatcherContext['watcherReady'] = $true
            Add-GeneXusMsBuildWatcherTrace -Message ('Inicializacao do watcher confirmada em {0:N1}s.' -f $stopwatch.Elapsed.TotalSeconds)
            return $true
        }
        if ($stopwatch.Elapsed.TotalSeconds -ge $TimeoutSeconds) {
            $WatcherContext['watcherLaunchError'] = 'watcher aberto, mas sem confirmar inicializacao em {0}s no log {1}' -f $TimeoutSeconds, $fullPath
            return $false
        }
        Start-Sleep -Milliseconds 100
    }
}
