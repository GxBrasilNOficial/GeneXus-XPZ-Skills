#requires -Version 7.4

<#
.SYNOPSIS
Lista objetos de uma KB GeneXus em modo somente leitura via task MSBuild compilada sob demanda.

.DESCRIPTION
Compila (com cache atomico fora do repositorio) o fonte C#
scripts/msbuild-tasks/ListChangedObjects/ListChangedObjectsTask.cs usando csc.exe 4.x
(/platform:x86), executa via MSBuild.exe com /nodeReuse:false reutilizando
Test-GeneXusMsBuildSetup.ps1, bloqueio de concorrencia (exit 46) e filtro de stderr,
e classifica cada objeto por lista positiva de evidencia (exportEligibility).
Nao executa exportacao nem gravacao na KB.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$KbPath,

    [Parameter(Mandatory = $true)]
    [string]$WorkingDirectory,

    [Parameter(Mandatory = $true)]
    [string]$LogPath,

    [string]$OutputJsonPath,

    [string]$GeneXusDir,

    [string]$MsBuildPath,

    [string]$CscPath,

    [string]$VersionName,

    [string]$EnvironmentName,

    [string]$LastUpdateInicio,

    [string]$LastUpdateFim,

    [string]$TimestampInicio,

    [string]$TimestampFim,

    [string]$Type,

    [string]$Module,

    [string]$Pattern,

    [string]$ParallelKbRoot,

    [string]$CatalogOverridePath,

    [switch]$VerboseLog
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $PSCommandPath

$utf8NoBomSupport = Join-Path $scriptDir 'Utf8NoBomEncodingSupport.ps1'
if (-not (Test-Path -LiteralPath $utf8NoBomSupport -PathType Leaf)) {
    throw "UTF-8 no-BOM support not found: $utf8NoBomSupport"
}
. $utf8NoBomSupport

$stderrNoiseSupport = Join-Path $scriptDir 'GeneXusMsBuildStderrNoiseSupport.ps1'
if (-not (Test-Path -LiteralPath $stderrNoiseSupport -PathType Leaf)) {
    throw "Stderr noise support not found: $stderrNoiseSupport"
}
. $stderrNoiseSupport

$concurrencySupport = Join-Path $scriptDir 'GeneXusMsBuildConcurrencySupport.ps1'
if (-not (Test-Path -LiteralPath $concurrencySupport -PathType Leaf)) {
    throw "Concurrency support not found: $concurrencySupport"
}
. $concurrencySupport

$catalogSupport = Join-Path $scriptDir 'GeneXusObjectTypeCatalogSupport.ps1'
if (-not (Test-Path -LiteralPath $catalogSupport -PathType Leaf)) {
    throw "Catalog support not found: $catalogSupport"
}
. $catalogSupport

$logPathSupport = Join-Path $scriptDir 'GeneXusMsBuildLogPathSupport.ps1'
if (-not (Test-Path -LiteralPath $logPathSupport -PathType Leaf)) {
    throw "LogPath support not found: $logPathSupport"
}
. $logPathSupport

$ProgramFilesX86 = [System.IO.Path]::GetFullPath('C:\Program Files (x86)')

function Test-UnderProgramFilesX86 {
    param([string]$PathValue)
    if ([string]::IsNullOrWhiteSpace($PathValue)) { return $false }
    $full = [System.IO.Path]::GetFullPath($PathValue).TrimEnd('\')
    $root = $ProgramFilesX86.TrimEnd('\')
    return $full.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)
}

function Escape-XmlText {
    param([string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return '' }
    return [System.Security.SecurityElement]::Escape($Value)
}

function Get-Sha256HexString {
    param([string]$Text)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hash = $sha.ComputeHash($bytes)
        return ([System.BitConverter]::ToString($hash)).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Get-FileSha256Hex {
    param([string]$FilePath)
    return (Get-FileHash -LiteralPath $FilePath -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-Csc4xPath {
    param([string]$ExplicitCscPath)
    if (-not [string]::IsNullOrWhiteSpace($ExplicitCscPath)) {
        $full = [System.IO.Path]::GetFullPath($ExplicitCscPath)
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
            return $null
        }
        return $full
    }
    $defaultPath = 'C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe'
    if (Test-Path -LiteralPath $defaultPath -PathType Leaf) {
        return $defaultPath
    }
    return $null
}

function Format-IsoTimestampExact {
    param(
        [AllowNull()]$Value,
        [string]$Kind
    )
    if ($null -eq $Value) { return '' }
    if ($Value -is [System.DateTimeOffset]) {
        if ($Value.Ticks -eq 0) { return '0001-01-01T00:00:00.0000000' }
        return $Value.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
    }
    if ($Value -is [System.DateTime]) {
        if ($Value.Ticks -eq 0) { return '0001-01-01T00:00:00.0000000' }
        if ($Kind -eq 'Unspecified' -and $Value.Kind -eq [System.DateTimeKind]::Unspecified) {
            return $Value.ToString('yyyy-MM-ddTHH:mm:ss.fffffff', [System.Globalization.CultureInfo]::InvariantCulture)
        }
        return $Value.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', [System.Globalization.CultureInfo]::InvariantCulture)
    }
    return [string]$Value
}

function Get-ExportEligibilityInfo {
    param(
        [string]$SdkTypeName,
        [string]$TypeGuid,
        [string]$Name,
        [object]$MergedCatalog,
        [hashtable]$GuidToCatalogType
    )

    $normalizedGuid = if ([string]::IsNullOrWhiteSpace($TypeGuid)) { '' } else { $TypeGuid.Trim().Trim('{', '}').ToLowerInvariant() }
    $sdk = if ($null -eq $SdkTypeName) { '' } else { $SdkTypeName.Trim() }

    $catalogTypeName = $null
    $exportTaskLabel = $null

    if (-not [string]::IsNullOrWhiteSpace($normalizedGuid) -and $GuidToCatalogType.ContainsKey($normalizedGuid)) {
        $catalogTypeName = [string]$GuidToCatalogType[$normalizedGuid]
    } elseif ($sdk.Equals('Attribute', [System.StringComparison]::OrdinalIgnoreCase)) {
        $catalogTypeName = 'Attribute'
    }

    if (-not [string]::IsNullOrWhiteSpace($catalogTypeName) -and $null -ne $MergedCatalog -and $null -ne $MergedCatalog.types) {
        $prop = $MergedCatalog.types.PSObject.Properties[$catalogTypeName]
        if ($null -ne $prop -and $null -ne $prop.Value.PSObject.Properties['exportTaskLabel']) {
            $lbl = [string]$prop.Value.exportTaskLabel
            if (-not [string]::IsNullOrWhiteSpace($lbl)) {
                $exportTaskLabel = $lbl
            }
        }
    }

    # Lista positiva de non_exportable
    if ($sdk.Equals('MissingKBObject', [System.StringComparison]::OrdinalIgnoreCase) -or
        $sdk.Equals('RootModule', [System.StringComparison]::OrdinalIgnoreCase) -or
        $normalizedGuid -eq '497c0353-2904-4b7e-8711-d0ca41ac4460') {
        return [ordered]@{
            catalogTypeName = if ($null -ne $catalogTypeName) { $catalogTypeName } else { $sdk }
            exportTaskLabel = $null
            exportEligibility = 'non_exportable'
            exportObjectListItem = $null
        }
    }

    # Index exige export da Table dona
    if ($sdk.Equals('Index', [System.StringComparison]::OrdinalIgnoreCase) -or
        $normalizedGuid -eq '9e750647-3679-0000-0100-2529de263960') {
        return [ordered]@{
            catalogTypeName = 'Index'
            exportTaskLabel = $null
            exportEligibility = 'index_requires_table'
            exportObjectListItem = $null
        }
    }

    # Lista positiva de exportable (evidencia em 10a-gx-export-task-labels.md)
    $cleanSdkCatalogTypes = @(
        'API', 'ColorPalette', 'DataProvider', 'DataSelector', 'DesignSystem',
        'Document', 'Domain', 'ExternalObject', 'File', 'Folder', 'Image',
        'Language', 'Procedure', 'SDT', 'Stencil', 'Table', 'Theme',
        'ThemeClass', 'ThemeColor', 'Transaction', 'UserControl', 'WebPanel'
    )

    # WorkWithForWeb (78cecefe-...) -> exportTaskLabel: WorkWith
    if ($normalizedGuid -eq '78cecefe-be7d-4980-86ce-8d6e91fba04b') {
        $lbl = if (-not [string]::IsNullOrWhiteSpace($exportTaskLabel)) { $exportTaskLabel } else { 'WorkWith' }
        return [ordered]@{
            catalogTypeName = 'WorkWithForWeb'
            exportTaskLabel = $lbl
            exportEligibility = 'exportable'
            exportObjectListItem = ('{0}:{1}' -f $lbl, $Name)
        }
    }

    # WorkWith mobile (15cf49b5-...) -> exportTaskLabel: WorkWithDevices
    if ($normalizedGuid -eq '15cf49b5-fc38-4899-91b5-395d02d79889') {
        $lbl = if (-not [string]::IsNullOrWhiteSpace($exportTaskLabel)) { $exportTaskLabel } else { 'WorkWithDevices' }
        return [ordered]@{
            catalogTypeName = 'WorkWith'
            exportTaskLabel = $lbl
            exportEligibility = 'exportable'
            exportObjectListItem = ('{0}:{1}' -f $lbl, $Name)
        }
    }

    # WebComponent / MasterPage (compartilham GUID de WebPanel) -> exportTaskLabel: WebPanel
    # Provado em 2026-12-29 na KB wsEducacaoSpTeste (export + GUID + materializacao):
    # WebComponent:EscolaGeneral (d8737fa4-...) e MasterPage:MasterPrompt (a35a2173-...)
    if ($normalizedGuid -eq 'c9584656-94b6-4ccd-890f-332d11fc2c25' -and
        ($sdk.Equals('WebComponent', [System.StringComparison]::OrdinalIgnoreCase) -or
         $sdk.Equals('MasterPage', [System.StringComparison]::OrdinalIgnoreCase))) {
        return [ordered]@{
            catalogTypeName = 'WebPanel'
            exportTaskLabel = 'WebPanel'
            exportEligibility = 'exportable'
            exportObjectListItem = ('WebPanel:{0}' -f $Name)
        }
    }

    # Attribute top-level -> exportTaskLabel: Attribute
    # Provado em 2026-12-29 na KB wsEducacaoSpTeste (export + reconciliacao + GUID + materializacao):
    # Attribute:ArquivoNomeOriginal (36479911-...)
    if ($sdk.Equals('Attribute', [System.StringComparison]::OrdinalIgnoreCase)) {
        return [ordered]@{
            catalogTypeName = 'Attribute'
            exportTaskLabel = 'Attribute'
            exportEligibility = 'exportable'
            exportObjectListItem = ('Attribute:{0}' -f $Name)
        }
    }

    # Os 22 tipos testados limpos onde sdkTypeName == catalogTypeName
    # (Exclui explicitamente WebComponent/MasterPage, que compartilham GUID de WebPanel!)
    if (-not [string]::IsNullOrWhiteSpace($catalogTypeName) -and
        $cleanSdkCatalogTypes -contains $catalogTypeName -and
        $sdk.Equals($catalogTypeName, [System.StringComparison]::OrdinalIgnoreCase)) {
        $lbl = if (-not [string]::IsNullOrWhiteSpace($exportTaskLabel)) { $exportTaskLabel } else { $catalogTypeName }
        return [ordered]@{
            catalogTypeName = $catalogTypeName
            exportTaskLabel = $lbl
            exportEligibility = 'exportable'
            exportObjectListItem = ('{0}:{1}' -f $lbl, $Name)
        }
    }

    # Todo o restante e unverified (fail-closed)
    return [ordered]@{
        catalogTypeName = $catalogTypeName
        exportTaskLabel = $exportTaskLabel
        exportEligibility = 'unverified'
        exportObjectListItem = $null
    }
}

$warnings = [System.Collections.Generic.List[string]]::new()
$blockingReasons = [System.Collections.Generic.List[string]]::new()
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
$resolvedWorkingDir = [System.IO.Path]::GetFullPath($WorkingDirectory)

try {
    if (Test-UnderProgramFilesX86 -PathValue $resolvedWorkingDir) {
        throw "WorkingDirectory dentro de C:\Program Files (x86): $resolvedWorkingDir"
    }
    if (Test-UnderProgramFilesX86 -PathValue $resolvedLogPath) {
        throw "LogPath dentro de C:\Program Files (x86): $resolvedLogPath"
    }

    if (-not (Test-Path -LiteralPath $resolvedWorkingDir -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $resolvedWorkingDir -Force)
    }

    # 1. Reusar Test-GeneXusMsBuildSetup.ps1
    $setupScript = Join-Path $scriptDir 'Test-GeneXusMsBuildSetup.ps1'
    $setupLogPath = Join-Path $resolvedWorkingDir 'list-objects-setup-probe.json'
    $setupArgs = @{
        WorkingDirectory = $resolvedWorkingDir
        LogPath          = $setupLogPath
        KbPath           = $KbPath
    }
    if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) { $setupArgs.GeneXusDir = $GeneXusDir }
    if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) { $setupArgs.MsBuildPath = $MsBuildPath }

    $setupRaw = & pwsh -NoProfile -File $setupScript @setupArgs
    $setupExit = $LASTEXITCODE
    $setupJson = ($setupRaw -join "`n") | ConvertFrom-Json
    if ($setupExit -ne 0) {
        foreach ($r in @($setupJson.blockingReasons)) { [void]$blockingReasons.Add([string]$r) }
        $out = [ordered]@{
            status = 'não apto para prosseguir'
            exitCode = $setupExit
            stage = 'setup-probe'
            blockingReasons = @($blockingReasons)
            warnings = @($setupJson.warnings)
        }
        $outJson = $out | ConvertTo-Json -Depth 8
        [System.IO.File]::WriteAllText($resolvedLogPath, $outJson + "`n", (Get-Utf8NoBomEncoding))
        Write-Output $outJson
        exit $setupExit
    }

    $resolvedGeneXusDir = [string]$setupJson.resolvedPaths.GeneXusDir
    $resolvedMsBuildPath = [string]$setupJson.resolvedPaths.MsBuildPath
    $resolvedKbPath = [string]$setupJson.resolvedPaths.KbPath

    # 2. Check bloqueante de csc.exe 4.x (somente neste wrapper!)
    $resolvedCscPath = Get-Csc4xPath -ExplicitCscPath $CscPath
    if ([string]::IsNullOrWhiteSpace($resolvedCscPath)) {
        $msg = 'csc.exe 4.x (x86) não localizado em C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe. Obrigatório para Invoke-GeneXusKbListObjects.ps1.'
        [void]$blockingReasons.Add($msg)
        $out = [ordered]@{
            status = 'não apto para prosseguir'
            exitCode = 17
            stage = 'csc-check'
            blockingReasons = @($blockingReasons)
            warnings = @($warnings)
        }
        $outJson = $out | ConvertTo-Json -Depth 8
        [System.IO.File]::WriteAllText($resolvedLogPath, $outJson + "`n", (Get-Utf8NoBomEncoding))
        Write-Output $outJson
        exit 17
    }

    # 3. Bloqueio de concorrencia MSBuild na mesma KB (exit 46)
    $concurrencyResult = Invoke-GeneXusMsBuildKbConcurrencyCheck -KbPath $resolvedKbPath
    foreach ($cw in @($concurrencyResult.warnings)) { [void]$warnings.Add([string]$cw) }
    if ($concurrencyResult.status -eq 'blocked') {
        [void]$blockingReasons.Add([string]$concurrencyResult.summary)
        $out = [ordered]@{
            status = 'não apto para prosseguir'
            exitCode = 46
            stage = 'concurrency-check'
            blockingReasons = @($blockingReasons)
            warnings = @($warnings)
            msBuildConcurrency = $concurrencyResult
        }
        $outJson = $out | ConvertTo-Json -Depth 8
        [System.IO.File]::WriteAllText($resolvedLogPath, $outJson + "`n", (Get-Utf8NoBomEncoding))
        Write-Output $outJson
        exit 46
    }

    # 4. Carregar catalogo efetivo para resolver -Type (se nome canonico) e exportEligibility
    $catalogResolved = Resolve-GeneXusObjectTypeCatalogPaths -CatalogOverridePath $CatalogOverridePath -ParallelKbRoot $ParallelKbRoot
    $guidToCatalogType = @{}
    if ($null -ne $catalogResolved.MergedCatalog -and $null -ne $catalogResolved.MergedCatalog.types) {
        foreach ($prop in $catalogResolved.MergedCatalog.types.PSObject.Properties) {
            $entry = $prop.Value
            if ($null -ne $entry.PSObject.Properties['objectTypeGuid'] -and -not [string]::IsNullOrWhiteSpace([string]$entry.objectTypeGuid)) {
                $g = ([string]$entry.objectTypeGuid).Trim().Trim('{', '}').ToLowerInvariant()
                $guidToCatalogType[$g] = [string]$prop.Name
            }
        }
    }

    $effectiveTypeFilter = $Type
    if (-not [string]::IsNullOrWhiteSpace($Type) -and $null -ne $catalogResolved.MergedCatalog -and $null -ne $catalogResolved.MergedCatalog.types) {
        $catProp = $catalogResolved.MergedCatalog.types.PSObject.Properties[$Type.Trim()]
        if ($null -ne $catProp -and $null -ne $catProp.Value.PSObject.Properties['objectTypeGuid'] -and -not [string]::IsNullOrWhiteSpace([string]$catProp.Value.objectTypeGuid)) {
            $effectiveTypeFilter = [string]$catProp.Value.objectTypeGuid
        }
    }

    # 5. Compilar fonte C# em cache atomico fora do repositorio
    $csSourcePath = Join-Path $scriptDir 'msbuild-tasks\ListChangedObjects\ListChangedObjectsTask.cs'
    if (-not (Test-Path -LiteralPath $csSourcePath -PathType Leaf)) {
        throw "Fonte C# da task MSBuild não encontrado: $csSourcePath"
    }

    $refNames = @(
        'Artech.Architecture.Common.dll',
        'Artech.Architecture.Interfaces.dll',
        'Artech.Common.Properties.dll',
        'Artech.MsBuild.Common.dll',
        'Artech.Udm.Framework.dll'
    )
    $gxRefPaths = [System.Collections.Generic.List[string]]::new()
    $gxRefSigParts = [System.Collections.Generic.List[string]]::new()
    foreach ($refName in $refNames) {
        $refPath = Join-Path $resolvedGeneXusDir $refName
        if (-not (Test-Path -LiteralPath $refPath -PathType Leaf)) {
            throw "Assembly Artech obrigatório não encontrado: $refPath"
        }
        $item = Get-Item -LiteralPath $refPath
        $fver = $item.VersionInfo.FileVersion
        $gxRefPaths.Add($item.FullName)
        $gxRefSigParts.Add(('{0}|{1}|{2}|{3}' -f $item.FullName, $fver, $item.LastWriteTimeUtc.Ticks, $item.Length))
    }

    $hashCs = (Get-FileSha256Hex -FilePath $csSourcePath).Substring(0, 16)
    $hashGx = (Get-Sha256HexString -Text ($gxRefSigParts -join "`n")).Substring(0, 16)

    $cacheRoot = Join-Path $env:LOCALAPPDATA 'GeneXus-XPZ-Skills\msbuild-tasks'
    $cacheDir = Join-Path $cacheRoot ("{0}-{1}" -f $hashCs, $hashGx)
    $taskDllPath = Join-Path $cacheDir 'ListChangedObjectsTask.dll'
    $cacheHit = Test-Path -LiteralPath $taskDllPath -PathType Leaf

    if (-not $cacheHit) {
        if (-not (Test-Path -LiteralPath $cacheRoot -PathType Container)) {
            [void](New-Item -ItemType Directory -Path $cacheRoot -Force)
        }
        $tmpCompileDir = Join-Path $cacheRoot ("tmp-{0}" -f [Guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $tmpCompileDir -Force)
        try {
            $tmpDllPath = Join-Path $tmpCompileDir 'ListChangedObjectsTask.dll'
            $cscArgs = [System.Collections.Generic.List[string]]::new()
            $cscArgs.Add('/nologo')
            $cscArgs.Add('/target:library')
            $cscArgs.Add('/platform:x86')
            $cscArgs.Add('/optimize+')
            $cscArgs.Add(("/out:{0}" -f $tmpDllPath))
            $cscArgs.Add('/reference:Microsoft.Build.Framework.dll')
            $cscArgs.Add('/reference:Microsoft.Build.Utilities.v4.0.dll')
            foreach ($rp in $gxRefPaths) {
                $cscArgs.Add(("/reference:{0}" -f $rp))
            }
            $cscArgs.Add($csSourcePath)

            $cscOut = & $resolvedCscPath @cscArgs 2>&1 | Out-String
            $cscExit = $LASTEXITCODE
            if ($cscExit -ne 0 -or -not (Test-Path -LiteralPath $tmpDllPath -PathType Leaf)) {
                throw "Falha ao compilar ListChangedObjectsTask.cs (exit $cscExit): $cscOut"
            }

            if (-not (Test-Path -LiteralPath $cacheDir -PathType Container)) {
                try {
                    [System.IO.Directory]::Move($tmpCompileDir, $cacheDir)
                } catch {
                    if (-not (Test-Path -LiteralPath $taskDllPath -PathType Leaf)) {
                        throw
                    }
                }
            }
        } finally {
            if (Test-Path -LiteralPath $tmpCompileDir -PathType Container) {
                Remove-Item -LiteralPath $tmpCompileDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }

    # 6. Gerar .msbuild temporario e executar via MSBuild.exe com /nodeReuse:false
    $rawObjectsJsonPath = if (-not [string]::IsNullOrWhiteSpace($OutputJsonPath)) {
        [System.IO.Path]::GetFullPath($OutputJsonPath)
    } else {
        Join-Path $resolvedWorkingDir 'list-objects-raw.json'
    }
    if (Test-UnderProgramFilesX86 -PathValue $rawObjectsJsonPath) {
        throw "OutputJsonPath dentro de C:\Program Files (x86): $rawObjectsJsonPath"
    }

    $targetsPath = Join-Path $resolvedGeneXusDir 'Genexus.Tasks.targets'
    $projectPath = Join-Path $resolvedWorkingDir 'list-changed-objects.msbuild'

    $setVersionLine = ''
    if (-not [string]::IsNullOrWhiteSpace($VersionName)) {
        $setVersionLine = '    <SetActiveVersion VersionName="$(VersionName)" />'
    }
    $setEnvLine = ''
    if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) {
        $setEnvLine = '    <SetActiveEnvironment EnvironmentName="$(EnvironmentName)" />'
    }

    $projectXml = @"
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="ListObjects">
  <Import Project="$(Escape-XmlText -Value $targetsPath)" />
  <UsingTask TaskName="GeneXusXpzSkills.MsBuildTasks.ListChangedObjectsTask" AssemblyFile="$(Escape-XmlText -Value $taskDllPath)" Architecture="x86" />
  <PropertyGroup>
    <KBPath>$(Escape-XmlText -Value $resolvedKbPath)</KBPath>
    <VersionName>$(Escape-XmlText -Value $VersionName)</VersionName>
    <EnvironmentName>$(Escape-XmlText -Value $EnvironmentName)</EnvironmentName>
    <LastUpdateInicio>$(Escape-XmlText -Value $LastUpdateInicio)</LastUpdateInicio>
    <LastUpdateFim>$(Escape-XmlText -Value $LastUpdateFim)</LastUpdateFim>
    <TimestampInicio>$(Escape-XmlText -Value $TimestampInicio)</TimestampInicio>
    <TimestampFim>$(Escape-XmlText -Value $TimestampFim)</TimestampFim>
    <TypeFilter>$(Escape-XmlText -Value $effectiveTypeFilter)</TypeFilter>
    <ModuleFilter>$(Escape-XmlText -Value $Module)</ModuleFilter>
    <PatternFilter>$(Escape-XmlText -Value $Pattern)</PatternFilter>
    <OutputJsonPath>$(Escape-XmlText -Value $rawObjectsJsonPath)</OutputJsonPath>
  </PropertyGroup>
  <Target Name="ListObjects">
    <OpenKnowledgeBase Directory="`$(KBPath)" />
$setVersionLine
$setEnvLine
    <GeneXusXpzSkills.MsBuildTasks.ListChangedObjectsTask
      LastUpdateInicio="`$(LastUpdateInicio)"
      LastUpdateFim="`$(LastUpdateFim)"
      TimestampInicio="`$(TimestampInicio)"
      TimestampFim="`$(TimestampFim)"
      Type="`$(TypeFilter)"
      Module="`$(ModuleFilter)"
      Pattern="`$(PatternFilter)"
      OutputJsonPath="`$(OutputJsonPath)" />
    <CloseKnowledgeBase />
  </Target>
</Project>
"@

    [System.IO.File]::WriteAllText($projectPath, $projectXml, (Get-Utf8NoBomEncoding))

    $stdOutPath = Join-Path $resolvedWorkingDir 'list-objects.msbuild.stdout.log'
    $stdErrPath = Join-Path $resolvedWorkingDir 'list-objects.msbuild.stderr.log'
    $msBuildArgs = @('/nologo', '/nodeReuse:false', '/verbosity:minimal', ('"{0}"' -f $projectPath))

    $msBuildWatch = [System.Diagnostics.Stopwatch]::StartNew()
    $proc = Start-Process -FilePath $resolvedMsBuildPath -ArgumentList $msBuildArgs -WorkingDirectory $resolvedWorkingDir -NoNewWindow -Wait -PassThru -RedirectStandardOutput $stdOutPath -RedirectStandardError $stdErrPath
    $msBuildWatch.Stop()
    $msBuildExitCode = $proc.ExitCode

    $rawStdErr = if (Test-Path -LiteralPath $stdErrPath -PathType Leaf) { [System.IO.File]::ReadAllText($stdErrPath, [System.Text.Encoding]::UTF8) } else { '' }
    $stderrClassified = Get-GeneXusMsBuildStderrNoiseClassification -Text $rawStdErr
    if (-not [string]::IsNullOrWhiteSpace($stderrClassified.FilteredText)) {
        [void]$warnings.Add(('stderr MSBuild (filtrado): ' + $stderrClassified.FilteredText))
    }

    if ($msBuildExitCode -ne 0 -or -not (Test-Path -LiteralPath $rawObjectsJsonPath -PathType Leaf)) {
        $rawStdOut = if (Test-Path -LiteralPath $stdOutPath -PathType Leaf) { [System.IO.File]::ReadAllText($stdOutPath, [System.Text.Encoding]::UTF8) } else { '' }
        [void]$blockingReasons.Add("MSBuild ListChangedObjectsTask falhou (exit $msBuildExitCode).")
        $failObj = [ordered]@{
            status = 'não apto para prosseguir'
            exitCode = if ($msBuildExitCode -ne 0) { $msBuildExitCode } else { 48 }
            stage = 'msbuild-execute'
            executionEvidence = [ordered]@{
                msBuildExitCode = $msBuildExitCode
                durationMs = $msBuildWatch.ElapsedMilliseconds
                stdOutPath = $stdOutPath
                stdErrPath = $stdErrPath
                cacheHit = $cacheHit
                taskDllPath = $taskDllPath
            }
            blockingReasons = @($blockingReasons)
            warnings = @($warnings)
            stdoutTail = if ($rawStdOut.Length -gt 2000) { $rawStdOut.Substring($rawStdOut.Length - 2000) } else { $rawStdOut }
        }
        $failJson = $failObj | ConvertTo-Json -Depth 8
        [System.IO.File]::WriteAllText($resolvedLogPath, $failJson + "`n", (Get-Utf8NoBomEncoding))
        Write-Output $failJson
        exit $failObj.exitCode
    }

    # 7. Enriquecer objetos com exportEligibility (lista positiva)
    $rawData = [System.IO.File]::ReadAllText($rawObjectsJsonPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $enrichedObjects = [System.Collections.Generic.List[object]]::new()
    $eligibilityCounts = [ordered]@{
        exportable = 0
        non_exportable = 0
        index_requires_table = 0
        unverified = 0
    }

    foreach ($obj in @($rawData.objects)) {
        $elig = Get-ExportEligibilityInfo `
            -SdkTypeName ([string]$obj.sdkTypeName) `
            -TypeGuid ([string]$obj.typeGuid) `
            -Name ([string]$obj.name) `
            -MergedCatalog $catalogResolved.MergedCatalog `
            -GuidToCatalogType $guidToCatalogType

        $eligibilityCounts[$elig.exportEligibility] = [int]$eligibilityCounts[$elig.exportEligibility] + 1

        $enrichedObjects.Add([ordered]@{
            name                 = [string]$obj.name
            qualifiedName        = [string]$obj.qualifiedName
            guid                 = [string]$obj.guid
            typeGuid             = [string]$obj.typeGuid
            sdkTypeName          = [string]$obj.sdkTypeName
            catalogTypeName      = $elig.catalogTypeName
            exportTaskLabel      = $elig.exportTaskLabel
            exportEligibility    = $elig.exportEligibility
            exportObjectListItem = $elig.exportObjectListItem
            module               = [string]$obj.module
            moduleGuid           = [string]$obj.moduleGuid
            lastUpdate           = (Format-IsoTimestampExact -Value $obj.lastUpdate -Kind ([string]$obj.lastUpdateKind))
            lastUpdateKind       = [string]$obj.lastUpdateKind
            timestamp            = (Format-IsoTimestampExact -Value $obj.timestamp -Kind ([string]$obj.timestampKind))
            timestampKind        = [string]$obj.timestampKind
            userName             = [string]$obj.userName
        })
    }

    $result = [ordered]@{
        status = 'ok'
        exitCode = 0
        schemaVersion = 1
        kind = 'gx-kb-list-objects-result'
        kbName = [string]$rawData.kbName
        kbGuid = [string]$rawData.kbGuid
        versionGuid = [string]$rawData.versionGuid
        activeVersion = [string]$rawData.activeVersion
        activeEnvironment = [string]$rawData.activeEnvironment
        filters = $rawData.filters
        counts = $rawData.counts
        eligibilityCounts = $eligibilityCounts
        executionEvidence = [ordered]@{
            msBuildExitCode = $msBuildExitCode
            durationMs = $msBuildWatch.ElapsedMilliseconds
            stdOutPath = $stdOutPath
            stdErrPath = $stdErrPath
            rawObjectsJsonPath = $rawObjectsJsonPath
            cacheHit = $cacheHit
            cacheKey = ("{0}-{1}" -f $hashCs, $hashGx)
            taskDllPath = $taskDllPath
            cscPath = $resolvedCscPath
            stderrNoiseFiltered = (-not [string]::IsNullOrWhiteSpace($stderrClassified.NoiseText))
        }
        warnings = @($warnings)
        objects = @($enrichedObjects)
    }

    $resultJson = $result | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($resolvedLogPath, $resultJson + "`n", (Get-Utf8NoBomEncoding))
    Write-Output $resultJson
    exit 0
}
catch {
    $errObj = [ordered]@{
        status = 'não apto para prosseguir'
        exitCode = 90
        stage = 'internal-error'
        blockingReasons = @($_.Exception.Message)
        warnings = @($warnings)
    }
    $errJson = $errObj | ConvertTo-Json -Depth 8
    try {
        if (-not (Test-UnderProgramFilesX86 -PathValue $resolvedLogPath)) {
            [System.IO.File]::WriteAllText($resolvedLogPath, $errJson + "`n", (Get-Utf8NoBomEncoding))
        }
    } catch { }
    Write-Output $errJson
    exit 90
}
