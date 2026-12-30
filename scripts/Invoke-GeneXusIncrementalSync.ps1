#requires -Version 7.4

<#
.SYNOPSIS
Orquestrador da sincronizacao incremental (Rodada 3) com sync-state.json e trava persistente de rename.

.DESCRIPTION
Coordena: leitura/validacao de sync-state.json -> checagem da trava persistente pendingRenames[]
(N objetos) -> captura de TimestampFim (UTC antes da selecao) -> listagem viva da KB -> deteccao
de rename (gravando pendingRenames[] atomicamente e travando imediatamente!) -> export seletivo
com -DependencyType None -ReferenceType None e conferencia de GUID antes de Publish-XpzForSync ->
sync com -CaseSensitiveContentCompare (-ceq) e -ExpectedItems canonicos -> rebuild do indice ->
re-verificacao de janela estavel -> recibo estruturado e avanco atomico de lastConfirmedTimestampUtc.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$KbPath,

    [Parameter(Mandatory = $true)]
    [string]$ParallelKbRoot,

    [Parameter(Mandatory = $true)]
    [string]$WorkingDirectory,

    [Parameter(Mandatory = $true)]
    [string]$LogPath,

    [string]$GeneXusDir,

    [string]$MsBuildPath,

    [string]$CscPath,

    [string]$VersionName,

    [string]$EnvironmentName,

    [string]$CatalogOverridePath,

    [string]$PhysicalKbId,

    [string]$BootstrapFromTimestampUtc,

    [switch]$BootstrapExportAll,

    [string]$ApprovedOlderOverwritePath,

    [string]$ApprovedSdtItemGuidChurnPath,

    [switch]$AllowTimestampRegression,

    [switch]$ResumePendingAttempt,

    [switch]$DiscardPendingAttempt,

    [switch]$FullScan,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $PSCommandPath

$utf8NoBomSupport = Join-Path $scriptDir 'Utf8NoBomEncodingSupport.ps1'
. $utf8NoBomSupport

$atomicSupport = Join-Path $scriptDir 'XpzAtomicTextWriteSupport.ps1'
. $atomicSupport

$protectedAreaSupport = Join-Path $scriptDir 'XpzProtectedAreaSupport.ps1'
. $protectedAreaSupport

$catalogSupport = Join-Path $scriptDir 'GeneXusObjectTypeCatalogSupport.ps1'
. $catalogSupport

$logPathSupport = Join-Path $scriptDir 'GeneXusMsBuildLogPathSupport.ps1'
. $logPathSupport

$pythonSupport = Join-Path $scriptDir 'GeneXusPythonPrerequisite.ps1'
. $pythonSupport

$resolvedParallelKbRoot = [System.IO.Path]::GetFullPath($ParallelKbRoot)
$resolvedKbPath = [System.IO.Path]::GetFullPath($KbPath)
$resolvedWorkingDir = [System.IO.Path]::GetFullPath($WorkingDirectory)
$resolvedLogPath = [System.IO.Path]::GetFullPath($LogPath)

$logPathRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath $resolvedLogPath
if ($logPathRejection.rejected) {
    $errJson = ([ordered]@{
        status = 'blocked'
        exitCode = 50
        stage = 'log-path-is-directory'
        blockingReasons = @([string]$logPathRejection.reason)
    } | ConvertTo-Json -Depth 6)
    Write-Output $errJson
    exit 50
}
$syncStatePath = Join-Path $resolvedParallelKbRoot 'sync-state.json'
$kbSourceMetadataPath = Join-Path $resolvedParallelKbRoot 'kb-source-metadata.md'
$acervoPath = Join-Path $resolvedParallelKbRoot 'ObjetosDaKbEmXml'
$indexPath = Join-Path $resolvedParallelKbRoot 'KbIntelligence\kb-intelligence.sqlite'
$inboxPath = Join-Path $resolvedParallelKbRoot 'XpzExportadosParaSincronizacao'
$archiveDirPath = Join-Path $resolvedParallelKbRoot 'XpzJaSincronizados'
$tempDirForState = Join-Path $resolvedParallelKbRoot 'Temp'

$normLogPath = [System.IO.Path]::GetFullPath($resolvedLogPath)
$protectedExactFiles = @(
    @{ Name = 'sync-state.json'; Path = [System.IO.Path]::GetFullPath($syncStatePath) },
    @{ Name = 'kb-source-metadata.md'; Path = [System.IO.Path]::GetFullPath($kbSourceMetadataPath) },
    @{ Name = 'KbIntelligence\kb-intelligence.sqlite'; Path = [System.IO.Path]::GetFullPath($indexPath) }
)
foreach ($pf in $protectedExactFiles) {
    if ($normLogPath.Equals($pf.Path, [System.StringComparison]::OrdinalIgnoreCase)) {
        $errJson = ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'log-path-collides-sync-state'
            blockingReasons = @("-LogPath nao pode apontar para o arquivo protegido $($pf.Name): $resolvedLogPath")
        } | ConvertTo-Json -Depth 6)
        Write-Output $errJson
        exit 46
    }
}
$protectedManagedDirs = @(
    @{ Name = 'ObjetosDaKbEmXml'; Path = [System.IO.Path]::GetFullPath($acervoPath).TrimEnd('\') },
    @{ Name = 'XpzExportadosParaSincronizacao'; Path = [System.IO.Path]::GetFullPath($inboxPath).TrimEnd('\') },
    @{ Name = 'XpzJaSincronizados'; Path = [System.IO.Path]::GetFullPath($archiveDirPath).TrimEnd('\') }
)
foreach ($pd in $protectedManagedDirs) {
    if ($normLogPath.Equals($pd.Path, [System.StringComparison]::OrdinalIgnoreCase) -or
        $normLogPath.StartsWith($pd.Path + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        $errJson = ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'log-path-inside-managed-dir'
            blockingReasons = @("-LogPath nao pode apontar para a pasta gerenciada $($pd.Name) ou arquivo dentro dela: $resolvedLogPath")
        } | ConvertTo-Json -Depth 6)
        Write-Output $errJson
        exit 46
    }
}

# Guarda contra gravacao sob Program Files (x86) antes de criar qualquer diretorio ou arquivo
$pf86Prefix = ${env:ProgramFiles(x86)}
if (-not [string]::IsNullOrWhiteSpace($pf86Prefix)) {
    $normPf86 = [System.IO.Path]::GetFullPath($pf86Prefix).TrimEnd('\') + '\'
    foreach ($checkItem in @(
        @{ Name = 'ParallelKbRoot'; Path = $resolvedParallelKbRoot },
        @{ Name = 'WorkingDirectory'; Path = $resolvedWorkingDir },
        @{ Name = 'LogPath'; Path = $resolvedLogPath }
    )) {
        $normTarget = [System.IO.Path]::GetFullPath($checkItem.Path)
        if ($normTarget.StartsWith($normPf86, [System.StringComparison]::OrdinalIgnoreCase) -or $normTarget.Equals($normPf86.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
            $errJson = ([ordered]@{
                status = 'blocked'
                exitCode = 46
                stage = 'protected-path-blocked'
                blockingReasons = @("$($checkItem.Name) sob Program Files (x86) nao permitido: $($checkItem.Path)")
            } | ConvertTo-Json -Depth 6)
            Write-Output $errJson
            exit 46
        }
    }
}

$effectivePhysicalKbId = if (-not [string]::IsNullOrWhiteSpace($PhysicalKbId)) {
    $PhysicalKbId
} else {
    '{0}|{1}' -f $env:COMPUTERNAME, $resolvedKbPath
}

function Write-ResultJson {
    param(
        [hashtable]$Payload,
        [int]$ExitCode
    )
    $json = $Payload | ConvertTo-Json -Depth 12
    $parent = [System.IO.Path]::GetDirectoryName($resolvedLogPath)
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $parent -Force)
    }
    [System.IO.File]::WriteAllText($resolvedLogPath, $json + "`n", (Get-Utf8NoBomEncoding))
    Write-Output $json
    exit $ExitCode
}

function Save-SyncStateAtomic {
    param([hashtable]$State)
    if (-not (Test-Path -LiteralPath $tempDirForState -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $tempDirForState -Force)
    }
    $State['updatedAtUtc'] = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
    $json = $State | ConvertTo-Json -Depth 12
    [void](Write-XpzTextFileAtomic -Path $syncStatePath -Text ($json + "`n") -TempDir $tempDirForState -ReplaceExisting)
}

function ConvertFrom-JsonSafeHashtable {
    param([string]$JsonText)
    return ($JsonText | ConvertFrom-Json -AsHashtable -Depth 20)
}

function Format-UtcIso {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [System.DateTimeOffset]) {
        return $Value.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
    }
    if ($Value -is [System.DateTime]) {
        return $Value.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
    }
    return [string]$Value
}

function Parse-UtcDateTimeOffset {
    param($Raw)
    if ($null -eq $Raw) { return $null }
    if ($Raw -is [System.DateTimeOffset]) { return $Raw }
    if ($Raw -is [System.DateTime]) {
        return [System.DateTimeOffset]::new($Raw.ToUniversalTime(), [System.TimeSpan]::Zero)
    }
    $str = [string]$Raw
    if ([string]::IsNullOrWhiteSpace($str)) { return $null }
    return [System.DateTimeOffset]::Parse($str, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::RoundtripKind)
}

function Get-WindowIdentityKeys {
    param([AllowEmptyCollection()][object[]]$Objects = @())
    return @(
        @($Objects) | ForEach-Object {
            $g = ([string]$_.guid).Trim().Trim('{', '}').ToLowerInvariant()
            $t = if ($null -ne $_.PSObject.Properties['catalogTypeName'] -and -not [string]::IsNullOrWhiteSpace([string]$_.catalogTypeName)) {
                [string]$_.catalogTypeName
            } elseif ($null -ne $_.PSObject.Properties['sdkTypeName']) {
                [string]$_.sdkTypeName
            } else { '' }
            $n = [string]$_.name
            $ts = Format-UtcIso -Value $_.timestamp
            "$g|$t|$n|$ts"
        } | Sort-Object
    )
}

function Test-WindowIdentityKeysEqual {
    param(
        [AllowEmptyCollection()][string[]]$Left = @(),
        [AllowEmptyCollection()][string[]]$Right = @()
    )
    $l = @($Left)
    $r = @($Right)
    if ($l.Count -ne $r.Count) { return $false }
    for ($i = 0; $i -lt $l.Count; $i++) {
        if ($l[$i] -cne $r[$i]) { return $false }
    }
    return $true
}

function Get-IndexObjectsByGuid {
    param([string]$SqlitePath)
    if (-not (Test-Path -LiteralPath $SqlitePath -PathType Leaf)) {
        throw "Indice KbIntelligence ausente para deteccao de renomeacoes: $SqlitePath"
    }
    $pyCode = @"
import json, sqlite3, sys
conn = sqlite3.connect(sys.argv[1])
rows = conn.execute("SELECT guid, type, name, origin, file_path FROM objects WHERE guid IS NOT NULL AND guid != ''").fetchall()
conn.close()
print(json.dumps([{"guid": r[0], "type": r[1], "name": r[2], "origin": r[3], "file_path": r[4]} for r in rows]))
"@
    $pyInfo = Get-GeneXusPythonExecutable
    if ($null -eq $pyInfo) {
        throw "PREREQUISITO AUSENTE: Python 3.x utilizavel nao encontrado para ler indice KbIntelligence."
    }
    $pyArgs = @()
    if ([string]$pyInfo.Launcher -eq 'py') {
        $pyArgs = @('-3')
    }
    $raw = & $pyInfo.Source @pyArgs -c $pyCode $SqlitePath 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($raw)) {
        throw "Falha ao ler indice KbIntelligence para deteccao de renomeacoes (exit=$LASTEXITCODE): $raw"
    }
    $map = @{}
    foreach ($r in ($raw | ConvertFrom-Json)) {
        $g = ([string]$r.guid).Trim().Trim('{', '}').ToLowerInvariant()
        if (-not [string]::IsNullOrWhiteSpace($g)) {
            if (-not $map.ContainsKey($g)) {
                $map[$g] = @()
            }
            $map[$g] += $r
        }
    }
    return $map
}

function Get-XmlObjectNameByGuid {
    param(
        [string]$XmlPath,
        [string]$ExpectedGuid = ''
    )
    if ([string]::IsNullOrWhiteSpace($XmlPath) -or -not (Test-Path -LiteralPath $XmlPath -PathType Leaf)) {
        return $null
    }
    $normExpected = if (-not [string]::IsNullOrWhiteSpace($ExpectedGuid)) {
        $ExpectedGuid.Trim().Trim('{', '}').ToLowerInvariant()
    } else {
        ''
    }
    $settings = [System.Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Ignore
    $settings.IgnoreComments = $true
    $settings.IgnoreWhitespace = $true
    $reader = $null
    try {
        $reader = [System.Xml.XmlReader]::Create($XmlPath, $settings)
        $sawFirstElement = $false
        while ($reader.Read()) {
            if ($reader.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
            $localName = $reader.LocalName
            if ($localName -eq 'Object') {
                $objName = $reader.GetAttribute('name')
                $objGuid = $reader.GetAttribute('guid')
                if (-not [string]::IsNullOrWhiteSpace($normExpected)) {
                    $normObjGuid = if (-not [string]::IsNullOrWhiteSpace($objGuid)) {
                        $objGuid.Trim().Trim('{', '}').ToLowerInvariant()
                    } else {
                        ''
                    }
                    if ($normObjGuid -eq $normExpected -and -not [string]::IsNullOrWhiteSpace($objName)) {
                        return $objName
                    }
                } elseif (-not [string]::IsNullOrWhiteSpace($objName)) {
                    return $objName
                }
            } elseif (-not $sawFirstElement) {
                $rootName = $reader.GetAttribute('name')
                if ($localName -notin @('ExportFile', 'Objects') -and -not [string]::IsNullOrWhiteSpace($rootName)) {
                    return $rootName
                }
            }
            $sawFirstElement = $true
        }
        return $null
    } catch {
        return $null
    } finally {
        if ($null -ne $reader) {
            $reader.Dispose()
        }
    }
}

function Get-CandidateConsumersForRename {
    param(
        [string]$IndexSqlitePath,
        [string]$OldType,
        [string]$OldName,
        [string]$Root,
        [string]$OverridePath
    )
    $queryScript = Join-Path $scriptDir 'Query-KbIntelligenceIndex.ps1'
    $args = @{
        IndexPath      = $IndexSqlitePath
        Query          = 'who-uses'
        ObjectType     = $OldType
        ObjectName     = $OldName
        Format         = 'json'
        ParallelKbRoot = $Root
    }
    if (-not [string]::IsNullOrWhiteSpace($OverridePath)) {
        $args.CatalogOverridePath = $OverridePath
    }
    $raw = & pwsh -NoProfile -File $queryScript @args 2>&1 | Out-String
    $exit = $LASTEXITCODE
    if ($exit -eq 11) {
        return [ordered]@{ queryable = $false; fullSnapshotRequired = $true; consumers = @(); note = 'QUERY_NOT_SEMANTIC_FOR_TYPE (exit 11)' }
    }
    if ($exit -ne 0) {
        return [ordered]@{ queryable = $false; fullSnapshotRequired = $true; consumers = @(); note = "who-uses falhou (exit $exit)" }
    }
    $parsed = $raw | ConvertFrom-Json
    $consumers = @(
        @($parsed.results) |
            ForEach-Object { '{0}:{1}' -f [string]$_.source_type, [string]$_.source_name } |
            Select-Object -Unique
    )
    return [ordered]@{ queryable = $true; fullSnapshotRequired = $false; consumers = @($consumers); note = $null }
}

function Invoke-ListObjectsCall {
    param(
        [string]$OutLog,
        [string]$TsStart,
        [string]$TsEnd
    )
    $listScript = Join-Path $scriptDir 'Invoke-GeneXusKbListObjects.ps1'
    $args = @{
        KbPath           = $resolvedKbPath
        WorkingDirectory = $resolvedWorkingDir
        LogPath          = $OutLog
        ParallelKbRoot   = $resolvedParallelKbRoot
    }
    if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) { $args.GeneXusDir = $GeneXusDir }
    if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) { $args.MsBuildPath = $MsBuildPath }
    if (-not [string]::IsNullOrWhiteSpace($CscPath)) { $args.CscPath = $CscPath }
    if (-not [string]::IsNullOrWhiteSpace($VersionName)) { $args.VersionName = $VersionName }
    if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) { $args.EnvironmentName = $EnvironmentName }
    if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $args.CatalogOverridePath = $CatalogOverridePath }
    if (-not [string]::IsNullOrWhiteSpace($TsStart)) { $args.TimestampInicio = $TsStart }
    if (-not [string]::IsNullOrWhiteSpace($TsEnd)) { $args.TimestampFim = $TsEnd }

    $raw = & pwsh -NoProfile -File $listScript @args | Out-String
    $exit = $LASTEXITCODE
    if ($exit -ne 0) {
        throw "Invoke-GeneXusKbListObjects.ps1 falhou (exit $exit): $raw"
    }
    return (Get-Content -LiteralPath $OutLog -Raw -Encoding UTF8 | ConvertFrom-Json)
}

$transferAreaMutex = $null
try {
    if (-not (Test-Path -LiteralPath $resolvedWorkingDir -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $resolvedWorkingDir -Force)
    }

    # 1. Trava compartilhada de areas XPZ (mesmo mutex de Open-XpzSyncSession)
    $transferAreaMutex = Enter-XpzTransferAreaLock -ParallelKbRoot $resolvedParallelKbRoot -TimeoutMilliseconds 5000
    if ($null -eq $transferAreaMutex) {
        Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'sync-busy'
            blockingReasons = @('Outro sync ou migracao das areas XPZ esta em andamento nesta pasta paralela.')
        })
    }

    # 2. Caixa de entrada limpa (sem outro XPZ pendente)
    if (-not (Test-Path -LiteralPath $inboxPath -PathType Container)) {
        Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'inbox-missing'
            blockingReasons = @("XpzExportadosParaSincronizacao ausente: $inboxPath")
        })
    }
    $inboxXpz = @(Get-ChildItem -LiteralPath $inboxPath -Filter '*.xpz' -File)

    # 3. Carregar sync-state.json (recusar ausente/corrompido sem bootstrap explicito)
    $stateExists = Test-Path -LiteralPath $syncStatePath -PathType Leaf
    $state = $null
    if ($stateExists) {
        try {
            $stateText = [System.IO.File]::ReadAllText($syncStatePath, [System.Text.Encoding]::UTF8)
            $state = ConvertFrom-JsonSafeHashtable -JsonText $stateText
        } catch {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'sync-state-corrupted'
                blockingReasons = @("sync-state.json ilegivel ou corrompido: $($_.Exception.Message)")
            })
        }
        if ($null -eq $state -or $state['kind'] -ne 'gx-incremental-sync-state' -or [string]::IsNullOrWhiteSpace([string]$state['lastConfirmedTimestampUtc'])) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'sync-state-invalid'
                blockingReasons = @('sync-state.json invalido ou sem lastConfirmedTimestampUtc.')
            })
        }
        try {
            $null = Parse-UtcDateTimeOffset -Raw $state['lastConfirmedTimestampUtc']
            if ($state.Contains('maxTimestampSeenUtc') -and -not [string]::IsNullOrWhiteSpace([string]$state['maxTimestampSeenUtc'])) {
                $null = Parse-UtcDateTimeOffset -Raw $state['maxTimestampSeenUtc']
            }
        } catch {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'sync-state-invalid'
                blockingReasons = @("sync-state.json contem timestamp invalido: $($_.Exception.Message)")
            })
        }
    } elseif ($BootstrapExportAll.IsPresent -and [string]::IsNullOrWhiteSpace($BootstrapFromTimestampUtc)) {
        Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 45
            stage = 'bootstrap-export-all-not-implemented'
            blockingReasons = @('-BootstrapExportAll esta reservado e ainda nao implementa export full neste motor. Informe -BootstrapFromTimestampUtc <ISO-8601-UTC> para o primeiro corte.')
        })
    } elseif ([string]::IsNullOrWhiteSpace($BootstrapFromTimestampUtc)) {
        Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 45
            stage = 'sync-state-missing'
            blockingReasons = @('sync-state.json ausente. O primeiro corte exige bootstrap explicito (-BootstrapFromTimestampUtc <ISO-8601-UTC>).')
        })
    } else {
        # Exigir fuso explicito (Z ou +-HH:mm) e recusar data futura no bootstrap
        if ($BootstrapFromTimestampUtc.Trim() -notmatch '(?i)(Z|[+-]\d{2}:\d{2})$') {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'bootstrap-timestamp-missing-offset'
                blockingReasons = @("BootstrapFromTimestampUtc exige fuso explicito ('Z' ou '±HH:mm'): '$BootstrapFromTimestampUtc'.")
            })
        }
        try {
            $bootCheckDto = Parse-UtcDateTimeOffset -Raw $BootstrapFromTimestampUtc
        } catch {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'bootstrap-timestamp-invalid'
                blockingReasons = @("BootstrapFromTimestampUtc invalido: '$BootstrapFromTimestampUtc' ($($_.Exception.Message)).")
            })
        }
        if ($bootCheckDto -gt [System.DateTimeOffset]::UtcNow) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'bootstrap-timestamp-in-future'
                blockingReasons = @("BootstrapFromTimestampUtc no futuro nao permitido: '$BootstrapFromTimestampUtc'.")
            })
        }
    }

    # 4. TRAVA GERAL PERSISTENTE DE RENAME (antes de qualquer acao!)
    if ($null -ne $state -and $state.Contains('pendingRenames') -and @($state['pendingRenames']).Count -gt 0) {
        $pending = @($state['pendingRenames'])
        Write-ResultJson -ExitCode 47 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 47
            stage = 'pending-renames-lock'
            pendingRenamesCount = $pending.Count
            pendingRenames = $pending
            blockingReasons = @(
                "Trava persistente de rename ativa ($($pending.Count) objeto(s)). Exporte/reconcilie os consumidores de TODOS os objetos listados em pendingRenames[] e remova eventuais orfaos de GUID duplicado antes de retomar o sync incremental."
            )
        })
    }

    # 4b. Tratar pendingAttempt anterior ainda aberto (recusa por padrao; permite retomada explicita via -ResumePendingAttempt)
    $resumingPendingAttempt = $false
    $windowStartUtc = $null
    $windowEndUtc = $null
    $runBaseName = $null
    $publishedXpzPath = $null
    $publishedSha256 = $null
    $expectedCanonicalItems = @()
    $origWindowKeys = @()
    $currentMaxTsUtc = $null
    $kbMetadataPath = Join-Path $resolvedParallelKbRoot 'kb-source-metadata.md'
    $exportedCountForReceipt = 0

    if ($ResumePendingAttempt.IsPresent -and $DiscardPendingAttempt.IsPresent) {
        Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'conflicting-pending-attempt-switches'
            blockingReasons = @('-ResumePendingAttempt e -DiscardPendingAttempt sao mutuamente exclusivos; informe apenas um.')
        })
    }

    if ($null -ne $state -and $state.Contains('pendingAttempt') -and $null -ne $state['pendingAttempt']) {
        $pa = $state['pendingAttempt']
        if ($DiscardPendingAttempt.IsPresent) {
            if ($DryRun.IsPresent) {
                Write-ResultJson -ExitCode 0 -Payload ([ordered]@{
                    status = 'ok'
                    exitCode = 0
                    stage = 'dry-run-discard-pending-attempt'
                    pendingAttempt = $pa
                })
            }
            $state['pendingAttempt'] = $null
            Save-SyncStateAtomic -State $state
            Write-ResultJson -ExitCode 0 -Payload ([ordered]@{
                status = 'ok'
                exitCode = 0
                stage = 'pending-attempt-discarded'
                lastConfirmedTimestampUtc = Format-UtcIso -Value $state['lastConfirmedTimestampUtc']
                discardedPendingAttempt = $pa
            })
        }
        if (-not $ResumePendingAttempt.IsPresent) {
            Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 46
                stage = 'pending-attempt-exists'
                pendingAttempt = $pa
                blockingReasons = @('Existe pendingAttempt aberto em sync-state.json. Para retomar o pacote ja publicado (com -ApprovedOlderOverwritePath se aplicavel), reexecute com -ResumePendingAttempt.')
            })
        }
        $paPubPath = if ($pa.Contains('publishedXpzPath')) { [string]$pa['publishedXpzPath'] } else { '' }
        $paSha = if ($pa.Contains('sha256')) { ([string]$pa['sha256']).Trim().ToLowerInvariant() } else { '' }
        if ($pa.Contains('expectedCanonicalItems') -and $null -ne $pa['expectedCanonicalItems']) {
            $paItems = @($pa['expectedCanonicalItems'] | ForEach-Object { [string]$_ })
        } else {
            $paItems = @()
        }
        if ([string]::IsNullOrWhiteSpace($paPubPath) -or [string]::IsNullOrWhiteSpace($paSha) -or $paItems.Count -eq 0) {
            Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 46
                stage = 'pending-attempt-not-resumable'
                pendingAttempt = $pa
                blockingReasons = @('pendingAttempt nao possui publishedXpzPath, sha256 e expectedCanonicalItems validos para retomada automatica.')
            })
        }
        $resumeArchiveDir = Join-Path $resolvedParallelKbRoot 'XpzJaSincronizados'
        $resumeFileName = [System.IO.Path]::GetFileName($paPubPath)
        $resumeArchivedPath = Join-Path $resumeArchiveDir $resumeFileName
        $resumeSourcePath = $paPubPath
        $resumeAlreadyArchived = $false
        if (-not (Test-Path -LiteralPath $paPubPath -PathType Leaf)) {
            if ((Test-Path -LiteralPath $resumeArchivedPath -PathType Leaf) -and
                ((Get-FileHash -LiteralPath $resumeArchivedPath -Algorithm SHA256).Hash.ToLowerInvariant() -eq $paSha)) {
                $resumeSourcePath = $resumeArchivedPath
                $resumeAlreadyArchived = $true
            } else {
                Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
                    status = 'blocked'
                    exitCode = 46
                    stage = 'pending-attempt-not-resumable'
                    pendingAttempt = $pa
                    blockingReasons = @("pendingAttempt aponta para '$paPubPath' ausente na entrada e sem copia valida com mesmo SHA-256 em XpzJaSincronizados.")
                })
            }
        }
        $actualResumeHash = (Get-FileHash -LiteralPath $resumeSourcePath -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actualResumeHash -ne $paSha) {
            Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 46
                stage = 'pending-attempt-sha256-mismatch'
                blockingReasons = @("SHA-256 do pacote pendente divergiu (esperado=$paSha atual=$actualResumeHash); retomada recusada.")
            })
        }
        if ($resumeAlreadyArchived) {
            if ($inboxXpz.Count -gt 0) {
                Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
                    status = 'blocked'
                    exitCode = 46
                    stage = 'inbox-not-empty'
                    blockingReasons = @("Pacote pendente ja arquivado em '$resumeArchivedPath', mas ha outro(s) .xpz na entrada: $(($inboxXpz.Name) -join ', ').")
                })
            }
        } else {
            $expectedFullPath = [System.IO.Path]::GetFullPath($paPubPath)
            if ($inboxXpz.Count -ne 1 -or -not [System.IO.Path]::GetFullPath($inboxXpz[0].FullName).Equals($expectedFullPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
                    status = 'blocked'
                    exitCode = 46
                    stage = 'inbox-not-empty'
                    blockingReasons = @("Retomada exige que o unico .xpz na entrada seja '$expectedFullPath' (encontrado(s): $(($inboxXpz.Name) -join ', ')).")
                })
            }
        }
        if ($state['physicalKbId'] -ne $effectivePhysicalKbId) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'kb-identity-mismatch'
                blockingReasons = @("physicalKbId divergente na retomada (estado=$($state['physicalKbId']) vs atual=$effectivePhysicalKbId).")
            })
        }
        $resumingPendingAttempt = $true
        $windowStartUtc = Format-UtcIso -Value $pa['windowStartUtc']
        $windowEndUtc = Format-UtcIso -Value $pa['windowEndUtc']
        $publishedXpzPath = $resumeSourcePath
        $publishedSha256 = $paSha
        $expectedCanonicalItems = $paItems
        if ($pa.Contains('windowIdentityKeys') -and $null -ne $pa['windowIdentityKeys']) {
            $origWindowKeys = @($pa['windowIdentityKeys'] | ForEach-Object { [string]$_ })
        } else {
            $origWindowKeys = @()
        }
        $currentMaxTsUtc = if ($pa.Contains('maxTimestampSeenUtc') -and $null -ne $pa['maxTimestampSeenUtc']) { Format-UtcIso -Value $pa['maxTimestampSeenUtc'] } else { Format-UtcIso -Value $state['maxTimestampSeenUtc'] }
        $runBaseName = [System.IO.Path]::GetFileNameWithoutExtension($resumeSourcePath)
        $exportedCountForReceipt = $expectedCanonicalItems.Count

        # Confirmar identidade viva (kbGuid/versionGuid) ANTES de materializar na retomada
        $resumeIdCheckLog = Join-Path $resolvedWorkingDir "$runBaseName.resume-idcheck.json"
        $resumeIdCheck = Invoke-ListObjectsCall -OutLog $resumeIdCheckLog -TsStart $windowStartUtc -TsEnd $windowEndUtc
        if ($resumeIdCheck.kbGuid -ne $state['kbGuid'] -or $resumeIdCheck.versionGuid -ne $state['versionGuid']) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'kb-identity-mismatch'
                blockingReasons = @("Identidade da KB/versao divergente na retomada (estado=$($state['kbGuid'])/$($state['versionGuid']) vs viva=$($resumeIdCheck.kbGuid)/$($resumeIdCheck.versionGuid)); nenhum XML foi alterado.")
            })
        }
        if (-not $resumeAlreadyArchived -and $origWindowKeys.Count -gt 0) {
            $resumeCheckKeys = Get-WindowIdentityKeys -Objects @($resumeIdCheck.objects)
            if (-not (Test-WindowIdentityKeysEqual -Left $resumeCheckKeys -Right $origWindowKeys)) {
                Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                    status = 'blocked'
                    exitCode = 48
                    stage = 'window-unstable-on-recheck'
                    blockingReasons = @('Janela fechada mudou antes da materializacao na retomada (visibilidade tardia ou edicao posterior); nenhum XML foi alterado, XPZ preservado na entrada e pendingAttempt aberto.')
                })
            }
        }

        if ($DryRun.IsPresent) {
            Write-ResultJson -ExitCode 0 -Payload ([ordered]@{
                status = 'ok'
                exitCode = 0
                stage = 'dry-run-resume'
                publishedXpzPath = $publishedXpzPath
                alreadyArchived = $resumeAlreadyArchived
                sha256 = $publishedSha256
                expectedCanonicalItems = $expectedCanonicalItems
            })
        }
    }
    elseif ($DiscardPendingAttempt.IsPresent -or $ResumePendingAttempt.IsPresent) {
        Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'no-pending-attempt'
            blockingReasons = @('Nao existe pendingAttempt aberto em sync-state.json; -ResumePendingAttempt e -DiscardPendingAttempt nao executam o fluxo normal.')
        })
    }

    if (-not $resumingPendingAttempt) {
    if ($inboxXpz.Count -gt 0) {
        Write-ResultJson -ExitCode 46 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 46
            stage = 'inbox-not-empty'
            blockingReasons = @("Caixa de entrada contem $($inboxXpz.Count) XPZ pendente(s): $(($inboxXpz.Name) -join ', '). Limpar/processar antes do sync incremental.")
        })
    }
    # 5. Capturar TimestampFim (UTC agora) ANTES da selecao
    $windowEndUtc = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
    $windowEndDto = Parse-UtcDateTimeOffset -Raw $windowEndUtc

    # 6. Listagem viva da KB:
    # - Bootstrap inicial (sem sync-state.json) ou -FullScan explicito: varredura completa da KB (rename global + regressao de maxTimestampSeenUtc).
    # - Sync incremental diario: filtra direto por [lastConfirmedTimestampUtc, windowEndUtc] (evita serializar/parsear milhares de objetos no PowerShell).
    $doFullScan = ($null -eq $state -or $FullScan.IsPresent)
    if ($doFullScan) {
        $fullListLog = Join-Path $resolvedWorkingDir 'inc-full-list.json'
        $fullList = Invoke-ListObjectsCall -OutLog $fullListLog -TsStart $null -TsEnd $null
    } else {
        $dailyStartUtc = Format-UtcIso -Value $state['lastConfirmedTimestampUtc']
        $fullListLog = Join-Path $resolvedWorkingDir 'inc-window-list.json'
        $fullList = Invoke-ListObjectsCall -OutLog $fullListLog -TsStart $dailyStartUtc -TsEnd $windowEndUtc
    }

    if ($null -ne $state) {
        if ($state['kbGuid'] -ne $fullList.kbGuid -or $state['versionGuid'] -ne $fullList.versionGuid) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'kb-identity-mismatch'
                blockingReasons = @("Identidade da KB/versao divergente do sync-state.json (estado=$($state['kbGuid'])/$($state['versionGuid']) vs viva=$($fullList.kbGuid)/$($fullList.versionGuid)).")
            })
        }
        if ($state['physicalKbId'] -ne $effectivePhysicalKbId) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'physical-kb-changed'
                blockingReasons = @("physicalKbId alterado (estado=$($state['physicalKbId']) vs atual=$effectivePhysicalKbId). Exige confirmacao/novo bootstrap.")
            })
        }
    }

    # Calcular maxTimestampSeenUtc atual
    $currentMaxTsDto = $null
    foreach ($obj in @($fullList.objects)) {
        $tsStr = Format-UtcIso -Value $obj.timestamp
        if ([string]::IsNullOrWhiteSpace($tsStr)) { continue }
        $dto = Parse-UtcDateTimeOffset -Raw $tsStr
        if ($null -eq $currentMaxTsDto -or $dto -gt $currentMaxTsDto) {
            $currentMaxTsDto = $dto
        }
    }
    $currentMaxTsUtc = if ($null -ne $currentMaxTsDto) { $currentMaxTsDto.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture) } else { $null }

    $prevMaxRaw = if ($null -ne $state) { Format-UtcIso -Value $state['maxTimestampSeenUtc'] } else { $null }
    if ($doFullScan) {
        if ($null -ne $state -and -not $AllowTimestampRegression.IsPresent -and -not [string]::IsNullOrWhiteSpace($prevMaxRaw) -and $null -ne $currentMaxTsDto) {
            $prevMaxDto = Parse-UtcDateTimeOffset -Raw $prevMaxRaw
            if ($currentMaxTsDto -lt $prevMaxDto) {
                Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                    status = 'blocked'
                    exitCode = 45
                    stage = 'timestamp-regression-detected'
                    blockingReasons = @("Regressao de maxTimestampSeenUtc detectada (estado=$prevMaxRaw vs atual=$currentMaxTsUtc). Pode ser objeto mais recente excluido ou backup restaurado. Se confirmar que nao e restauracao indevida, reexecute com -AllowTimestampRegression.")
                })
            }
        }
    } elseif (-not [string]::IsNullOrWhiteSpace($prevMaxRaw)) {
        $prevMaxDto = Parse-UtcDateTimeOffset -Raw $prevMaxRaw
        if ($null -eq $currentMaxTsDto -or $prevMaxDto -gt $currentMaxTsDto) {
            $currentMaxTsDto = $prevMaxDto
            $currentMaxTsUtc = $prevMaxDto.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
        }
    }

    # Detectar TODOS os renames (guid igual, nome diferente ordinal -cne) contra o indice
    try {
        $indexByGuid = Get-IndexObjectsByGuid -SqlitePath $indexPath
    } catch {
        Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 45
            stage = 'index-unavailable-for-rename-check'
            blockingReasons = @($_.Exception.Message)
        })
    }
    $detectedRenames = [System.Collections.Generic.List[object]]::new()
    if ($indexByGuid.Count -gt 0) {
        foreach ($liveObj in @($fullList.objects)) {
            $lg = ([string]$liveObj.guid).Trim().Trim('{', '}').ToLowerInvariant()
            if ([string]::IsNullOrWhiteSpace($lg) -or -not $indexByGuid.ContainsKey($lg)) { continue }
            $idxMatches = @($indexByGuid[$lg])
            foreach ($im in $idxMatches) {
                if ([string]$im.origin -eq 'packaged-module') { continue }
                if ([string]$im.name -cne [string]$liveObj.name) {
                    $xmlRealName = $null
                    $imFilePath = if ($im.PSObject.Properties.Name -contains 'file_path' -and $null -ne $im.file_path) { [string]$im.file_path } else { '' }
                    if (-not [string]::IsNullOrWhiteSpace($imFilePath)) {
                        $resolvedXmlPath = if ([System.IO.Path]::IsPathRooted($imFilePath)) {
                            $imFilePath
                        } else {
                            Join-Path $acervoPath ($imFilePath.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
                        }
                        $xmlRealName = Get-XmlObjectNameByGuid -XmlPath $resolvedXmlPath -ExpectedGuid $lg
                        if (-not [string]::IsNullOrWhiteSpace($xmlRealName) -and $xmlRealName -ceq [string]$liveObj.name) {
                            # Nome no indice SQLite veio de path.stem sanitizado (ex.: ':' -> '_'),
                            # mas o atributo @name do XML ja bate ordinalmente com a KB viva.
                            continue
                        }
                    }
                    $effectiveOldName = if (-not [string]::IsNullOrWhiteSpace($xmlRealName)) { $xmlRealName } else { [string]$im.name }
                    $consumerInfo = Get-CandidateConsumersForRename `
                        -IndexSqlitePath $indexPath `
                        -OldType ([string]$im.type) `
                        -OldName ([string]$im.name) `
                        -Root $resolvedParallelKbRoot `
                        -OverridePath $CatalogOverridePath

                    $detectedRenames.Add([ordered]@{
                        guid                      = $lg
                        type                      = [string]$im.type
                        oldName                   = $effectiveOldName
                        newName                   = [string]$liveObj.name
                        detectedAtUtc             = $windowEndUtc
                        queryableByKbIntelligence = [bool]$consumerInfo.queryable
                        fullSnapshotRequired      = [bool]$consumerInfo.fullSnapshotRequired
                        candidateConsumers        = @($consumerInfo.consumers)
                        note                      = $consumerInfo.note
                        status                    = 'pending-consumers-export'
                    })
                }
            }
        }
    }

    # SE DETECTOU 1 OU N RENAMES -> GRAVA TRAVA IMEDIATAMENTE E PARA!
    if ($detectedRenames.Count -gt 0) {
        $renameList = @($detectedRenames)
        if ($null -eq $state -and -not $DryRun.IsPresent -and -not [string]::IsNullOrWhiteSpace($BootstrapFromTimestampUtc)) {
            $bootDtoForLock = Parse-UtcDateTimeOffset -Raw $BootstrapFromTimestampUtc
            $state = [ordered]@{
                schemaVersion = 1
                kind = 'gx-incremental-sync-state'
                kbGuid = [string]$fullList.kbGuid
                versionGuid = [string]$fullList.versionGuid
                physicalKbId = $effectivePhysicalKbId
                lastConfirmedTimestampUtc = $bootDtoForLock.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
                maxTimestampSeenUtc = $currentMaxTsUtc
                lastFullReconciliationAtUtc = $null
                lastPackageName = $null
                lastPackageSha256 = $null
                lastObjectCount = 0
                updatedAtUtc = $windowEndUtc
                resolutions = @{}
                pendingRenames = $renameList
                pendingAttempt = $null
            }
            Save-SyncStateAtomic -State $state
        } elseif ($null -ne $state -and -not $DryRun.IsPresent) {
            $state['pendingRenames'] = $renameList
            Save-SyncStateAtomic -State $state
        }
        $lockPersisted = ($null -ne $state -and -not $DryRun.IsPresent)
        $lockMsg = if ($lockPersisted) {
            "Rename detectado em $($renameList.Count) objeto(s). Trava geral pendingRenames[] gravada atomicamente em sync-state.json; fluxo interrompido ate exportar/reconciliar os consumidores de todos os objetos renomeados."
        } else {
            "Rename detectado em $($renameList.Count) objeto(s). Trava NAO gravada em sync-state.json (DryRun ou sem estado previo/bootstrap); fluxo interrompido ate exportar/reconciliar os consumidores de todos os objetos renomeados."
        }
        Write-ResultJson -ExitCode 47 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 47
            stage = 'rename-detected-locked'
            lockPersisted = $lockPersisted
            pendingRenamesCount = $renameList.Count
            pendingRenames = $renameList
            blockingReasons = @($lockMsg)
        })
    }

    # Se for bootstrap explicito sem estado previo
    if ($null -eq $state -and -not [string]::IsNullOrWhiteSpace($BootstrapFromTimestampUtc)) {
        $bootDto = Parse-UtcDateTimeOffset -Raw $BootstrapFromTimestampUtc
        $state = [ordered]@{
            schemaVersion = 1
            kind = 'gx-incremental-sync-state'
            kbGuid = [string]$fullList.kbGuid
            versionGuid = [string]$fullList.versionGuid
            physicalKbId = $effectivePhysicalKbId
            lastConfirmedTimestampUtc = $bootDto.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
            maxTimestampSeenUtc = $currentMaxTsUtc
            lastFullReconciliationAtUtc = $null
            lastPackageName = $null
            lastPackageSha256 = $null
            lastObjectCount = 0
            updatedAtUtc = $windowEndUtc
            resolutions = @{}
            pendingRenames = @()
            pendingAttempt = $null
        }
        if (-not $DryRun.IsPresent) {
            Save-SyncStateAtomic -State $state
        }
    }

    # 7. Filtrar janela [lastConfirmedTimestampUtc, windowEndUtc]
    $windowStartUtc = Format-UtcIso -Value $state['lastConfirmedTimestampUtc']
    $windowStartDto = Parse-UtcDateTimeOffset -Raw $windowStartUtc
    $windowObjects = @(
        @($fullList.objects) | Where-Object {
            $tsStr = Format-UtcIso -Value $_.timestamp
            if ([string]::IsNullOrWhiteSpace($tsStr)) { return $false }
            $dto = Parse-UtcDateTimeOffset -Raw $tsStr
            return ($dto -ge $windowStartDto -and $dto -le $windowEndDto)
        }
    )

    $resolutions = if ($state.Contains('resolutions') -and $null -ne $state['resolutions']) { $state['resolutions'] } else { @{} }
    $exportable = [System.Collections.Generic.List[object]]::new()
    $blockedEligibility = [System.Collections.Generic.List[object]]::new()
    $nonExportableCount = 0

    foreach ($wo in $windowObjects) {
        $elig = [string]$wo.exportEligibility
        $g = ([string]$wo.guid).Trim().Trim('{', '}').ToLowerInvariant()
        $tsExact = Format-UtcIso -Value $wo.timestamp
        $resKey = "$g|$tsExact"
        $hasSkipResolution = ($resolutions -is [System.Collections.IDictionary] -and $resolutions.Contains($resKey) -and $resolutions[$resKey]['decision'] -eq 'skip')

        if ($elig -eq 'non_exportable') {
            $nonExportableCount++
        } elseif ($elig -eq 'exportable') {
            if (-not $hasSkipResolution) {
                $exportable.Add($wo)
            }
        } else {
            if (-not $hasSkipResolution) {
                $blockedEligibility.Add([ordered]@{
                    guid = $g
                    sdkTypeName = [string]$wo.sdkTypeName
                    name = [string]$wo.name
                    timestamp = $tsExact
                    exportEligibility = $elig
                    resolutionKey = $resKey
                })
            }
        }
    }

    if ($blockedEligibility.Count -gt 0) {
        Write-ResultJson -ExitCode 49 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 49
            stage = 'unresolved-eligibility'
            windowStartUtc = $windowStartUtc
            windowEndUtc = $windowEndUtc
            unresolvedItems = @($blockedEligibility)
            blockingReasons = @("$($blockedEligibility.Count) objeto(s) unverified/index_requires_table sem resolucao explicita em resolutions.")
        })
    }

    if ($DryRun.IsPresent) {
        Write-ResultJson -ExitCode 0 -Payload ([ordered]@{
            status = 'dry-run'
            exitCode = 0
            stage = 'dry-run'
            windowStartUtc = $windowStartUtc
            windowEndUtc = $windowEndUtc
            windowObjectCount = $windowObjects.Count
            exportableCount = $exportable.Count
            nonExportableCount = $nonExportableCount
            exportList = @($exportable | ForEach-Object { [string]$_.exportObjectListItem })
        })
    }

    # Janela vazia ou somente non_exportable -> re-verificar estabilidade e avancar sem gerar XPZ
    if ($exportable.Count -eq 0) {
        $recheckLog = Join-Path $resolvedWorkingDir 'inc-recheck-empty.json'
        $recheck = Invoke-ListObjectsCall -OutLog $recheckLog -TsStart $windowStartUtc -TsEnd $windowEndUtc
        if ($recheck.kbGuid -ne $state['kbGuid'] -or $recheck.versionGuid -ne $state['versionGuid']) {
            Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 45
                stage = 'kb-identity-mismatch'
                blockingReasons = @("Identidade da KB/versao divergente na re-verificacao de janela vazia (estado=$($state['kbGuid'])/$($state['versionGuid']) vs viva=$($recheck.kbGuid)/$($recheck.versionGuid)); corte NAO avancado.")
            })
        }
        $recheckKeys = Get-WindowIdentityKeys -Objects @($recheck.objects)
        $origKeys = Get-WindowIdentityKeys -Objects @($windowObjects)
        if (-not (Test-WindowIdentityKeysEqual -Left $recheckKeys -Right $origKeys)) {
            Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 48
                stage = 'window-unstable-on-recheck'
                blockingReasons = @('Janela fechada mudou na re-verificacao (visibilidade tardia); corte NAO avancado.')
            })
        }
        $state['lastConfirmedTimestampUtc'] = $windowEndUtc
        $state['maxTimestampSeenUtc'] = $currentMaxTsUtc
        $state['pendingAttempt'] = $null
        Save-SyncStateAtomic -State $state
        Write-ResultJson -ExitCode 0 -Payload ([ordered]@{
            status = 'ok-empty-window'
            exitCode = 0
            stage = 'advance-empty-window'
            windowStartUtc = $windowStartUtc
            windowEndUtc = $windowEndUtc
            nonExportableCount = $nonExportableCount
            advancedToUtc = $windowEndUtc
        })
    }

    # 8. Export seletivo com -DependencyType None -ReferenceType None e -ExpectedObjectsJsonPath
    $expectedPath = Join-Path $resolvedWorkingDir 'inc-expected-objects.json'
    $expPayload = [ordered]@{ objects = @($exportable) }
    [System.IO.File]::WriteAllText($expectedPath, (($expPayload | ConvertTo-Json -Depth 8) + "`n"), (Get-Utf8NoBomEncoding))

    $rawKbName = if (-not [string]::IsNullOrWhiteSpace([string]$fullList.kbName)) { [string]$fullList.kbName } else { Split-Path -Leaf $resolvedKbPath }
    $safeKbName = ([regex]::Replace($rawKbName, '[^A-Za-z0-9._-]+', '_')).Trim('_')
    if ([string]::IsNullOrWhiteSpace($safeKbName)) { $safeKbName = 'kb' }
    $startStamp = $windowStartDto.ToLocalTime().ToString('yyyyMMddTHHmmsszzz', [System.Globalization.CultureInfo]::InvariantCulture).Replace(':', '')
    $endStamp = $windowEndDto.ToLocalTime().ToString('yyyyMMddTHHmmsszzz', [System.Globalization.CultureInfo]::InvariantCulture).Replace(':', '')
    $runBaseName = "${safeKbName}_IncSync_${startStamp}_a_${endStamp}"
    $xpzPath = Join-Path $resolvedWorkingDir "$runBaseName.xpz"
    $exportLogPath = Join-Path $resolvedWorkingDir "$runBaseName.export.json"
    $objectListSpec = (@($exportable | ForEach-Object { [string]$_.exportObjectListItem })) -join ';'

    # Gravar pendingAttempt antes da publicacao
    $state['pendingAttempt'] = [ordered]@{
        startedAtUtc = $windowEndUtc
        windowStartUtc = $windowStartUtc
        windowEndUtc = $windowEndUtc
        xpzPath = $xpzPath
        guids = @($exportable | ForEach-Object { ([string]$_.guid).ToLowerInvariant() })
    }
    Save-SyncStateAtomic -State $state

    $exportScript = Join-Path $scriptDir 'Invoke-GeneXusXpzExport.ps1'
    $exportArgs = @{
        KbPath                  = $resolvedKbPath
        XpzPath                 = $xpzPath
        WorkingDirectory        = (Join-Path $resolvedWorkingDir "exp-$runBaseName")
        LogPath                 = $exportLogPath
        ObjectList              = $objectListSpec
        DependencyType          = 'None'
        ReferenceType           = 'None'
        ParallelKbRoot          = $resolvedParallelKbRoot
        ExpectedObjectsJsonPath = $expectedPath
        PublishForSync          = $true
    }
    if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) { $exportArgs.GeneXusDir = $GeneXusDir }
    if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) { $exportArgs.MsBuildPath = $MsBuildPath }
    if (-not [string]::IsNullOrWhiteSpace($VersionName)) { $exportArgs.VersionName = $VersionName }
    if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) { $exportArgs.EnvironmentName = $EnvironmentName }
    if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $exportArgs.CatalogOverridePath = $CatalogOverridePath }

    $exportRaw = $null
    $exportExit = 0
    $exportDiag = $null
    try {
        $exportRaw = & pwsh -NoProfile -File $exportScript @exportArgs | Out-String
        $exportExit = $LASTEXITCODE
        if (-not (Test-Path -LiteralPath $exportLogPath -PathType Leaf)) {
            throw "Log de exportacao nao foi criado: $exportLogPath"
        }
        $exportDiag = Get-Content -LiteralPath $exportLogPath -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        # Falha ao executar/ler export.json nao comprova que nada foi publicado: preservar pendingAttempt.
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'export-exception-before-publish'
            exportExitCode = $exportExit
            blockingReasons = @("Excecao antes de confirmar publicacao do export: $($_.Exception.Message). pendingAttempt preservado (verifique a caixa de entrada antes de usar -DiscardPendingAttempt) e corte NAO avancado.")
        })
    }

    $syncPub = if ($null -ne $exportDiag.PSObject.Properties['syncPublication']) { $exportDiag.syncPublication } else { $null }
    if ($exportExit -ne 0 -or $null -eq $syncPub -or $syncPub.published -ne $true) {
        $confirmedNotPublished = ($null -ne $syncPub -and $null -ne $syncPub.PSObject.Properties['published'] -and $syncPub.published -eq $false)
        if ($confirmedNotPublished) {
            $state['pendingAttempt'] = $null
            Save-SyncStateAtomic -State $state
            $pubMsg = 'Exportacao ou publicacao para sync falhou (syncPublication.published == false); nada foi publicado na entrada, pendingAttempt limpo e corte NAO avancado.'
        } else {
            $pubMsg = 'Exportacao ou publicacao para sync falhou sem confirmacao explicita de syncPublication.published == false; pendingAttempt preservado (verifique a caixa de entrada antes de usar -DiscardPendingAttempt) e corte NAO avancado.'
        }
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'export-or-publish-failed'
            exportExitCode = $exportExit
            syncPublication = $syncPub
            exportBlockingReasons = if ($null -ne $exportDiag.PSObject.Properties['blockingReasons']) { @($exportDiag.blockingReasons) } else { @() }
            blockingReasons = @($pubMsg)
        })
    }

    $publishedXpzPath = [string]$syncPub.path
    $publishedSha256 = ([string]$syncPub.sha256).Trim().ToLowerInvariant()
    $expectedCanonicalItems = @($exportable | ForEach-Object { '{0}:{1}' -f [string]$_.catalogTypeName, [string]$_.name })
    $origWindowKeys = Get-WindowIdentityKeys -Objects @($windowObjects)
    $exportedCountForReceipt = $exportable.Count

    # Persistir SHA-256 e metadados de retomada do pacote publicado na tentativa pendente
    $state['pendingAttempt']['sha256'] = $publishedSha256
    $state['pendingAttempt']['publishedXpzPath'] = $publishedXpzPath
    $state['pendingAttempt']['expectedCanonicalItems'] = $expectedCanonicalItems
    $state['pendingAttempt']['windowIdentityKeys'] = $origWindowKeys
    $state['pendingAttempt']['maxTimestampSeenUtc'] = $currentMaxTsUtc
    Save-SyncStateAtomic -State $state
    } # fim if (-not $resumingPendingAttempt)

    # 8b. Verificar SHA-256 do XPZ na entrada ANTES de materializar XMLs/metadata/indice
    if ([string]::IsNullOrWhiteSpace($publishedXpzPath) -or -not (Test-Path -LiteralPath $publishedXpzPath -PathType Leaf)) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'pre-sync-xpz-missing'
            blockingReasons = @("XPZ publicado ausente antes do sync: $publishedXpzPath; pendingAttempt preservado e corte NAO avancado.")
        })
    }
    $preSyncHash = (Get-FileHash -LiteralPath $publishedXpzPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if (-not [string]::IsNullOrWhiteSpace($publishedSha256) -and $preSyncHash -ne $publishedSha256) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'pre-sync-sha256-mismatch'
            blockingReasons = @("SHA-256 do XPZ divergiu antes da materializacao (esperado=$publishedSha256 atual=$preSyncHash); nenhum XML foi alterado, pendingAttempt preservado e corte NAO avancado.")
        })
    }

    # 9. Sync com -CaseSensitiveContentCompare (-ceq), -ExpectedItems canonicos e -KbMetadataPath
    $syncReportPath = Join-Path $resolvedWorkingDir "$runBaseName.sync-report.json"
    $syncScript = Join-Path $scriptDir 'Sync-GeneXusXpzToXml.ps1'
    $syncArgs = @{
        InputPath                   = $publishedXpzPath
        DestinationRoot             = $acervoPath
        ReportPath                  = $syncReportPath
        KeepReport                  = $true
        ParallelKbRoot              = $resolvedParallelKbRoot
        ExpectedItems               = ($expectedCanonicalItems -join ',')
        CaseSensitiveContentCompare = $true
        BlockCrossFlowDataSource    = $true
    }
    if (Test-Path -LiteralPath $kbMetadataPath -PathType Leaf) {
        $syncArgs.KbMetadataPath = $kbMetadataPath
    }
    if (-not [string]::IsNullOrWhiteSpace($ApprovedOlderOverwritePath)) {
        $syncArgs.ApprovedOlderOverwritePath = $ApprovedOlderOverwritePath
    }
    if (-not [string]::IsNullOrWhiteSpace($ApprovedSdtItemGuidChurnPath)) {
        $syncArgs.ApprovedSdtItemGuidChurnPath = $ApprovedSdtItemGuidChurnPath
    }
    if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $syncArgs.CatalogOverridePath = $CatalogOverridePath }

    $syncOutput = & pwsh -NoProfile -File $syncScript @syncArgs 2>&1 | Out-String
    $syncExit = $LASTEXITCODE
    if (-not (Test-Path -LiteralPath $syncReportPath -PathType Leaf)) {
        $trimmedOut = $syncOutput.Trim()
        $reason = if (-not [string]::IsNullOrWhiteSpace($trimmedOut)) {
            "Sync falhou ou bloqueou antes de gravar o relatorio (exit $syncExit): $trimmedOut"
        } else {
            "Sync falhou ou bloqueou antes de gravar o relatorio (exit $syncExit)."
        }
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'sync-failed-without-report'
            syncExitCode = $syncExit
            blockingReasons = @($reason, 'pendingAttempt preservado e corte NAO avancado.')
        })
    }
    $syncReport = Get-Content -LiteralPath $syncReportPath -Raw -Encoding UTF8 | ConvertFrom-Json

    if ($syncExit -ne 0 -or
        ($null -ne $syncReport.Summary.ExpectedMissingCount -and [int]$syncReport.Summary.ExpectedMissingCount -gt 0) -or
        [int]$syncReport.Summary.SkippedOlderLastUpdate -gt 0 -or
        @($syncReport.Summary.CrossFlowCollisions).Count -gt 0) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'sync-receipt-not-clean'
            syncExitCode = $syncExit
            syncSummary = $syncReport.Summary
            blockingReasons = @('Sync nao produziu recibo limpo (ExpectedMissingCount/SkippedOlderLastUpdate/CrossFlowCollisions); pendingAttempt preservado e corte NAO avancado.')
        })
    }

    # 9b. Rebuild obrigatorio do indice KbIntelligence (exige exit 0 e source_mask_degraded == false)
    $buildIndexScript = Join-Path $scriptDir 'Build-KbIntelligenceIndex.ps1'
    $buildIndexArgs = @{
        SourceRoot              = $acervoPath
        OutputPath              = $indexPath
        ParallelKbRoot          = $resolvedParallelKbRoot
        FailOnValidationFailure = $true
    }
    if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $buildIndexArgs.CatalogOverridePath = $CatalogOverridePath }

    $buildIndexOut = & pwsh -NoProfile -File $buildIndexScript @buildIndexArgs 2>&1 | Out-String
    $buildIndexExit = $LASTEXITCODE
    if ($buildIndexExit -ne 0) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'index-rebuild-failed'
            indexBuildExitCode = $buildIndexExit
            indexBuildOutput = if ($buildIndexOut.Length -gt 2000) { $buildIndexOut.Substring($buildIndexOut.Length - 2000) } else { $buildIndexOut }
            blockingReasons = @("Rebuild do indice KbIntelligence falhou (exit $buildIndexExit); XPZ permanece na entrada, pendingAttempt preservado e corte NAO avancado.")
        })
    }

    $queryIndexScript = Join-Path $scriptDir 'Query-KbIntelligenceIndex.ps1'
    $metaQueryArgs = @{
        IndexPath      = $indexPath
        Query          = 'index-metadata'
        Format         = 'json'
        ParallelKbRoot = $resolvedParallelKbRoot
    }
    if (-not [string]::IsNullOrWhiteSpace($CatalogOverridePath)) { $metaQueryArgs.CatalogOverridePath = $CatalogOverridePath }
    $metaRaw = & pwsh -NoProfile -File $queryIndexScript @metaQueryArgs 2>&1 | Out-String
    $metaExit = $LASTEXITCODE
    if ($metaExit -ne 0) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'index-metadata-check-failed'
            blockingReasons = @("Consulta index-metadata apos rebuild falhou (exit $metaExit); pendingAttempt preservado e corte NAO avancado.")
        })
    }
    $metaObj = $metaRaw | ConvertFrom-Json
    $rawMaskDegraded = $null
    if ($null -ne $metaObj.PSObject.Properties['metadata'] -and $null -ne $metaObj.metadata.PSObject.Properties['source_mask_degraded']) {
        $rawMaskDegraded = $metaObj.metadata.source_mask_degraded
    } elseif ($null -ne $metaObj.PSObject.Properties['source_mask_degraded']) {
        $rawMaskDegraded = $metaObj.source_mask_degraded
    }
    $maskText = if ($null -eq $rawMaskDegraded) { '' } else { ([string]$rawMaskDegraded).Trim().ToLowerInvariant() }
    if ($maskText -notin @('true', 'false')) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'index-source-mask-unknown'
            blockingReasons = @("Indice reconstruido sem source_mask_degraded valido ('$maskText'); pendingAttempt preservado e corte NAO avancado.")
        })
    }
    if ($maskText -eq 'true') {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'index-source-mask-degraded'
            blockingReasons = @('Indice reconstruido com source_mask_degraded=true; pendingAttempt preservado e corte NAO avancado.')
        })
    }

    # 9c. Re-verificar identidade e estabilidade da janela ANTES de arquivar o XPZ (assim uma falha mantem o pacote retomavel na entrada)
    $recheckLog2 = Join-Path $resolvedWorkingDir "$runBaseName.recheck.json"
    $recheck2 = Invoke-ListObjectsCall -OutLog $recheckLog2 -TsStart $windowStartUtc -TsEnd $windowEndUtc
    if ($recheck2.kbGuid -ne $state['kbGuid'] -or $recheck2.versionGuid -ne $state['versionGuid']) {
        Write-ResultJson -ExitCode 45 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 45
            stage = 'kb-identity-mismatch'
            blockingReasons = @("Identidade da KB/versao divergente na re-verificacao pos-sync (estado=$($state['kbGuid'])/$($state['versionGuid']) vs viva=$($recheck2.kbGuid)/$($recheck2.versionGuid)); XPZ preservado na entrada, pendingAttempt aberto e corte NAO avancado.")
        })
    }
    $recheck2Keys = Get-WindowIdentityKeys -Objects @($recheck2.objects)
    if (-not (Test-WindowIdentityKeysEqual -Left $recheck2Keys -Right $origWindowKeys)) {
        Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
            status = 'blocked'
            exitCode = 48
            stage = 'window-unstable-on-recheck'
            blockingReasons = @('Janela fechada mudou apos sync (visibilidade tardia); XPZ preservado na entrada, pendingAttempt aberto e corte NAO avancado.')
        })
    }

    # 10. Arquivar XPZ consumido em XpzJaSincronizados (ou confirmar ja arquivado na retomada pos-move)
    $archiveDir = Join-Path $resolvedParallelKbRoot 'XpzJaSincronizados'
    $packageFileName = [System.IO.Path]::GetFileName($publishedXpzPath)
    $archivedPath = Join-Path $archiveDir $packageFileName
    $srcFull = [System.IO.Path]::GetFullPath($publishedXpzPath)
    $dstFull = [System.IO.Path]::GetFullPath($archivedPath)
    if ($srcFull.Equals($dstFull, [System.StringComparison]::OrdinalIgnoreCase)) {
        $postArchiveHash = (Get-FileHash -LiteralPath $archivedPath -Algorithm SHA256).Hash.ToLowerInvariant()
        if (-not [string]::IsNullOrWhiteSpace($publishedSha256) -and $postArchiveHash -ne $publishedSha256.ToLowerInvariant()) {
            Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 48
                stage = 'archive-sha256-mismatch'
                blockingReasons = @("SHA-256 do XPZ ja arquivado divergiu em $archivedPath; pendingAttempt preservado e corte NAO avancado.")
            })
        }
    } else {
        if (-not (Test-Path -LiteralPath $archiveDir -PathType Container)) {
            Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 48
                stage = 'archive-dir-missing'
                blockingReasons = @("XpzJaSincronizados ausente: $archiveDir; pendingAttempt preservado e corte NAO avancado.")
            })
        }
        if (Test-Path -LiteralPath $archivedPath) {
            Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 48
                stage = 'archive-target-exists'
                blockingReasons = @("Destino ja existe em XpzJaSincronizados: $archivedPath; nao sobrescrito, pendingAttempt preservado e corte NAO avancado.")
            })
        }
        $preArchiveHash = (Get-FileHash -LiteralPath $publishedXpzPath -Algorithm SHA256).Hash.ToLowerInvariant()
        if (-not [string]::IsNullOrWhiteSpace($publishedSha256) -and $preArchiveHash -ne $publishedSha256.ToLowerInvariant()) {
            Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 48
                stage = 'archive-sha256-mismatch'
                blockingReasons = @("SHA-256 do XPZ na entrada divergiu antes do arquivamento (esperado=$publishedSha256 atual=$preArchiveHash); pendingAttempt preservado e corte NAO avancado.")
            })
        }
        Move-Item -LiteralPath $publishedXpzPath -Destination $archivedPath
        $postArchiveHash = (Get-FileHash -LiteralPath $archivedPath -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($postArchiveHash -ne $preArchiveHash) {
            Write-ResultJson -ExitCode 48 -Payload ([ordered]@{
                status = 'blocked'
                exitCode = 48
                stage = 'archive-post-move-sha256-mismatch'
                blockingReasons = @("SHA-256 pos-movimentacao divergiu em $archivedPath; pendingAttempt preservado e corte NAO avancado.")
            })
        }
    }

    # 11. Avanco atomico do corte com recibo estruturado
    $state['lastConfirmedTimestampUtc'] = $windowEndUtc
    $state['maxTimestampSeenUtc'] = $currentMaxTsUtc
    $state['lastPackageName'] = $packageFileName
    $state['lastPackageSha256'] = $publishedSha256
    $state['lastObjectCount'] = $exportedCountForReceipt
    $state['pendingAttempt'] = $null
    Save-SyncStateAtomic -State $state

    Write-ResultJson -ExitCode 0 -Payload ([ordered]@{
        status = 'ok'
        exitCode = 0
        stage = 'completed'
        receipt = [ordered]@{
            windowStartUtc = $windowStartUtc
            windowEndUtc = $windowEndUtc
            packageName = $packageFileName
            packageSha256 = $publishedSha256
            exportedCount = $exportedCountForReceipt
            expectedMissingCount = $syncReport.Summary.ExpectedMissingCount
            skippedOlderLastUpdate = $syncReport.Summary.SkippedOlderLastUpdate
            kbMetadataUpdated = (Test-Path -LiteralPath $kbMetadataPath -PathType Leaf)
            indexRebuilt = $true
            sourceMaskDegraded = $false
            archivedPath = $archivedPath
            archivedSha256Verified = $true
            windowStableRechecked = $true
            advancedToUtc = $windowEndUtc
        }
    })
}
catch {
    Write-ResultJson -ExitCode 90 -Payload ([ordered]@{
        status = 'error'
        exitCode = 90
        stage = 'internal-error'
        blockingReasons = @($_.Exception.Message)
    })
}
finally {
    if ($null -ne $transferAreaMutex) {
        Exit-XpzTransferAreaLock -Mutex $transferAreaMutex
    }
}
