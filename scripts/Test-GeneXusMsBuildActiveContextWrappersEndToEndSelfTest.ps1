#requires -Version 7.4

<#
.SYNOPSIS
    E2E in-repo dos wrappers Export/Import/Preview com MSBuild falso, GeneXusDir falso e
    assembly sintetica minima (fixtures/msbuild-e2e/SyntheticGeneXusMsBuildTasks.cs).

.DESCRIPTION
    Passa pelo probe real e pela reflexao de Genexus.MsBuild.Tasks.dll (dai a assembly sintetica).
    Cobre: teste decisivo dos sinais (observedContext = compactSignals = arquivo de sinais; uma
    leitura + troca pedida + sem falha de Set => efetivo nulo), troca bem-sucedida, Set falho com
    bloqueio citando a abertura, exits preservados (41/31) e assercao estrutural no .msbuild.
    Cobre tambem o default ExportKbInfo=true do Export: origem (default/caller), valor efetivo,
    rebaixamento com aviso quando a task nao expoe ExportKBInfo (variantes da assembly em
    processo filho) e exit 34 apenas para true explicito sem nenhuma das propriedades.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        throw $Message
    }
}

$fixtureSourcePath = Join-Path $PSScriptRoot 'fixtures\msbuild-e2e\SyntheticGeneXusMsBuildTasks.cs'
if (-not (Test-Path -LiteralPath $fixtureSourcePath -PathType Leaf)) {
    throw "Fixture C# nao encontrada: $fixtureSourcePath"
}

$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('gx-wrappers-e2e-selftest-' + [System.Guid]::NewGuid().ToString('N'))
$syntheticDllPath = Join-Path $testRoot 'Genexus.MsBuild.Tasks.dll'

function Invoke-WrapperScenario {
    param(
        [ValidateSet('Export', 'Import', 'Preview')][string]$Wrapper,
        [string]$ScenarioRoot,
        [string[]]$StdOutCmdLines = @(),
        [string[]]$StdErrCmdLines = @(),
        [int]$FakeExitCode = 0,
        [string]$EnvironmentName,
        [hashtable]$Selection,
        [string]$FullExportCatalogOverridePath,
        # Variante da assembly sintetica (ex.: sem ExportKBInfo). Exige -InChildProcess:
        # o wrapper le a assembly por LoadFrom e, no mesmo processo, a identidade ja
        # carregada pelos cenarios anteriores prevaleceria.
        [string]$TasksDllPath,
        [string]$ScriptsRoot = $PSScriptRoot,
        [switch]$InChildProcess,
        [hashtable]$ExtraArgs,
        [switch]$SkipDefaultImportWatcherEscape
    )

    $fakeGeneXusDirectory = Join-Path $ScenarioRoot 'GeneXus'
    $fakeKbDirectory = Join-Path $ScenarioRoot 'Kb'
    $workingDirectory = Join-Path $ScenarioRoot 'work'
    $logPath = Join-Path $ScenarioRoot 'result.json'
    $fakeMsBuildPath = Join-Path $ScenarioRoot 'fake-msbuild.cmd'

    foreach ($directory in @($fakeGeneXusDirectory, $fakeKbDirectory, $workingDirectory)) {
        [System.IO.Directory]::CreateDirectory($directory) | Out-Null
    }

    [System.IO.File]::WriteAllText((Join-Path $fakeGeneXusDirectory 'Genexus.Tasks.targets'), '<Project />', [System.Text.UTF8Encoding]::new($false))
    $sourceDllPath = $syntheticDllPath
    if (-not [string]::IsNullOrWhiteSpace($TasksDllPath)) {
        if (-not $InChildProcess) { throw 'TasksDllPath exige -InChildProcess.' }
        $sourceDllPath = $TasksDllPath
    }
    Copy-Item -LiteralPath $sourceDllPath -Destination (Join-Path $fakeGeneXusDirectory 'Genexus.MsBuild.Tasks.dll') -Force

    $cmdLines = @('@echo off') + $StdOutCmdLines + $StdErrCmdLines + @('exit /b {0}' -f $FakeExitCode)
    [System.IO.File]::WriteAllText($fakeMsBuildPath, ($cmdLines -join "`r`n") + "`r`n", [System.Text.Encoding]::ASCII)

    # Pacote de entrada (Import/Preview) e/ou saida previa (Export) existente.
    $xpzPath = Join-Path $workingDirectory 'pkg.xpz'
    [System.IO.File]::WriteAllText($xpzPath, 'dummy', [System.Text.UTF8Encoding]::new($false))

    $wrapperArgs = @{
        KbPath           = $fakeKbDirectory
        WorkingDirectory = $workingDirectory
        LogPath          = $logPath
        GeneXusDir       = $fakeGeneXusDirectory
        MsBuildPath      = $fakeMsBuildPath
    }
    switch ($Wrapper) {
        'Export' {
            $wrapperPath = Join-Path $ScriptsRoot 'Invoke-GeneXusXpzExport.ps1'
            $wrapperArgs.XpzPath = $xpzPath
            $wrapperArgs.ExportAll = 'true'
        }
        'Import' {
            $wrapperPath = Join-Path $ScriptsRoot 'Invoke-GeneXusXpzImport.ps1'
            $wrapperArgs.InputPath = $xpzPath
            if (-not $SkipDefaultImportWatcherEscape.IsPresent) {
                $wrapperArgs.AllowWithoutWatcher = $true
                $wrapperArgs.WithoutWatcherReason = 'self-test com MSBuild falso'
            }
        }
        'Preview' {
            $wrapperPath = Join-Path $ScriptsRoot 'Test-GeneXusXpzImportPreview.ps1'
            $wrapperArgs.InputPath = $xpzPath
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) { $wrapperArgs.EnvironmentName = $EnvironmentName }
    if (-not [string]::IsNullOrWhiteSpace($FullExportCatalogOverridePath)) { $wrapperArgs.CatalogOverridePath = $FullExportCatalogOverridePath }

    if ($null -ne $Selection) {
        if ($Wrapper -eq 'Export') {
            $wrapperArgs.ExportAll = 'false'
            $wrapperArgs.ObjectList = 'Procedure:Demo'
        } else {
            $wrapperArgs.IncludeItems = 'Procedure:Demo'
        }
        foreach ($key in $Selection.Keys) {
            $wrapperArgs[$key] = $Selection[$key]
        }
    }

    if ($null -ne $ExtraArgs) {
        foreach ($key in $ExtraArgs.Keys) {
            $wrapperArgs[$key] = $ExtraArgs[$key]
        }
    }

    if ($InChildProcess) {
        $childArgs = [System.Collections.Generic.List[string]]::new()
        foreach ($key in $wrapperArgs.Keys) {
            $childArgs.Add("-$key")
            $childArgs.Add([string]$wrapperArgs[$key])
        }
        $wrapperOutput = & $script:PwshPath -NoProfile -File $wrapperPath @childArgs
        $wrapperExitCode = $LASTEXITCODE
    } else {
        $wrapperOutput = & $wrapperPath @wrapperArgs
        $wrapperExitCode = $LASTEXITCODE
    }
    $jsonText = @($wrapperOutput) -join [Environment]::NewLine

    return [ordered]@{
        ExitCode   = $wrapperExitCode
        Diagnostic = ($jsonText | ConvertFrom-Json -Depth 20)
    }
}

function Get-SignalsFilePath {
    param($Diagnostic, [string]$Wrapper)
    if ($Wrapper -eq 'Export') { return [string]$Diagnostic.artifacts.ExportSignalsPath }
    return [string]$Diagnostic.artifacts.SignalsPath
}

function Get-CompactSignals {
    # Export expoe compactSignals no topo; Import/Preview o aninham em stdoutSignals.compactSignals.
    param($Diagnostic, [string]$Wrapper)
    if ($Diagnostic.PSObject.Properties['compactSignals'] -and $null -ne $Diagnostic.compactSignals) { return $Diagnostic.compactSignals }
    if ($Diagnostic.PSObject.Properties['stdoutSignals'] -and $Diagnostic.stdoutSignals.PSObject.Properties['compactSignals'] -and $null -ne $Diagnostic.stdoutSignals.compactSignals) { return $Diagnostic.stdoutSignals.compactSignals }
    throw "[$Wrapper] compactSignals nao encontrado no diagnostico."
}

function Assert-DecisiveSignals {
    param($Diagnostic, [string]$Wrapper, [string]$ExpectedAtOpen)

    Assert-True -Condition ($null -eq $Diagnostic.observedContext.ActiveEnvironment) -Message ("[$Wrapper] observedContext.ActiveEnvironment deveria ser nulo (troca sem leitura posterior); recebeu '{0}'." -f $Diagnostic.observedContext.ActiveEnvironment)
    Assert-True -Condition ([string]$Diagnostic.observedContext.ActiveEnvironmentAtOpen -eq $ExpectedAtOpen) -Message ("[$Wrapper] observedContext.ActiveEnvironmentAtOpen deveria ser '{0}'." -f $ExpectedAtOpen)

    $compactSignals = Get-CompactSignals -Diagnostic $Diagnostic -Wrapper $Wrapper
    Assert-True -Condition ($null -eq $compactSignals.activeEnvironment) -Message ("[$Wrapper] compactSignals.activeEnvironment deveria ser nulo." -f $compactSignals.activeEnvironment)
    Assert-True -Condition ([string]$compactSignals.activeEnvironmentAtOpen -eq $ExpectedAtOpen) -Message ("[$Wrapper] compactSignals.activeEnvironmentAtOpen deveria ser '{0}'." -f $ExpectedAtOpen)

    $signalsFilePath = Get-SignalsFilePath -Diagnostic $Diagnostic -Wrapper $Wrapper
    Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($signalsFilePath) -and (Test-Path -LiteralPath $signalsFilePath -PathType Leaf)) -Message ("[$Wrapper] arquivo de sinais ausente: {0}" -f $signalsFilePath)
    $fileSignals = [System.IO.File]::ReadAllText($signalsFilePath) | ConvertFrom-Json -Depth 20
    Assert-True -Condition ($null -eq $fileSignals.activeEnvironment) -Message "[$Wrapper] arquivo de sinais: activeEnvironment deveria ser nulo."
    Assert-True -Condition ([string]$fileSignals.activeEnvironmentAtOpen -eq $ExpectedAtOpen) -Message ("[$Wrapper] arquivo de sinais: activeEnvironmentAtOpen deveria ser '{0}'." -f $ExpectedAtOpen)
}

$script:PwshPath = (Get-Process -Id $PID).Path

function New-SyntheticTasksVariant {
    # Compila, em processo filho, uma variante da fixture com a propriedade ExportKBInfo
    # trocada (ou removida). O filho evita carregar no processo do teste uma segunda
    # assembly com a mesma identidade.
    param([string]$Name, [string]$Replacement)

    $propertyLine = 'public string ExportKBInfo { get; set; }'
    $source = [System.IO.File]::ReadAllText($fixtureSourcePath)
    if (-not $source.Contains($propertyLine)) {
        throw "Fixture sem a linha esperada: $propertyLine"
    }
    $variantDirectory = Join-Path $testRoot ('tasks-' + $Name)
    [System.IO.Directory]::CreateDirectory($variantDirectory) | Out-Null
    $variantSourcePath = Join-Path $variantDirectory 'SyntheticGeneXusMsBuildTasks.cs'
    $variantDllPath = Join-Path $variantDirectory 'Genexus.MsBuild.Tasks.dll'
    [System.IO.File]::WriteAllText($variantSourcePath, $source.Replace($propertyLine, $Replacement), [System.Text.UTF8Encoding]::new($false))
    $compileCommand = "Add-Type -TypeDefinition ([System.IO.File]::ReadAllText('$variantSourcePath')) -OutputAssembly '$variantDllPath'"
    & $script:PwshPath -NoProfile -Command $compileCommand
    Assert-True (($LASTEXITCODE -eq 0) -and (Test-Path -LiteralPath $variantDllPath -PathType Leaf)) "Falha ao compilar a variante '$Name' da assembly sintetica."
    return $variantDllPath
}

function Assert-ExportKbInfo {
    # Confere requestedContext, strategyTrace e o .msbuild gerado para ExportKbInfo.
    param(
        $Result,
        [string]$Label,
        [int]$ExpectedExit = 0,
        [string]$Requested,
        [string]$Source,
        [string]$Effective,
        [string]$EmittedProperty,
        [bool]$ExpectDowngradeWarning = $false
    )

    $diagnostic = $Result.Diagnostic
    Assert-True ($Result.ExitCode -eq $ExpectedExit) ("[$Label] exit esperado {0}; recebeu {1} ({2})." -f $ExpectedExit, $Result.ExitCode, $diagnostic.summary)
    $context = $diagnostic.requestedContext
    Assert-True ([string]$context.ExportKbInfo -eq $Requested) ("[$Label] requestedContext.ExportKbInfo esperado '{0}'; recebeu '{1}'." -f $Requested, $context.ExportKbInfo)
    Assert-True ([string]$context.ExportKbInfoSource -eq $Source) ("[$Label] ExportKbInfoSource esperado '{0}'; recebeu '{1}'." -f $Source, $context.ExportKbInfoSource)
    Assert-True ([string]$context.ExportKbInfoEffective -eq $Effective) ("[$Label] ExportKbInfoEffective esperado '{0}'; recebeu '{1}'." -f $Effective, $context.ExportKbInfoEffective)

    $traceLine = 'ExportKbInfo: pedido={0}; origem={1}; efetivo={2};' -f $Requested, $Source, $Effective
    $traceHits = @($diagnostic.strategyTrace | Where-Object { ([string]$_).StartsWith($traceLine, [System.StringComparison]::Ordinal) })
    Assert-True ($traceHits.Count -eq 1) ("[$Label] strategyTrace deveria ter uma linha iniciando com '{0}'." -f $traceLine)

    $downgradeWarnings = @($diagnostic.warnings | Where-Object { ([string]$_) -match '^ExportKbInfo: default true rebaixado' })
    if ($ExpectDowngradeWarning) {
        Assert-True ($downgradeWarnings.Count -eq 1) "[$Label] aviso de rebaixamento esperado em warnings."
    } else {
        Assert-True ($downgradeWarnings.Count -eq 0) "[$Label] aviso de rebaixamento inesperado em warnings."
    }

    if ($ExpectedExit -ne 0) { return }
    $msBuildText = [System.IO.File]::ReadAllText([string]$diagnostic.artifacts.MsBuildFilePath)
    Assert-True ($msBuildText.Contains("<ExportKbInfo>$Effective</ExportKbInfo>")) "[$Label] .msbuild deveria declarar <ExportKbInfo>$Effective</ExportKbInfo>."
    foreach ($propertyName in @('ExportKBInfo', 'ExportKBProperties')) {
        $attribute = $propertyName + '="$(ExportKbInfo)"'
        $shouldEmit = ($propertyName -eq $EmittedProperty)
        Assert-True ($msBuildText.Contains($attribute) -eq $shouldEmit) ("[$Label] atributo {0} no .msbuild: esperado presente={1}." -f $propertyName, $shouldEmit)
    }
}

try {
    [System.IO.Directory]::CreateDirectory($testRoot) | Out-Null
    Add-Type -TypeDefinition ([System.IO.File]::ReadAllText($fixtureSourcePath)) -OutputAssembly $syntheticDllPath

    $decisiveLines = @("echo The active environment is 'EnvOpen'")

    # Teste decisivo dos sinais nos tres wrappers.
    foreach ($wrapper in @('Export', 'Import', 'Preview')) {
        $result = Invoke-WrapperScenario -Wrapper $wrapper -ScenarioRoot (Join-Path $testRoot ("decisive-" + $wrapper.ToLower())) -EnvironmentName 'EnvRequested' -StdOutCmdLines $decisiveLines
        Assert-True -Condition ($result.ExitCode -eq 0) -Message ("[$wrapper] decisivo deveria dar exit 0; recebeu {0} ({1})." -f $result.ExitCode, $result.Diagnostic.summary)
        Assert-DecisiveSignals -Diagnostic $result.Diagnostic -Wrapper $wrapper -ExpectedAtOpen 'EnvOpen'
    }

    $sourceRoot = Join-Path $testRoot 'ObjetosDaKbEmXml'
    [void][IO.Directory]::CreateDirectory($sourceRoot)
    $indexPath = Join-Path $testRoot 'index.sqlite'
    $indexOutput = & python (Join-Path $PSScriptRoot 'Build-KbIntelligenceIndex.py') --source-root $sourceRoot --output-path $indexPath
    Assert-True ($LASTEXITCODE -eq 0) "Falha ao criar índice sintético: $indexOutput"
    $missingOverride = Join-Path $testRoot 'missing-override.json'

    foreach ($wrapper in @('Export', 'Import', 'Preview')) {
        $expectedStage = if ($wrapper -eq 'Export') { 'pre-export-identity' } else { 'pre-import-identity' }
        foreach ($withIndex in @($false, $true)) {
            $scenarioRoot = Join-Path $testRoot "$wrapper-selective-index-$withIndex"
            $selection = @{ CatalogOverridePath = $missingOverride }
            if ($withIndex) { $selection.IndexPath = $indexPath }
            $blocked = Invoke-WrapperScenario -Wrapper $wrapper -ScenarioRoot $scenarioRoot `
                -Selection $selection -FakeExitCode 99 -StdOutCmdLines @(
                    'echo task-started> "%~dp0task-started.txt"'
                )
            Assert-True ($blocked.ExitCode -eq 35 -and $blocked.Diagnostic.exitCode -eq 35 -and $blocked.Diagnostic.stage -eq $expectedStage) "[$wrapper] esperado exit 35 em $expectedStage (índice=$withIndex): $($blocked.Diagnostic.summary)"
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $scenarioRoot 'task-started.txt'))) "[$wrapper] MSBuild não deve iniciar após bloqueio seletivo."
            if ($wrapper -eq 'Export') {
                $blockedContext = $blocked.Diagnostic.requestedContext
                Assert-True ([string]$blockedContext.ExportKbInfo -eq 'true' -and [string]$blockedContext.ExportKbInfoSource -eq 'default') "[Export] bloqueio $expectedStage deve registrar ExportKbInfo pedido e origem."
                Assert-True ($null -ne $blockedContext.PSObject.Properties['ExportKbInfoEffective'] -and $null -eq $blockedContext.ExportKbInfoEffective) "[Export] bloqueio $expectedStage deve registrar ExportKbInfoEffective nulo (anterior à checagem de suporte)."
            }
            $preflight = $blocked.Diagnostic.objectListPreflight
            Assert-True ($preflight.preflightEnabled -and -not $preflight.preflightSkipped -and $preflight.items.Count -eq 0) "[$wrapper] envelope de pré-validação incorreto."
            $diagnostic = $preflight.PSObject.Properties['catalogOverrideDiagnostic']
            if ($withIndex) {
                Assert-True ($diagnostic.Value.reason -eq 'override-path-unavailable' -and $null -ne $preflight.lastIndexBuildAt) "[$wrapper] diagnóstico de catálogo ou timestamp ausente."
            } else {
                Assert-True ($null -eq $diagnostic -and $null -eq $preflight.lastIndexBuildAt) "[$wrapper] ausência de índice deve ter prioridade."
            }
        }
    }

    $allowed = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'selective-ready') `
        -Selection @{ IndexPath = $indexPath } -EnvironmentName 'EnvRequested' -StdOutCmdLines $decisiveLines
    $allowedPreflight = $allowed.Diagnostic.objectListPreflight
    Assert-True ($allowed.ExitCode -eq 0 -and $allowedPreflight.items[0].status -eq 'not_in_index') 'Índice válido deve permitir pré-validação com aviso.'
    Assert-True ($null -eq $allowedPreflight.PSObject.Properties['catalogOverrideDiagnostic']) 'Pré-validação concluída deve omitir diagnóstico de catálogo.'
    Assert-True ($null -eq $allowed.Diagnostic.requestedContext.PSObject.Properties['CatalogOverridePath']) 'Seleção sem override explícito deve omitir o campo.'

    $validOverride = Join-Path $testRoot 'valid-override.json'
    [IO.File]::WriteAllText($validOverride, '{"types":{}}')
    $relativeOverride = [IO.Path]::GetRelativePath((Get-Location).Path, $validOverride)
    $explicit = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'selective-explicit') `
        -Selection @{ IndexPath = $indexPath; CatalogOverridePath = $relativeOverride } -StdOutCmdLines $decisiveLines
    Assert-True ($explicit.ExitCode -eq 0 -and $explicit.Diagnostic.requestedContext.CatalogOverridePath -eq $validOverride) 'Seleção deve registrar o caminho absoluto do override explícito.'
    $fullWithOverride = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'full-explicit') `
        -FullExportCatalogOverridePath $validOverride -StdOutCmdLines $decisiveLines
    Assert-True ($fullWithOverride.ExitCode -eq 0 -and $null -eq $fullWithOverride.Diagnostic.requestedContext.PSObject.Properties['CatalogOverridePath']) 'Export completo deve omitir o campo.'

    # ExportKbInfo: default true na seletiva e na completa; false explicito respeitado.
    Assert-ExportKbInfo -Result $allowed -Label 'ExportKbInfo seletiva default' -Requested 'true' -Source 'default' -Effective 'true' -EmittedProperty 'ExportKBInfo'
    Assert-ExportKbInfo -Result $fullWithOverride -Label 'ExportKbInfo completa default' -Requested 'true' -Source 'default' -Effective 'true' -EmittedProperty 'ExportKBInfo'
    $selectiveFalse = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-selective-false') `
        -Selection @{ IndexPath = $indexPath; ExportKbInfo = 'false' } -StdOutCmdLines $decisiveLines
    Assert-ExportKbInfo -Result $selectiveFalse -Label 'ExportKbInfo seletiva false explicito' -Requested 'false' -Source 'caller' -Effective 'false' -EmittedProperty 'ExportKBInfo'

    # Bloqueio pre-validate (diretorio pai do XPZ inexistente): campos registrados, efetivo nulo.
    $preValidate = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-pre-validate') `
        -ExtraArgs @{ XpzPath = (Join-Path $testRoot 'kbinfo-pre-validate\missing-dir\pkg.xpz') } -StdOutCmdLines $decisiveLines
    Assert-True ($preValidate.ExitCode -eq 33 -and [string]$preValidate.Diagnostic.stage -eq 'pre-validate') ("[ExportKbInfo pre-validate] esperado exit 33 em pre-validate; recebeu {0} em '{1}'." -f $preValidate.ExitCode, $preValidate.Diagnostic.stage)
    $preValidateContext = $preValidate.Diagnostic.requestedContext
    Assert-True ([string]$preValidateContext.ExportKbInfo -eq 'true' -and [string]$preValidateContext.ExportKbInfoSource -eq 'default') '[ExportKbInfo pre-validate] deve registrar ExportKbInfo pedido e origem.'
    Assert-True ($null -ne $preValidateContext.PSObject.Properties['ExportKbInfoEffective'] -and $null -eq $preValidateContext.ExportKbInfoEffective) '[ExportKbInfo pre-validate] deve registrar ExportKbInfoEffective nulo.'

    # Task sem ExportKBInfo: variantes da assembly, cada cenario em processo filho.
    $noPropertyDll = New-SyntheticTasksVariant -Name 'no-kbinfo' -Replacement ''
    $propertiesOnlyDll = New-SyntheticTasksVariant -Name 'kbproperties-only' -Replacement 'public string ExportKBProperties { get; set; }'

    $noPropertyDefault = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-noprop-default') `
        -TasksDllPath $noPropertyDll -InChildProcess -StdOutCmdLines $decisiveLines
    Assert-ExportKbInfo -Result $noPropertyDefault -Label 'ExportKbInfo sem suporte default' -Requested 'true' -Source 'default' -Effective 'false' -EmittedProperty '' -ExpectDowngradeWarning $true

    $noPropertyFalse = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-noprop-false') `
        -TasksDllPath $noPropertyDll -InChildProcess -ExtraArgs @{ ExportKbInfo = 'false' } -StdOutCmdLines $decisiveLines
    Assert-ExportKbInfo -Result $noPropertyFalse -Label 'ExportKbInfo sem suporte false explicito' -Requested 'false' -Source 'caller' -Effective 'false' -EmittedProperty ''

    $noPropertyTrue = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-noprop-true') `
        -TasksDllPath $noPropertyDll -InChildProcess -ExtraArgs @{ ExportKbInfo = 'true' } -StdOutCmdLines $decisiveLines
    Assert-ExportKbInfo -Result $noPropertyTrue -Label 'ExportKbInfo sem suporte true explicito' -ExpectedExit 34 -Requested 'true' -Source 'caller' -Effective 'true'
    Assert-True ([string]$noPropertyTrue.Diagnostic.stage -eq 'task-support') '[ExportKbInfo sem suporte true explicito] stage esperado task-support.'

    $propertiesOnlyDefault = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-propsonly-default') `
        -TasksDllPath $propertiesOnlyDll -InChildProcess -StdOutCmdLines $decisiveLines
    Assert-ExportKbInfo -Result $propertiesOnlyDefault -Label 'ExportKbInfo so ExportKBProperties default' -Requested 'true' -Source 'default' -Effective 'false' -EmittedProperty 'ExportKBProperties' -ExpectDowngradeWarning $true

    $propertiesOnlyTrue = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'kbinfo-propsonly-true') `
        -TasksDllPath $propertiesOnlyDll -InChildProcess -ExtraArgs @{ ExportKbInfo = 'true' } -StdOutCmdLines $decisiveLines
    Assert-ExportKbInfo -Result $propertiesOnlyTrue -Label 'ExportKbInfo so ExportKBProperties true explicito' -Requested 'true' -Source 'caller' -Effective 'true' -EmittedProperty 'ExportKBProperties'

    $invalidOverride = Join-Path $testRoot 'invalid-override.json'
    [IO.File]::WriteAllText($invalidOverride, '{"upstreamPending":"invalid"}')
    foreach ($wrapper in @('Export', 'Import', 'Preview')) {
        $invalid = Invoke-WrapperScenario -Wrapper $wrapper -ScenarioRoot (Join-Path $testRoot "$wrapper-invalid-override") `
            -Selection @{ IndexPath = $indexPath; CatalogOverridePath = $invalidOverride }
        Assert-True ($invalid.ExitCode -eq 90) "[$wrapper] conteúdo de override inválido deve preservar exit 90."
    }

    # Troca bem-sucedida (Export): efetivo = leitura posterior; AtOpen = abertura.
    $exportSwap = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'swap-export') -EnvironmentName 'EnvB' -StdOutCmdLines @(
        "echo The active environment is 'EnvA'",
        'echo ^> Set Active Environment Sucesso',
        "echo The active environment is 'EnvB'"
    )
    Assert-True -Condition ($exportSwap.ExitCode -eq 0) -Message ("[Export] troca OK deveria dar exit 0; recebeu {0}." -f $exportSwap.ExitCode)
    Assert-True -Condition ([string]$exportSwap.Diagnostic.observedContext.ActiveEnvironment -eq 'EnvB') -Message ("[Export] ActiveEnvironment deveria ser 'EnvB'.")
    Assert-True -Condition ([string]$exportSwap.Diagnostic.observedContext.ActiveEnvironmentAtOpen -eq 'EnvA') -Message "[Export] ActiveEnvironmentAtOpen deveria ser 'EnvA'."

    # Estrutural no .msbuild do Export: Get(AtOpen) antes do Set; Set antes do Get efetivo.
    $exportMsBuild = [System.IO.File]::ReadAllText([string]$exportSwap.Diagnostic.artifacts.MsBuildFilePath)
    $firstGet = $exportMsBuild.IndexOf('<GetActiveEnvironment', [System.StringComparison]::Ordinal)
    $set = $exportMsBuild.IndexOf('<SetActiveEnvironment', [System.StringComparison]::Ordinal)
    $lastGet = $exportMsBuild.LastIndexOf('<GetActiveEnvironment', [System.StringComparison]::Ordinal)
    Assert-True -Condition ($firstGet -ge 0 -and $firstGet -lt $set -and $set -lt $lastGet) -Message '[Export] ordem Get -> Set -> Get esperada no .msbuild.'

    # Set falho: bloqueio cita a abertura; exits preservados (41 Export / 31 Import-Preview).
    $exportSetFailed = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'set-failed-export') -EnvironmentName 'EnvRequested' -FakeExitCode 1 -StdOutCmdLines @(
        "echo The active environment is 'EnvOpen'",
        "echo Ambiente 'EnvRequested' nao existe",
        'echo error : ^> Set Active Environment falhou'
    )
    Assert-True -Condition ($exportSetFailed.ExitCode -eq 41) -Message ("[Export] Set falho + MSBuild != 0 deveria preservar exit 41; recebeu {0}." -f $exportSetFailed.ExitCode)
    $exportReason = @($exportSetFailed.Diagnostic.blockingReasons | Where-Object { [string]$_ -match '^SetActiveEnvironment falhou' })
    Assert-True -Condition ($exportReason.Count -eq 1 -and $exportReason[0] -match "abertura era 'EnvOpen'") -Message ("[Export] bloqueio deveria citar a abertura 'EnvOpen'; recebeu '{0}'." -f ($exportReason -join ' / '))

    foreach ($wrapper in @('Import', 'Preview')) {
        $setFailed = Invoke-WrapperScenario -Wrapper $wrapper -ScenarioRoot (Join-Path $testRoot ("set-failed-" + $wrapper.ToLower())) -EnvironmentName 'EnvRequested' -FakeExitCode 1 -StdOutCmdLines @(
            "echo The active environment is 'EnvOpen'",
            "echo Ambiente 'EnvRequested' nao existe",
            'echo error : ^> Set Active Environment falhou'
        )
        Assert-True -Condition ($setFailed.ExitCode -eq 31) -Message ("[$wrapper] Set falho + MSBuild != 0 deveria preservar exit 31; recebeu {0}." -f $setFailed.ExitCode)
        $reason = @($setFailed.Diagnostic.blockingReasons | Where-Object { [string]$_ -match '^SetActiveEnvironment falhou' })
        Assert-True -Condition ($reason.Count -eq 1 -and $reason[0] -match "abertura era 'EnvOpen'") -Message ("[$wrapper] bloqueio deveria citar a abertura 'EnvOpen'; recebeu '{0}'." -f ($reason -join ' / '))
    }

    # Preview: Open SEM CaptureOutput (preservado).
    $previewOpen = [System.IO.File]::ReadAllText([string](Invoke-WrapperScenario -Wrapper 'Preview' -ScenarioRoot (Join-Path $testRoot 'preview-open') -StdOutCmdLines $decisiveLines).Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($previewOpen -match [regex]::Escape('<OpenKnowledgeBase Directory="$(KBPath)" />')) -Message '[Preview] OpenKnowledgeBase deve permanecer sem CaptureOutput.'

    # --- Raiz paralela (plano v10, D5): inexistente -> exit 46 + causeId, sem criar a raiz nem a pasta da rodada.
    $missingRootE2E = Join-Path $testRoot 'raiz-paralela-inexistente'
    foreach ($wrapper in @('Export', 'Import', 'Preview')) {
        $missingRun = Invoke-WrapperScenario -Wrapper $wrapper -ScenarioRoot (Join-Path $testRoot ("root-missing-" + $wrapper.ToLower())) -StdOutCmdLines $decisiveLines -ExtraArgs @{ ParallelKbRoot = $missingRootE2E }
        Assert-True -Condition ($missingRun.ExitCode -eq 46) -Message ("[$wrapper] raiz paralela inexistente deve dar exit 46; recebeu {0}." -f $missingRun.ExitCode)
        Assert-True -Condition ($missingRun.Diagnostic.causeId -eq 'parallel-kb-root-invalid') -Message ("[$wrapper] causeId deveria ser parallel-kb-root-invalid; recebeu '{0}'." -f $missingRun.Diagnostic.causeId)
        Assert-True -Condition (-not (Test-Path -LiteralPath $missingRootE2E)) -Message "[$wrapper] nao deve criar a raiz paralela inexistente."
    }

    # Raiz valida: a pasta da rodada de import/preview/export fica em <raiz>\Temp\xpz-msbuild-import-export.
    $validRootE2E = Join-Path $testRoot 'raiz-paralela-valida'
    New-Item -ItemType Directory -Path $validRootE2E -Force | Out-Null
    foreach ($wrapper in @('Export', 'Import', 'Preview')) {
        $noAreas = Invoke-WrapperScenario -Wrapper $wrapper -ScenarioRoot (Join-Path $testRoot ("root-no-areas-" + $wrapper.ToLower())) -StdOutCmdLines $decisiveLines -ExtraArgs @{ ParallelKbRoot = $validRootE2E }
        Assert-True -Condition ($noAreas.ExitCode -eq 46 -and $noAreas.Diagnostic.causeId -eq 'parallel-kb-setup-audit-required') -Message ("[$wrapper] pasta paralela sem as areas de XPZ deveria exigir auditoria; recebeu {0}/{1}." -f $noAreas.ExitCode, $noAreas.Diagnostic.causeId)
    }
    $inboxE2E = Join-Path $validRootE2E 'XpzExportadosParaSincronizacao'
    foreach ($area in @($inboxE2E, (Join-Path $validRootE2E 'XpzJaSincronizados'))) {
        New-Item -ItemType Directory -Path $area -Force | Out-Null
    }

    # Publicacao do export: pacote valido vai para a entrada; ilegivel, com sinal de erro ou
    # nome ocupado fica fora dela; destino direto na entrada e recusado.
    $goodXpz = Join-Path $testRoot 'publicavel.xpz'
    $goodXmlDir = Join-Path $testRoot 'publicavel'
    [void][IO.Directory]::CreateDirectory($goodXmlDir)
    [IO.File]::WriteAllText((Join-Path $goodXmlDir 'pkg.xml'), '<?xml version="1.0" encoding="utf-8"?><ExportFile><Source /><Objects /></ExportFile>', [Text.UTF8Encoding]::new($false))
    [IO.Compression.ZipFile]::CreateFromDirectory($goodXmlDir, $goodXpz)
    $copyGood = 'copy /y "{0}" "{1}" >nul'
    $publishRoot = Join-Path $testRoot 'publish-ok'
    $publishLines = $decisiveLines + ($copyGood -f $goodXpz, (Join-Path $publishRoot 'work\pkg.xpz'))
    $publishOk = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot $publishRoot -StdOutCmdLines $publishLines -ExtraArgs @{ ParallelKbRoot = $validRootE2E; PublishForSync = $true }
    $publishedPath = Join-Path $inboxE2E 'pkg.xpz'
    Assert-True -Condition ($publishOk.ExitCode -eq 0 -and $publishOk.Diagnostic.syncPublication.published -and (Test-Path -LiteralPath $publishedPath)) -Message ("[Export] pacote valido deveria ser publicado: {0}" -f ($publishOk.Diagnostic.syncPublication | ConvertTo-Json -Compress))
    Assert-True -Condition ((Get-FileHash -LiteralPath $publishedPath).Hash -eq (Get-FileHash -LiteralPath $goodXpz).Hash) -Message '[Export] publicado deve ser identico ao gerado.'

    $publishTaken = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'publish-taken') -StdOutCmdLines $decisiveLines -ExtraArgs @{ ParallelKbRoot = $validRootE2E; PublishForSync = $true }
    Assert-True -Condition ($publishTaken.ExitCode -eq 33 -and $publishTaken.Diagnostic.stage -eq 'pre-validate') -Message '[Export] nome ocupado na entrada deve bloquear antes do MSBuild.'
    [IO.File]::Delete($publishedPath)

    $publishBad = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'publish-bad') -StdOutCmdLines $decisiveLines -ExtraArgs @{ ParallelKbRoot = $validRootE2E; PublishForSync = $true }
    Assert-True -Condition (-not $publishBad.Diagnostic.syncPublication.published -and -not [string]::IsNullOrWhiteSpace($publishBad.Diagnostic.syncPublication.reason)) -Message '[Export] XPZ ilegivel nao pode ser publicado.'
    Assert-True -Condition (@(Get-ChildItem -LiteralPath $inboxE2E -Force).Count -eq 0) -Message '[Export] publicacao recusada nao pode deixar residuo na entrada.'

    $direct = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot (Join-Path $testRoot 'publish-direct') -StdOutCmdLines $decisiveLines -ExtraArgs @{ ParallelKbRoot = $validRootE2E; XpzPath = (Join-Path $inboxE2E 'direto.xpz') }
    Assert-True -Condition ($direct.ExitCode -eq 33) -Message ("[Export] gravar direto na entrada deveria dar exit 33; recebeu {0}." -f $direct.ExitCode)

    # Omitir -ParallelKbRoot (via -IndexPath convencional, -ExportAll ou junction) nao contorna o exit 33.
    $archiveE2E = Join-Path $validRootE2E 'XpzJaSincronizados'
    $archiveNestedE2E = Join-Path $archiveE2E 'sub'
    $parallelKbIntelDir = Join-Path $validRootE2E 'KbIntelligence'
    $parallelIndexE2E = Join-Path $parallelKbIntelDir 'kb-intelligence.sqlite'
    foreach ($dirToEnsure in @($archiveNestedE2E, $parallelKbIntelDir, (Join-Path $validRootE2E 'ObjetosDaKbEmXml'))) {
        New-Item -ItemType Directory -Path $dirToEnsure -Force | Out-Null
    }
    Copy-Item -LiteralPath $indexPath -Destination $parallelIndexE2E -Force

    $directIndexOnlyRoot = Join-Path $testRoot 'publish-direct-index-only'
    $directIndexOnly = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot $directIndexOnlyRoot `
        -Selection @{ IndexPath = $parallelIndexE2E } `
        -StdOutCmdLines (@('echo task-started> "%~dp0task-started.txt"') + $decisiveLines) `
        -ExtraArgs @{ XpzPath = (Join-Path $inboxE2E 'direto-idx.xpz') }
    Assert-True -Condition ($directIndexOnly.ExitCode -eq 33 -and [string]$directIndexOnly.Diagnostic.stage -eq 'pre-validate') `
        -Message ("[Export] -IndexPath sem -ParallelKbRoot nao pode gravar direto na entrada; recebeu {0}/{1}." -f $directIndexOnly.ExitCode, $directIndexOnly.Diagnostic.stage)
    Assert-True -Condition (-not (Test-Path -LiteralPath (Join-Path $directIndexOnlyRoot 'task-started.txt'))) `
        -Message '[Export] MSBuild nao deve iniciar quando -XpzPath aponta para area de XPZ via -IndexPath.'

    $noRootTargets = [System.Collections.Generic.List[hashtable]]::new()
    $noRootTargets.Add(@{ Name = 'inbox-full'; Path = (Join-Path $inboxE2E 'direto-full.xpz') })
    $noRootTargets.Add(@{ Name = 'archive-full'; Path = (Join-Path $archiveE2E 'direto-arq.xpz') })
    $noRootTargets.Add(@{ Name = 'archive-sub'; Path = (Join-Path $archiveNestedE2E 'direto-sub.xpz') })
    $inboxJunctionE2E = Join-Path $testRoot 'atalho-entrada-xpz'
    $junctionCreated = $false
    try {
        $null = New-Item -ItemType Junction -Path $inboxJunctionE2E -Target $inboxE2E -ErrorAction Stop
        $junctionCreated = $true
    } catch {
        $junctionCreated = $false
    }
    if ($junctionCreated) {
        $noRootTargets.Add(@{ Name = 'inbox-junction'; Path = (Join-Path $inboxJunctionE2E 'direto-link.xpz') })
    }

    foreach ($noRootTarget in $noRootTargets) {
        $noRootScenario = Join-Path $testRoot ('publish-direct-' + $noRootTarget.Name)
        $noRootRun = Invoke-WrapperScenario -Wrapper 'Export' -ScenarioRoot $noRootScenario `
            -StdOutCmdLines (@('echo task-started> "%~dp0task-started.txt"') + $decisiveLines) `
            -ExtraArgs @{ XpzPath = $noRootTarget.Path }
        Assert-True -Condition ($noRootRun.ExitCode -eq 33 -and [string]$noRootRun.Diagnostic.stage -eq 'pre-validate') `
            -Message ("[Export] {0} sem -ParallelKbRoot deveria dar exit 33/pre-validate; recebeu {1}/{2}." -f $noRootTarget.Name, $noRootRun.ExitCode, $noRootRun.Diagnostic.stage)
        Assert-True -Condition (-not (Test-Path -LiteralPath (Join-Path $noRootScenario 'task-started.txt'))) `
            -Message ("[Export] {0}: MSBuild nao deve iniciar quando -XpzPath aponta para area de XPZ." -f $noRootTarget.Name)
    }

    $validPreview = Invoke-WrapperScenario -Wrapper 'Preview' -ScenarioRoot (Join-Path $testRoot 'root-valid-preview') -StdOutCmdLines $decisiveLines -ExtraArgs @{ ParallelKbRoot = $validRootE2E }
    $expectedFamilyRoot = Join-Path (Join-Path $validRootE2E 'Temp') 'xpz-msbuild-import-export'
    Assert-True -Condition ([string]$validPreview.Diagnostic.artifacts.MsBuildFilePath -like ($expectedFamilyRoot + '\gx-import-preview-*')) -Message ("[Preview] com raiz valida, o .msbuild deve ficar em {0}; recebeu '{1}'." -f $expectedFamilyRoot, $validPreview.Diagnostic.artifacts.MsBuildFilePath)

    # --- Frente B: gate mecanico de watcher em Invoke-GeneXusXpzImport.ps1 e espera do integrador ---
    $w1 = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot 'watcher-none') -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape
    Assert-True -Condition ($w1.ExitCode -eq 46 -and $w1.Diagnostic.causeId -eq 'import-real-sem-watcher') -Message ("watcher-none deveria retornar 46/import-real-sem-watcher; recebeu {0}/{1}" -f $w1.ExitCode, $w1.Diagnostic.causeId)

    $w2 = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot 'watcher-log-only') -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape -ExtraArgs @{ MonitorLogPath = (Join-Path $testRoot 'w2.log') }
    Assert-True -Condition ($w2.ExitCode -eq 46 -and $w2.Diagnostic.causeId -eq 'import-real-sem-watcher') -Message ("watcher-log-only deveria retornar 46/import-real-sem-watcher; recebeu {0}/{1}" -f $w2.ExitCode, $w2.Diagnostic.causeId)

    $w3 = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot 'watcher-switch-only') -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape -ExtraArgs @{ StartWatcher = $true }
    Assert-True -Condition ($w3.ExitCode -eq 46 -and $w3.Diagnostic.causeId -eq 'watcher-sem-monitor-log') -Message ("watcher-switch-only deveria retornar 46/watcher-sem-monitor-log; recebeu {0}/{1}" -f $w3.ExitCode, $w3.Diagnostic.causeId)

    $w4 = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot 'watcher-escape-no-reason') -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape -ExtraArgs @{ AllowWithoutWatcher = $true }
    Assert-True -Condition ($w4.ExitCode -eq 46 -and $w4.Diagnostic.causeId -eq 'import-real-sem-watcher') -Message ("watcher-escape-no-reason deveria retornar 46/import-real-sem-watcher; recebeu {0}/{1}" -f $w4.ExitCode, $w4.Diagnostic.causeId)

    $w4ParentOut = & $script:PwshPath -NoProfile -File (Join-Path $PSScriptRoot 'Invoke-GeneXusXpzImportThenBuild.ps1') `
        -KbPath (Join-Path $testRoot 'fake-kb-parent') `
        -InputPath (Join-Path $testRoot 'fake-pkg-parent.xpz') `
        -WorkingDirectory (Join-Path $testRoot 'work-parent') `
        -LogPath (Join-Path $testRoot 'log-parent.json') `
        -AllowWithoutWatcher
    $w4ParentExit = $LASTEXITCODE
    $w4ParentDiag = ((@($w4ParentOut) -join [Environment]::NewLine) | ConvertFrom-Json)
    Assert-True -Condition ($w4ParentExit -eq 46 -and $w4ParentDiag.causeId -eq 'import-real-sem-watcher') -Message ("ImportThenBuild escape sem razao deveria retornar 46/import-real-sem-watcher; recebeu {0}/{1}" -f $w4ParentExit, $w4ParentDiag.causeId)

    $w5 = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot 'watcher-escape-ok') -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape -ExtraArgs @{ AllowWithoutWatcher = $true; WithoutWatcherReason = 'self-test' }
    Assert-True -Condition ($w5.ExitCode -eq 0 -and $w5.Diagnostic.watcherContext.withoutWatcherAllowed -eq $true -and $w5.Diagnostic.watcherContext.withoutWatcherReason -eq 'self-test') -Message ("watcher-escape-ok deveria passar com rastro no watcherContext; exit={0}" -f $w5.ExitCode)
    $expectedEscapeWarning = 'Dispensa de watcher aplicada via -AllowWithoutWatcher. Motivo: self-test'
    Assert-True -Condition ($w5.Diagnostic.warnings -ccontains $expectedEscapeWarning) -Message 'watcher-escape-ok deveria registrar a dispensa com o motivo informado.'

    $existingDirMonitor = Join-Path $testRoot 'monitor-is-dir'
    [System.IO.Directory]::CreateDirectory($existingDirMonitor) | Out-Null
    $w6 = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot 'watcher-dir-monitor') -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape -ExtraArgs @{ StartWatcher = $true; MonitorLogPath = $existingDirMonitor }
    Assert-True -Condition ($w6.ExitCode -eq 46 -and $w6.Diagnostic.causeId -eq 'import-real-sem-watcher') -Message ("watcher-dir-monitor deveria retornar 46/import-real-sem-watcher; recebeu {0}/{1}" -f $w6.ExitCode, $w6.Diagnostic.causeId)

    # Watcher solicitado: 'throw' nao abre; 'dead' abre e encerra; 'real' executa o watcher
    # verdadeiro, oculto. So 'real' pode chegar ao MSBuild. Start-Process e substituido apenas
    # para o watcher; as demais chamadas seguem para o cmdlet.
    $global:GxSelfTestWatcherMode = 'throw'
    $global:GxSelfTestWatcherPids = [System.Collections.Generic.List[int]]::new()
    function global:Start-Process {
        if ((@($args) -join ' ') -match 'Watch-GeneXusMsBuildLog\.ps1') {
            switch ($global:GxSelfTestWatcherMode) {
                'throw' { throw 'falha simulada do watcher' }
                'dead' { return [pscustomobject]@{ Id = [int]::MaxValue } }
            }
            $watcherProcess = Microsoft.PowerShell.Management\Start-Process @args -WindowStyle Hidden
            $global:GxSelfTestWatcherPids.Add($watcherProcess.Id)
            return $watcherProcess
        }
        Microsoft.PowerShell.Management\Start-Process @args
    }
    try {
        foreach ($watcherMode in @('throw', 'dead', 'real')) {
            $global:GxSelfTestWatcherMode = $watcherMode
            $launchRoot = Join-Path $testRoot "watcher-launch-$watcherMode"
            $launchMonitorLog = Join-Path $testRoot "launch-$watcherMode.log"
            # Cabecalho antigo com o mesmo PID nao pode contar como prova desta execucao.
            [System.IO.File]::WriteAllText($launchMonitorLog, "  ProcessId            : $PID`r`n", [System.Text.UTF8Encoding]::new($false))
            $launch = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot $launchRoot -SkipDefaultImportWatcherEscape `
                -StdOutCmdLines (@('echo task-started> "%~dp0task-started.txt"') + $decisiveLines) `
                -ExtraArgs @{ StartWatcher = $true; MonitorLogPath = $launchMonitorLog }
            $taskStarted = Test-Path -LiteralPath (Join-Path $launchRoot 'task-started.txt')
            $launchContext = $launch.Diagnostic.watcherContext
            if ($watcherMode -eq 'real') {
                Assert-True ($launch.ExitCode -eq 0 -and $taskStarted -and $launchContext.watcherLaunched -and $launchContext.watcherReady) ("Watcher inicializado deveria permitir o import; exit={0} ({1}); erro={2}" -f $launch.ExitCode, $launch.Diagnostic.summary, $launchContext.watcherLaunchError)
                continue
            }
            Assert-True ($launch.ExitCode -eq 46 -and $launch.Diagnostic.causeId -eq 'import-real-sem-watcher') ("[$watcherMode] deveria dar 46/import-real-sem-watcher; recebeu {0}/{1}" -f $launch.ExitCode, $launch.Diagnostic.summary)
            Assert-True (-not $taskStarted) "[$watcherMode] MSBuild nao deve iniciar sem watcher inicializado."
            $expectedLaunchError = if ($watcherMode -eq 'throw') { 'falha simulada' } else { 'encerrou logo apos' }
            Assert-True ($launchContext.watcherReady -eq $false -and $launchContext.watcherLaunchError -match $expectedLaunchError) "[$watcherMode] watcherContext deveria registrar a falha; recebeu '$($launchContext.watcherLaunchError)'."
            $launchLog = [System.IO.File]::ReadAllText((Join-Path $launchRoot 'result.json')) | ConvertFrom-Json
            Assert-True ($launchLog.causeId -eq 'import-real-sem-watcher') "[$watcherMode] o bloqueio deveria ser gravado tambem em LogPath."
        }

        # Formas de caminho aceitas pelo PowerShell: o watcher (outro processo) precisa abrir o mesmo
        # arquivo, e a leitura das fases tambem. Local do PowerShell difere do diretorio do processo.
        . (Join-Path $PSScriptRoot 'GeneXusMsBuildWatcherSupport.ps1')
        $pathForms = Join-Path $testRoot 'formas de caminho'
        [System.IO.Directory]::CreateDirectory($pathForms) | Out-Null
        $phaseLog = Join-Path $pathForms 'saida.log'
        [System.IO.File]::WriteAllText($phaseLog, "=== Specify iniciado ===`r`n=== Specify terminado ===`r`n")
        $null = New-PSDrive -Name GxSelfTestLog -PSProvider FileSystem -Root $pathForms -Scope Global
        Push-Location -LiteralPath $pathForms
        try {
            $forms = [ordered]@{
                'absoluto.log'    = Join-Path $pathForms 'absoluto.log'
                'barras.log'      = $pathForms.Replace('\', '/') + '/barras.log'
                'relativo.log'    = 'relativo.log'
                'qualificado.log' = 'FileSystem::' + (Join-Path $pathForms 'qualificado.log')
                'psdrive.log'     = 'GxSelfTestLog:\psdrive.log'
            }
            foreach ($leaf in $forms.Keys) {
                $formContext = New-GeneXusMsBuildWatcherContext -StartWatcherRequested $true
                Start-GeneXusMsBuildWatcherProcess -WatcherContext $formContext -ScriptsDirectory $PSScriptRoot -LogFilePath $phaseLog `
                    -MonitorLogFilePath $forms[$leaf] -IntervalSeconds 1 -SilenceThresholdSeconds 120
                $formReady = Wait-GeneXusMsBuildWatcherReady -WatcherContext $formContext -MonitorLogFilePath $forms[$leaf]
                Assert-True ($formReady -and [System.IO.File]::Exists((Join-Path $pathForms $leaf))) "[$leaf] watcher deveria gravar no caminho pedido; erro='$($formContext['watcherLaunchError'])'."
                $formPhases = @()
                $formDeadline = [DateTime]::Now.AddSeconds(10)
                while ($formPhases.Count -eq 0 -and [DateTime]::Now -lt $formDeadline) {
                    $formPhases = @(Get-GeneXusMsBuildWatcherPhaseTimings -MonitorLogPath $forms[$leaf])
                    if ($formPhases.Count -eq 0) { Start-Sleep -Milliseconds 100 }
                }
                Assert-True ($formPhases.Count -eq 1) "[$leaf] a leitura das fases deveria encontrar o log do monitor."
            }
        } finally {
            Pop-Location
            Remove-PSDrive -Name GxSelfTestLog -Force -ErrorAction SilentlyContinue
        }

        # Watcher real que falha ao criar o proprio log: com -NoExit o processo segue vivo, entao
        # so a ausencia do cabecalho revela a falha. Limite curto para nao alongar o teste.
        $brokenParent = Join-Path $testRoot 'monitor-parent-is-file'
        [System.IO.File]::WriteAllText($brokenParent, 'x')
        $brokenMonitorLog = Join-Path $brokenParent 'sub\monitor.log'
        $brokenContext = New-GeneXusMsBuildWatcherContext -StartWatcherRequested $true
        Start-GeneXusMsBuildWatcherProcess -WatcherContext $brokenContext -ScriptsDirectory $PSScriptRoot -LogFilePath $brokenParent `
            -MonitorLogFilePath $brokenMonitorLog -IntervalSeconds 5 -SilenceThresholdSeconds 120
        $brokenReady = Wait-GeneXusMsBuildWatcherReady -WatcherContext $brokenContext -MonitorLogFilePath $brokenMonitorLog -TimeoutSeconds 4
        Assert-True ($brokenContext['watcherLaunched'] -and -not $brokenReady -and $brokenContext['watcherReady'] -eq $false -and $brokenContext['watcherLaunchError'] -match 'sem confirmar|encerrou logo') "Watcher que falha ao criar o log deveria ser recusado; erro='$($brokenContext['watcherLaunchError'])'."
    }
    finally {
        foreach ($watcherPid in $global:GxSelfTestWatcherPids) { Stop-Process -Id $watcherPid -Force -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath 'Function:\Start-Process' -Force -ErrorAction SilentlyContinue
        Remove-Variable -Name GxSelfTestWatcherMode, GxSelfTestWatcherPids -Scope Global -ErrorAction SilentlyContinue
    }

    # Integrador: bloqueio direto publica watcherContext; bloqueio do filho repete causeId no topo.
    Assert-True ($w4ParentDiag.stage -eq 'pre-roundtrip' -and $w4ParentDiag.watcherContext.withoutWatcherAllowed -eq $false -and $null -ne $w4ParentDiag.resolvedPaths.PSObject.Properties['ImportMonitorLogPath']) 'Bloqueio direto do ImportThenBuild deveria publicar watcherContext e resolvedPaths.ImportMonitorLogPath.'
    $childBlockOut = & $script:PwshPath -NoProfile -File (Join-Path $PSScriptRoot 'Invoke-GeneXusXpzImportThenBuild.ps1') `
        -KbPath (Join-Path $testRoot 'fake-kb-parent') `
        -InputPath (Join-Path $testRoot 'fake-pkg-parent.xpz') `
        -WorkingDirectory (Join-Path $testRoot 'work-child-block') `
        -LogPath (Join-Path $testRoot 'log-child-block.json') `
        -ImportMonitorLogPath ('FileSystem::' + $existingDirMonitor)
    $childBlockExit = $LASTEXITCODE
    $childBlockDiag = ((@($childBlockOut) -join [Environment]::NewLine) | ConvertFrom-Json -Depth 20)
    Assert-True ($childBlockExit -eq 46 -and $childBlockDiag.stage -eq 'import-then-build' -and $childBlockDiag.causeId -eq 'import-real-sem-watcher' -and $childBlockDiag.importJson.causeId -eq 'import-real-sem-watcher' -and $childBlockDiag.resolvedPaths.ImportMonitorLogPath -eq $existingDirMonitor) ("Bloqueio do import filho deveria repetir causeId no topo; recebeu {0}/{1}" -f $childBlockExit, $childBlockDiag.stage)

    # Log do monitor que nao resolve para arquivo em disco: 46 com causeId, sem abrir watcher.
    $usedDrives = @((Get-PSDrive).Name)
    $freeDrive = @([char[]]'QRSTUVWXYZ' | ForEach-Object { [string]$_ } | Where-Object { $_ -notin $usedDrives })[0]
    foreach ($badMonitor in @("${freeDrive}:\x\monitor.log", 'HKCU:\monitor.log')) {
        $badRun = Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot (Join-Path $testRoot ('monitor-unresolved-' + $badMonitor.Substring(0, 1))) `
            -StdOutCmdLines $decisiveLines -SkipDefaultImportWatcherEscape -ExtraArgs @{ StartWatcher = $true; MonitorLogPath = $badMonitor }
        Assert-True ($badRun.ExitCode -eq 46 -and $badRun.Diagnostic.causeId -eq 'import-real-sem-watcher' -and -not $badRun.Diagnostic.watcherContext.watcherLaunched) ("MonitorLogPath '$badMonitor' deveria dar 46/import-real-sem-watcher sem abrir watcher; recebeu {0}/{1}" -f $badRun.ExitCode, $badRun.Diagnostic.summary)
    }

    # Integrador real com importador real (MSBuild falso) e BuildAll dublado: so vira roundtrip-ok quando o
    # build sai limpo e os sinais de erro do import foram lidos. Roda numa copia temporaria de scripts/.
    $rtScripts = Join-Path $testRoot 'roundtrip-scripts'
    [System.IO.Directory]::CreateDirectory($rtScripts) | Out-Null
    Get-ChildItem -LiteralPath $PSScriptRoot -File |
        Where-Object { $_.Extension -in @('.ps1', '.psm1', '.json', '.py') -and $_.Name -notlike '*SelfTest*' } |
        Copy-Item -Destination $rtScripts
    $rtBuildStub = @'
param([string]$LogPath, [Parameter(ValueFromRemainingArguments)]$Rest)
[System.IO.File]::WriteAllText($LogPath, '{"status":"__STATUS__","exitCode":0,"postProcessingFailed":false,"msBuildCategoryBBlocked":false}')
exit 0
'@
    $rtReaderPath = Join-Path $rtScripts 'Read-MsBuildImportSignals.ps1'
    $rtReaderText = [System.IO.File]::ReadAllText($rtReaderPath)
    # Le de verdade e depois apaga o stdout do MSBuild: o importador precisa notar o log ausente.
    $rtMissingLogReader = @'
$original = Join-Path $PSScriptRoot 'reader-original.ps1'
$named = @{}
for ($i = 0; $i -lt $args.Count; $i++) {
    $name = ([string]$args[$i]).TrimStart('-').TrimEnd(':')
    if ($i + 1 -lt $args.Count -and -not ($args[$i + 1] -is [string] -and [string]$args[$i + 1] -like '-*')) { $named[$name] = $args[$i + 1]; $i++ } else { $named[$name] = $true }
}
& $original @named
Remove-Item -LiteralPath $named['StdOutPath'] -Force
'@
    foreach ($rtCase in @(
            @{ Name = 'lidos'; Reader = $rtReaderText; Confirmed = $true; Expected = 'roundtrip-ok'; Reason = '' },
            @{ Name = 'leitor-ausente'; Reader = $null; Confirmed = $false; Expected = 'roundtrip-pendente-confirmacao'; Reason = 'nao encontrado' },
            @{ Name = 'leitor-falha'; Reader = "throw 'falha simulada'"; Confirmed = $false; Expected = 'roundtrip-pendente-confirmacao'; Reason = 'falha simulada' },
            @{ Name = 'leitor-vazio'; Reader = 'return'; Confirmed = $false; Expected = 'roundtrip-pendente-confirmacao'; Reason = 'nao devolveu sinais' },
            @{ Name = 'log-ausente'; Reader = $rtMissingLogReader; Confirmed = $false; Expected = 'roundtrip-pendente-confirmacao'; Reason = 'Log do MSBuild ausente' },
            @{ Name = 'build-pendente'; Reader = $rtReaderText; Confirmed = $true; Expected = 'roundtrip-pendente-confirmacao'; Reason = ''; Status = 'operacao concluida, pendente de confirmacao funcional' })) {
        $rtStatus = if ($rtCase.ContainsKey('Status')) { $rtCase.Status } else { 'compilou limpo' }
        [System.IO.File]::WriteAllText((Join-Path $rtScripts 'Invoke-GeneXusKbBuildAll.ps1'), $rtBuildStub.Replace('__STATUS__', $rtStatus), [System.Text.UTF8Encoding]::new($false))
        # Reaproveita a montagem do cenario (GeneXusDir, KB, pacote e MSBuild falsos).
        $rtRoot = Join-Path $testRoot ('roundtrip-' + $rtCase.Name)
        [void](Invoke-WrapperScenario -Wrapper 'Import' -ScenarioRoot $rtRoot -StdOutCmdLines $decisiveLines)
        if ($null -eq $rtCase.Reader) { Remove-Item -LiteralPath $rtReaderPath -Force }
        else { [System.IO.File]::WriteAllText($rtReaderPath, $rtCase.Reader, [System.Text.UTF8Encoding]::new($false)) }
        [System.IO.File]::WriteAllText((Join-Path $rtScripts 'reader-original.ps1'), $rtReaderText, [System.Text.UTF8Encoding]::new($false))
        $rtOut = & $script:PwshPath -NoProfile -File (Join-Path $rtScripts 'Invoke-GeneXusXpzImportThenBuild.ps1') `
            -KbPath (Join-Path $rtRoot 'Kb') -InputPath (Join-Path $rtRoot 'work\pkg.xpz') `
            -WorkingDirectory (Join-Path $rtRoot 'work') -LogPath (Join-Path $rtRoot 'roundtrip.json') `
            -GeneXusDir (Join-Path $rtRoot 'GeneXus') -MsBuildPath (Join-Path $rtRoot 'fake-msbuild.cmd') `
            -AllowWithoutWatcher -WithoutWatcherReason 'self-test com MSBuild falso'
        $rtExit = $LASTEXITCODE
        $rtDiag = ((@($rtOut) -join [Environment]::NewLine) | ConvertFrom-Json -Depth 30)
        Assert-True ($rtExit -eq 0 -and $rtDiag.roundtripStatus -eq $rtCase.Expected -and $rtDiag.importSignalsConfirmed -eq $rtCase.Confirmed) ("roundtrip '{0}': esperado {1}/{2}; recebeu exit {3}, {4}/{5}" -f $rtCase.Name, $rtCase.Expected, $rtCase.Confirmed, $rtExit, $rtDiag.roundtripStatus, $rtDiag.importSignalsConfirmed)
        Assert-True ($rtDiag.importJson.exitCode -eq 0 -and $rtDiag.importReadyForBuild.ready -eq $true) ("roundtrip '{0}': o import deveria seguir apto para build." -f $rtCase.Name)
        Assert-True ($rtDiag.importJson.diagnosticDegraded -eq (-not $rtCase.Confirmed) -and [string]$rtDiag.importJson.diagnosticDegradedReason -like ('*' + $rtCase.Reason + '*')) ("roundtrip '{0}': diagnosticDegraded inesperado: {1}" -f $rtCase.Name, $rtDiag.importJson.diagnosticDegradedReason)
        Assert-True ((@($rtDiag.warnings | Where-Object { [string]$_ -match 'sinais de erro da importa' }).Count -eq 1) -eq (-not $rtCase.Confirmed)) ("roundtrip '{0}': aviso sobre sinais do import inesperado." -f $rtCase.Name)
    }

    # Preview e Export: sinais nao lidos degradam o diagnostico, sem mudar exit nem status.
    [System.IO.File]::WriteAllText((Join-Path $rtScripts 'reader-original.ps1'), $rtReaderText, [System.Text.UTF8Encoding]::new($false))
    foreach ($signalCase in @(
            @{ Name = 'vazio'; Reader = 'return'; Reason = 'nao devolveu sinais' },
            @{ Name = 'log-ausente'; Reader = $rtMissingLogReader; Reason = 'Log do MSBuild ausente' })) {
        [System.IO.File]::WriteAllText($rtReaderPath, $signalCase.Reader, [System.Text.UTF8Encoding]::new($false))
        foreach ($signalWrapper in @(
                @{ Name = 'Preview'; Flag = 'diagnosticDegraded'; Status = 'preview apenas' },
                @{ Name = 'Export'; Flag = 'exportSignalsDegraded'; Status = 'sucesso operacional' })) {
            $signalRun = Invoke-WrapperScenario -Wrapper $signalWrapper.Name -ScriptsRoot $rtScripts -ScenarioRoot (Join-Path $testRoot ('sinais-{0}-{1}' -f $signalCase.Name, $signalWrapper.Name)) -StdOutCmdLines $decisiveLines
            $signalReason = [string]$signalRun.Diagnostic.($signalWrapper.Flag + 'Reason')
            Assert-True ($signalRun.ExitCode -eq 0 -and $signalRun.Diagnostic.status -eq $signalWrapper.Status) ("[{0}] sinais '{1}': exit/status nao deveriam mudar; recebeu {2}/{3}" -f $signalWrapper.Name, $signalCase.Name, $signalRun.ExitCode, $signalRun.Diagnostic.status)
            Assert-True ($signalRun.Diagnostic.($signalWrapper.Flag) -eq $true -and $signalReason -like ('*' + $signalCase.Reason + '*')) ("[{0}] sinais '{1}': {2} deveria ser verdadeiro com o motivo; recebeu '{3}'" -f $signalWrapper.Name, $signalCase.Name, $signalWrapper.Flag, $signalReason)
        }
    }

    # Teste 7: a funcao real Invoke-RoundtripChildScript nao deve esperar processo neto vivo.
    # A funcao e extraida do integrador por AST; a prova e o neto ainda vivo apos o retorno.
    $integratorAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Invoke-GeneXusXpzImportThenBuild.ps1'), [ref]$null, [ref]$null)
    . (Join-Path $PSScriptRoot 'GeneXusMsBuildWatcherSupport.ps1')
    foreach ($functionName in @('Read-TextFileSafe', 'Invoke-RoundtripChildScript')) {
        $functionAst = @($integratorAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $functionName }, $true))
        Assert-True ($functionAst.Count -eq 1) "Funcao $functionName nao encontrada no integrador."
        . ([scriptblock]::Create($functionAst[0].Extent.Text))
    }
    $childDirectory = Join-Path $testRoot 'filho com espaco'
    [System.IO.Directory]::CreateDirectory($childDirectory) | Out-Null
    $childScriptPath = Join-Path $childDirectory 'child-with-grandchild.ps1'
    $grandchildPidPath = Join-Path $childDirectory 'grandchild.pid'
    $childScriptText = @'
param([string]$PidPath)
Write-Output 'child-stdout-ok'
[Console]::Error.WriteLine('child-stderr-ok')
$grandchild = Start-Process -FilePath 'pwsh' -ArgumentList @('-NoProfile', '-Command', 'Start-Sleep -Seconds 30') -WindowStyle Hidden -PassThru
[System.IO.File]::WriteAllText($PidPath, [string]$grandchild.Id)
exit 7
'@
    [System.IO.File]::WriteAllText($childScriptPath, $childScriptText, [System.Text.UTF8Encoding]::new($false))
    $childArguments = [System.Collections.Generic.List[string]]::new()
    $childArguments.Add('-PidPath')
    $childArguments.Add($grandchildPidPath)
    $roundtrip = Invoke-RoundtripChildScript -ScriptPath $childScriptPath -ScriptArguments $childArguments `
        -StdOutPath (Join-Path $testRoot 'rt-out.log') -StdErrPath (Join-Path $testRoot 'rt-err.log')
    Assert-True (Test-Path -LiteralPath $grandchildPidPath -PathType Leaf) "roundtrip-wait: o filho nao registrou o neto; stderr=$($roundtrip.stderrText)"
    $grandchildProcess = Get-Process -Id ([int][System.IO.File]::ReadAllText($grandchildPidPath)) -ErrorAction SilentlyContinue
    $grandchildAlive = $null -ne $grandchildProcess
    if ($grandchildAlive) { $grandchildProcess | Stop-Process -Force -ErrorAction SilentlyContinue }
    Assert-True $grandchildAlive 'roundtrip-wait: a funcao so retornou depois de o neto terminar.'
    Assert-True ($roundtrip.exitCode -eq 7) ("roundtrip-wait deveria capturar exitCode 7; recebeu {0}" -f $roundtrip.exitCode)
    Assert-True ($roundtrip.stdoutText -match 'child-stdout-ok') 'roundtrip-wait deveria preservar stdout.'
    Assert-True ($roundtrip.stderrText -match 'child-stderr-ok') 'roundtrip-wait deveria preservar stderr.'
}
finally {
    if (Test-Path -LiteralPath $testRoot -PathType Container) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Output 'GENEXUS_MSBUILD_ACTIVE_CONTEXT_WRAPPERS_E2E_SELFTEST_OK'
