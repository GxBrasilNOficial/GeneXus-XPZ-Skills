#requires -Version 7.4

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$supportPath = Join-Path $PSScriptRoot 'GeneXusMsBuildGamPlatformsSupport.ps1'
if (-not (Test-Path -LiteralPath $supportPath -PathType Leaf)) {
    throw "GeneXusMsBuildGamPlatformsSupport.ps1 nao encontrado: $supportPath"
}
. $supportPath

$geneXusDir = 'C:\Program Files (x86)\GeneXus\GeneXus18'
$platformsSegment = '\Library\GAM\Platforms\NetCore\PublishOutputs.deadbeef.txt'

$noiseLineMsb = ('C:\Program Files (x86)\GeneXus\GeneXus18{0} : error MSB3491: Could not write lines to file. Access to the path is denied.' -f $platformsSegment)
$noiseLineNuGet = ('C:\Program Files (x86)\Microsoft SDKs\NuGet\17.0\NuGet.targets(198,5): error : Access to the path ''C:\Program Files (x86)\GeneXus\GeneXus18{0}'' is denied.' -f $platformsSegment)
$cleanLine = 'Build All Task Sucesso'

try {
    $null = New-GamPlatformsEnvironmentRemediationHints -ResolvedGeneXusDir $geneXusDir -FilteredNoiseLines @()
    Write-Output 'EMPTY_HINTS_NO_THROW'
}
catch {
    throw "New-GamPlatformsEnvironmentRemediationHints com array vazio nao deveria lancar: $($_.Exception.Message)"
}

$hintsFromEmpty = New-GamPlatformsEnvironmentRemediationHints -ResolvedGeneXusDir $geneXusDir -FilteredNoiseLines @()
if ($null -ne $hintsFromEmpty) {
    throw 'Esperava null para FilteredNoiseLines vazio.'
}

$cleanSplit = Split-StdoutByGamPlatformsNoise -Lines @($cleanLine)
if (@($cleanSplit.NoiseLines).Count -ne 0) {
    throw 'Stdout limpo nao deveria produzir linhas de ruido GAM.'
}

$cleanPostFilter = Get-GamPlatformsStdoutPostFilterResult -StdOutLines @($cleanLine) -ResolvedGeneXusDir $geneXusDir
if (@($cleanPostFilter.NoiseLines).Count -ne 0) {
    throw 'Post-filter limpo deveria ter NoiseLines vazio.'
}
if ($null -ne $cleanPostFilter.EnvironmentRemediationHints) {
    throw 'Post-filter limpo nao deveria emitir environmentRemediationHints.'
}
if (-not [string]::IsNullOrWhiteSpace($cleanPostFilter.RemediationHintWarning)) {
    throw 'Post-filter limpo nao deveria registrar RemediationHintWarning.'
}

$noisySplit = Split-StdoutByGamPlatformsNoise -Lines @($cleanLine, $noiseLineMsb)
if (@($noisySplit.NoiseLines).Count -ne 1) {
    throw "Esperava 1 linha de ruido; obtido: $(@($noisySplit.NoiseLines).Count)"
}
if (@($noisySplit.NonNoiseLines).Count -ne 1) {
    throw "Esperava 1 linha util; obtido: $(@($noisySplit.NonNoiseLines).Count)"
}

$noisyPostFilter = Get-GamPlatformsStdoutPostFilterResult -StdOutLines @($noiseLineMsb, $noiseLineNuGet) -ResolvedGeneXusDir $geneXusDir
if ($null -eq $noisyPostFilter.EnvironmentRemediationHints) {
    throw 'Com ruido GAM filtrado, environmentRemediationHints deveria estar presente.'
}
$filteredBlock = $noisyPostFilter.EnvironmentRemediationHints.gamPlatformsWriteDeniedFiltered
if ($filteredBlock.filteredLineCount -ne 2) {
    throw "Esperava filteredLineCount=2; obtido: $($filteredBlock.filteredLineCount)"
}

# Reparse do stdout (Read-MsBuildImportSignals) reintroduz a linha GAM em errors; a remocao
# pelo filtro precisa tirar o ruido e manter erro real (diagnostico 2026-11-28, exit 48 indevido).
$gamReparseLine = "C:\Program Files\dotnet\sdk\10.0.404\NuGet.targets(198,5): error : Access to the path 'C:\Program Files (x86)\GeneXus\GeneXus18\Library\GAM\Platforms\NetCorePostgreSQL\obj\f314c7c2.tmp' is denied. [C:\GxModels\X\GxDeps.csproj]"
$realError = "C:\Projeto\Foo.csproj(10,5): error CS0103: The name 'x' does not exist in the current context."

$noiseFromFilter = Get-GamPlatformsStdoutPostFilterResult -StdOutLines @($gamReparseLine, $realError) -ResolvedGeneXusDir 'C:\Program Files (x86)\GeneXus\GeneXus18'
if (@($noiseFromFilter.NoiseLines).Count -ne 1) {
    throw "Filtro deveria isolar 1 linha de ruido GAM; obtido: $(@($noiseFromFilter.NoiseLines).Count)"
}

$afterRemoval = @(Remove-GamPlatformsNoiseFromErrors -Errors @($gamReparseLine, $realError) -NoiseLines @($noiseFromFilter.NoiseLines))
if ($afterRemoval.Count -ne 1 -or $afterRemoval[0] -ne $realError) {
    throw "Remocao deveria manter so o erro real; obtido: $($afterRemoval -join ' | ')"
}

$onlyNoise = @(Remove-GamPlatformsNoiseFromErrors -Errors @($gamReparseLine) -NoiseLines @($noiseFromFilter.NoiseLines))
if ($onlyNoise.Count -ne 0) {
    throw "Lista so com ruido GAM deveria ficar vazia; obtido: $($onlyNoise -join ' | ')"
}

$noNoise = @(Remove-GamPlatformsNoiseFromErrors -Errors @($realError) -NoiseLines @())
if ($noNoise.Count -ne 1 -or $noNoise[0] -ne $realError) {
    throw 'Sem linhas de ruido, a lista de erros deve voltar inalterada.'
}

Write-Output 'GENEXUS_MSBUILD_GAM_PLATFORMS_SUPPORT_SELFTEST_OK'
