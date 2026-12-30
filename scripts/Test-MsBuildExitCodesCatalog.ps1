#requires -Version 7.4

<#
.SYNOPSIS
    Valida scripts/msbuild-exit-codes.catalog.json e paridade com exits nos wrappers MSBuild.

.DESCRIPTION
    Gate mecanico: parse JSON, schema mínimo, anexo de causes para exit 46, presenca de 48,
    e exits literais nos wrappers prioritarios documentados no catalogo.
#>

[CmdletBinding()]
param(
    [string]$RootPath = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path,

    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$catalogPath = Join-Path $PSScriptRoot 'msbuild-exit-codes.catalog.json'
$findings = [System.Collections.Generic.List[object]]::new()

function Add-Finding {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Code,

        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    $findings.Add([pscustomobject]@{
            code    = $Code
            message = $Message
        })
}

$wrapperScanList = @(
    'Invoke-GeneXusKbBuildAll.ps1'
    'Invoke-GeneXusKbSpecifyGenerate.ps1'
    'Test-GeneXusXpzImportPreview.ps1'
    'Invoke-GeneXusXpzImport.ps1'
    'Invoke-GeneXusXpzImportThenBuild.ps1'
    'Invoke-GeneXusXpzExport.ps1'
    'Open-GeneXusKbHeadless.ps1'
    'Get-GeneXusKbProperty.ps1'
    'Test-GeneXusKbConsistency.ps1'
    'Start-GeneXusKbBuildDetached.ps1'
    'Test-GeneXusMsBuildSetup.ps1'
    'Invoke-GeneXusKbListObjects.ps1'
    'Invoke-GeneXusIncrementalSync.ps1'
)

if (-not (Test-Path -LiteralPath $catalogPath -PathType Leaf)) {
    Add-Finding -Code 'CATALOG_MISSING' -Message "Arquivo ausente: $catalogPath"
}
else {
    $raw = [System.IO.File]::ReadAllText($catalogPath)
    try {
        $catalog = $raw | ConvertFrom-Json -Depth 20
    }
    catch {
        Add-Finding -Code 'CATALOG_JSON_PARSE' -Message $_.Exception.Message
        $catalog = $null
    }

    if ($null -ne $catalog) {
        foreach ($requiredTop in @('schemaVersion', 'lastUpdated', 'legend', 'codes')) {
            if (-not ($catalog.PSObject.Properties.Name -contains $requiredTop)) {
                Add-Finding -Code 'CATALOG_SCHEMA' -Message "Campo top-level ausente: $requiredTop"
            }
        }

        $catalogExits = [System.Collections.Generic.HashSet[int]]::new()
        foreach ($entry in @($catalog.codes)) {
            if ($null -eq $entry.exit) {
                Add-Finding -Code 'CATALOG_SCHEMA' -Message 'Entrada em codes[] sem exit.'
                continue
            }
            [void]$catalogExits.Add([int]$entry.exit)

            if ([int]$entry.exit -eq 46) {
                if (-not $entry.disambiguationRequired) {
                    Add-Finding -Code 'CATALOG_46' -Message 'exit 46 deve ter disambiguationRequired=true.'
                }
                if (@($entry.causes).Count -lt 1) {
                    Add-Finding -Code 'CATALOG_46' -Message 'exit 46 deve ter causes[] nao vazio.'
                }
            }

            if ([int]$entry.exit -eq 48 -and [string]::IsNullOrWhiteSpace($entry.summary)) {
                Add-Finding -Code 'CATALOG_48' -Message 'exit 48 deve ter summary.'
            }

            # Distincao reservado vs emitido (contexto de abertura do OpenHeadless).
            $statusProperty = $entry.PSObject.Properties['status']
            $entryStatus = if ($null -ne $statusProperty) { [string]$statusProperty.Value } else { $null }
            if ($null -ne $entryStatus) {
                if (@('emitido', 'emitido-por-inferencia', 'reservado') -notcontains $entryStatus) {
                    Add-Finding -Code 'CATALOG_STATUS' -Message ("status invalido em exit {0}: '{1}'." -f [int]$entry.exit, $entryStatus)
                }
                if ($entryStatus -eq 'reservado' -and [int]$entry.exit -notin @(23, 24)) {
                    Add-Finding -Code 'CATALOG_STATUS' -Message ("exit {0} marcado 'reservado' fora do conjunto esperado (23/24)." -f [int]$entry.exit)
                }
            }
            if ([int]$entry.exit -in @(23, 24) -and $entryStatus -ne 'reservado') {
                Add-Finding -Code 'CATALOG_STATUS' -Message ("exit {0} deve ter status 'reservado'." -f [int]$entry.exit)
            }
        }

        if (-not $catalogExits.Contains(48)) {
            Add-Finding -Code 'CATALOG_48' -Message 'Catalogo deve documentar exit 48 (Categoria B).'
        }

        $documentedInWrappers = [System.Collections.Generic.HashSet[int]]::new()
        foreach ($entry in @($catalog.codes)) {
            $wrappers = @($entry.wrappers)
            if ($wrappers -contains '*') {
                continue
            }
            foreach ($w in $wrappers) {
                if ($wrapperScanList -contains $w) {
                    [void]$documentedInWrappers.Add([int]$entry.exit)
                }
            }
        }

        # Case-sensitive em "exit N" — evita falso positivo em "ExitCode = N".
        $exitPattern = [regex]::new('(?<![A-Za-z])exit\s+(\d+)\b')
        $exitCodeAssignPattern = [regex]::new('\bexitCode\s*=\s*(\d+)\b', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)

        foreach ($wrapperName in $wrapperScanList) {
            $wrapperPath = Join-Path $PSScriptRoot $wrapperName
            if (-not (Test-Path -LiteralPath $wrapperPath -PathType Leaf)) {
                Add-Finding -Code 'WRAPPER_MISSING' -Message "Wrapper ausente: $wrapperName"
                continue
            }

            $text = [System.IO.File]::ReadAllText($wrapperPath)
            $found = [System.Collections.Generic.HashSet[int]]::new()

            foreach ($m in $exitPattern.Matches($text)) {
                [void]$found.Add([int]$m.Groups[1].Value)
            }
            foreach ($m in $exitCodeAssignPattern.Matches($text)) {
                [void]$found.Add([int]$m.Groups[1].Value)
            }

            foreach ($code in $found) {
                if ($code -eq 0) {
                    continue
                }
                if (-not $catalogExits.Contains($code)) {
                    Add-Finding -Code 'EXIT_UNDOCUMENTED' -Message "exit $code em $wrapperName nao consta em codes[]."
                }
            }
        }

        # Invariante reservado: 23/24 nao podem ser devolvidos como return pelo classificador
        # do OpenHeadless nem pela folha de suporte (nao ha ramo para eles).
        $returnPattern = [regex]::new('(?<![A-Za-z])return\s+(\d+)\b')
        foreach ($classifierTarget in @('Open-GeneXusKbHeadless.ps1', 'GeneXusMsBuildActiveContextSupport.ps1')) {
            $classifierPath = Join-Path $PSScriptRoot $classifierTarget
            if (-not (Test-Path -LiteralPath $classifierPath -PathType Leaf)) {
                Add-Finding -Code 'WRAPPER_MISSING' -Message "Classificador ausente: $classifierTarget"
                continue
            }
            $classifierText = [System.IO.File]::ReadAllText($classifierPath)
            foreach ($m in $returnPattern.Matches($classifierText)) {
                $value = [int]$m.Groups[1].Value
                if ($value -in @(23, 24)) {
                    Add-Finding -Code 'RESERVED_RETURN' -Message ("$classifierTarget devolve return $value (reservado sem ramo).")
                }
            }
        }

        # Lockstep do exit 46: causa 'watcher-sem-monitor-log' deriva os 5 wrappers do
        # proprio catalogo; helper deve conter a atribuicao literal da causa e cada
        # wrapper deve propagar causeId no payload JSON do bloqueio.
        $exit46Entry = @($catalog.codes | Where-Object { [int]$_.exit -eq 46 })[0]
        if ($null -eq $exit46Entry) {
            Add-Finding -Code 'CATALOG_46_CAUSE' -Message 'Entrada de exit 46 ausente no catalogo.'
        }
        else {
            $watcherCause = @($exit46Entry.causes | Where-Object { $_.id -eq 'watcher-sem-monitor-log' })[0]
            if ($null -eq $watcherCause) {
                Add-Finding -Code 'CATALOG_46_CAUSE' -Message "Causa 'watcher-sem-monitor-log' ausente em causes[] do exit 46."
            }
            else {
                $causeWrappers = @($watcherCause.wrappers)
                $expectedWrappers = @(
                    'Invoke-GeneXusKbBuildAll.ps1'
                    'Invoke-GeneXusKbSpecifyGenerate.ps1'
                    'Invoke-GeneXusXpzImport.ps1'
                    'Invoke-GeneXusXpzExport.ps1'
                    'Test-GeneXusXpzImportPreview.ps1'
                )
                foreach ($expected in $expectedWrappers) {
                    if ($causeWrappers -notcontains $expected) {
                        Add-Finding -Code 'CATALOG_46_CAUSE' -Message "Wrapper esperado ausente na causa 'watcher-sem-monitor-log': $expected"
                    }
                }
                foreach ($w in $causeWrappers) {
                    if ($expectedWrappers -notcontains $w) {
                        Add-Finding -Code 'CATALOG_46_CAUSE' -Message "Wrapper inesperado na causa 'watcher-sem-monitor-log': $w"
                    }
                }

                $watcherSupportPath = Join-Path $PSScriptRoot 'GeneXusMsBuildWatcherSupport.ps1'
                if (-not (Test-Path -LiteralPath $watcherSupportPath -PathType Leaf)) {
                    Add-Finding -Code 'WRAPPER_MISSING' -Message "Helper ausente: GeneXusMsBuildWatcherSupport.ps1"
                }
                else {
                    $supportText = [System.IO.File]::ReadAllText($watcherSupportPath)
                    if ($supportText -notmatch 'causeId\s*=\s*''watcher-sem-monitor-log''') {
                        Add-Finding -Code 'CAUSEID_LITERAL' -Message "Helper GeneXusMsBuildWatcherSupport.ps1 deve conter a atribuicao literal causeId = 'watcher-sem-monitor-log'."
                    }
                }

                foreach ($w in $causeWrappers) {
                    $wrapperPath = Join-Path $PSScriptRoot $w
                    if (-not (Test-Path -LiteralPath $wrapperPath -PathType Leaf)) {
                        Add-Finding -Code 'WRAPPER_MISSING' -Message "Wrapper ausente: $w"
                        continue
                    }
                    $text = [System.IO.File]::ReadAllText($wrapperPath)
                    if ($text -notmatch 'causeId\s*=\s*\$watcherParameterValidation\.causeId') {
                        Add-Finding -Code 'CAUSEID_MISSING' -Message "Wrapper $w deve propagar causeId = `$watcherParameterValidation.causeId no payload de exit 46."
                    }
                }
            }

            $importWatcherCause = @($exit46Entry.causes | Where-Object { $_.id -eq 'import-real-sem-watcher' })[0]
            if ($null -eq $importWatcherCause) {
                Add-Finding -Code 'CATALOG_46_CAUSE' -Message "Causa 'import-real-sem-watcher' ausente em causes[] do exit 46."
            }
            else {
                $expectedImportWatcherWrappers = @(
                    'Invoke-GeneXusXpzImport.ps1'
                    'Invoke-GeneXusXpzImportThenBuild.ps1'
                )
                $actualImportWatcherWrappers = @($importWatcherCause.wrappers)
                foreach ($expected in $expectedImportWatcherWrappers) {
                    if ($actualImportWatcherWrappers -notcontains $expected) {
                        Add-Finding -Code 'CATALOG_46_CAUSE' -Message "Wrapper esperado ausente na causa 'import-real-sem-watcher': $expected"
                    }
                }
                foreach ($w in $actualImportWatcherWrappers) {
                    if ($expectedImportWatcherWrappers -notcontains $w) {
                        Add-Finding -Code 'CATALOG_46_CAUSE' -Message "Wrapper inesperado na causa 'import-real-sem-watcher': $w"
                    }
                }
                foreach ($w in $actualImportWatcherWrappers) {
                    $wrapperPath = Join-Path $PSScriptRoot $w
                    if (-not (Test-Path -LiteralPath $wrapperPath -PathType Leaf)) {
                        Add-Finding -Code 'WRAPPER_MISSING' -Message "Wrapper ausente: $w"
                        continue
                    }
                    $text = [System.IO.File]::ReadAllText($wrapperPath)
                    if ($text -notmatch 'causeId\s*=\s*''import-real-sem-watcher''') {
                        Add-Finding -Code 'CAUSEID_LITERAL' -Message "Wrapper $w deve conter a atribuicao literal causeId = 'import-real-sem-watcher'."
                    }
                }
            }
        }
    }
}

$ok = ($findings.Count -eq 0)
$result = [ordered]@{
    ok       = $ok
    catalog  = 'scripts/msbuild-exit-codes.catalog.json'
    findings = @($findings)
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 6
}
else {
    if ($ok) {
        Write-Output 'MSBUILD_EXIT_CODES_CATALOG_OK'
    }
    else {
        foreach ($f in $findings) {
            Write-Output ("{0}: {1}" -f $f.code, $f.message)
        }
    }
}

if (-not $ok) {
    exit 1
}

exit 0
