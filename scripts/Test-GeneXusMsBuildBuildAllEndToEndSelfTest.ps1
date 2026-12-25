#requires -Version 7.4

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

function Get-ArrayCount {
    param([AllowNull()]$Value)

    if ($null -eq $Value) {
        return 0
    }

    return @($Value).Count
}

function ConvertTo-CmdEchoLine {
    param([Parameter(Mandatory = $true)][string]$Line)

    # Escape minimo para cmd.exe (plano T2): | > & < e parenteses (CssProperties / Syntax error).
    $escaped = $Line.
        Replace('^', '^^').
        Replace('&', '^&').
        Replace('|', '^|').
        Replace('<', '^<').
        Replace('>', '^>').
        Replace('(', '^(').
        Replace(')', '^)')
    return ('echo {0}' -f $escaped)
}

function New-StaticCompressorWebDir {
    param(
        [Parameter(Mandatory = $true)][string]$KbDirectory,
        [Parameter(Mandatory = $true)][string[]]$JsFileNames
    )

    $webDir = Join-Path $KbDirectory 'NETPostgreSQL\web'
    [System.IO.Directory]::CreateDirectory($webDir) | Out-Null
    $validJs = 'var x = 1;'
    foreach ($name in $JsFileNames) {
        [System.IO.File]::WriteAllText(
            (Join-Path $webDir $name),
            $validJs,
            [System.Text.UTF8Encoding]::new($false))
    }
    return $webDir
}

function New-StaticCompressorContextLines {
    param(
        [Parameter(Mandatory = $true)][string]$WebDir,
        [Parameter(Mandatory = $true)][string[]]$SyntaxFiles,
        [switch]$OmitApplied,
        [string[]]$ExtraStdoutLines = @(),
        [string[]]$ExtraAfterSyntaxLines = @(),
        # Abre e fecha o bloco de eventos pos-build como no log real: depois da compressao e antes do sucesso.
        [switch]$PostBuildBlock
    )

    $lines = [System.Collections.Generic.List[string]]::new()
    [void]$lines.Add("echo The active environment is 'TestEnvironment'")
    [void]$lines.Add("echo The active environment is 'TestEnvironment'")
    [void]$lines.Add((ConvertTo-CmdEchoLine -Line 'Comprimindo arquivos estaticos ...'))

    $lineNo = 1900
    foreach ($file in $SyntaxFiles) {
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line ("{0}({1}): Expected '}}': -" -f $file, ($lineNo - 100))))
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line ('{0}({1}): Syntax error : }} [C:\exemplo\buildall.msbuild]' -f $file, $lineNo)))
        $lineNo += 50
    }

    foreach ($extra in @($ExtraAfterSyntaxLines)) {
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line $extra))
    }

    [void]$lines.Add((ConvertTo-CmdEchoLine -Line 'C:\exemplo\buildall.msbuild(40,5): warning : Some files could not be compressed.'))
    if ($PostBuildBlock) { [void]$lines.Add((ConvertTo-CmdEchoLine -Line 'Executando eventos pos-construcao ...')) }
    [void]$lines.Add((ConvertTo-CmdEchoLine -Line 'PostBuild-Gx: app_offline.htm removido - site religado.'))
    [void]$lines.Add((ConvertTo-CmdEchoLine -Line ('Fix-GxNegativeDomainKeys: raiz = {0}' -f $WebDir)))
    if (-not $OmitApplied) {
        $fileCount = @($SyntaxFiles).Count
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line (
            '[APLICADO] .js varridos=2966 | arquivos com chave negativa em gx.domain={0} | chaves corrigidas={0}' -f $fileCount)))
        foreach ($file in $SyntaxFiles) {
            [void]$lines.Add((ConvertTo-CmdEchoLine -Line ('    {0} -> 1 chave(s)' -f $file)))
        }
    }
    [void]$lines.Add((ConvertTo-CmdEchoLine -Line ('Verify-GxJs: raiz         = {0}  (via argumento)' -f $WebDir)))
    [void]$lines.Add((ConvertTo-CmdEchoLine -Line (
        'Verify-GxJs: verificados 2176 .js (modulos pulados: 389 | placeholders pulados: 0) | invalidos: 0 | tempo: 2237 ms')))

    foreach ($extra in @($ExtraStdoutLines)) {
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line $extra))
    }

    if ($PostBuildBlock) { [void]$lines.Add((ConvertTo-CmdEchoLine -Line '========== fim dos eventos pos-construcao ==========')) }

    # Sucesso e __BUILDALL_DONE__ ficam a cargo de Invoke-BuildAllScenario (FakeExitCode 0).
    return @($lines)
}

function Remove-WrapperArtifactDirectory {
    param(
        [AllowNull()][string]$MsBuildFilePath,
        [string]$RepositoryRoot
    )

    if ([string]::IsNullOrWhiteSpace($MsBuildFilePath)) {
        return
    }

    $artifactDirectory = Split-Path -Parent $MsBuildFilePath
    $allowedRoot = Join-Path $RepositoryRoot 'Temp\xpz-msbuild-build'
    $resolvedArtifactDirectory = [System.IO.Path]::GetFullPath($artifactDirectory)
    $resolvedAllowedRoot = [System.IO.Path]::GetFullPath($allowedRoot).TrimEnd('\\')
    $relative = [System.IO.Path]::GetRelativePath($resolvedAllowedRoot, $resolvedArtifactDirectory)

    # Aceita tambem a raiz paralela da fixture (<testRoot>\...\Temp\xpz-msbuild-build), e so ela.
    $fixtureRelative = if ($script:testRoot) { [System.IO.Path]::GetRelativePath([System.IO.Path]::GetFullPath($script:testRoot), $resolvedArtifactDirectory) } else { '..' }
    $inFixtureParallelRoot = ($fixtureRelative -notmatch '^(\.\.|$)') -and ((Split-Path -Parent $resolvedArtifactDirectory) -like '*\Temp\xpz-msbuild-build')
    if ((($relative -match '^(\.\.|$)') -and (-not $inFixtureParallelRoot)) -or (Split-Path -Leaf $resolvedArtifactDirectory) -notmatch '^gx-buildall-[0-9a-f]{32}$') {
        throw "Recusa de limpeza fora do artefato BuildAll do self-test: $resolvedArtifactDirectory"
    }

    if (Test-Path -LiteralPath $resolvedArtifactDirectory -PathType Container) {
        Remove-Item -LiteralPath $resolvedArtifactDirectory -Recurse -Force
    }
}

function Invoke-BuildAllScenario {
    param(
        [string]$ScenarioRoot,
        [string[]]$StdErrLines,
        # Leituras de GetActiveEnvironment na ordem do .msbuild: abertura (antes dos Set) e efetiva (depois).
        [string[]]$ContextLines = @(
            "echo The active environment is 'TestEnvironment'",
            "echo The active environment is 'TestEnvironment'"
        ),
        [int]$FakeExitCode = 0,
        # Parametros extras do wrapper (ex.: ParallelKbRoot), em hashtable para splat nomeado. Vazio preserva a chamada original.
        [hashtable]$ExtraWrapperParams = @{},
        # Pasta de scripts do wrapper exercitado; uma copia temporaria permite retirar um motor auxiliar.
        [string]$ScriptsRoot = $PSScriptRoot
    )

    $fakeGeneXusDirectory = Join-Path $ScenarioRoot 'GeneXus'
    $fakeKbDirectory = Join-Path $ScenarioRoot 'Kb'
    $workingDirectory = Join-Path $ScenarioRoot 'work'
    $logPath = Join-Path $ScenarioRoot 'result.json'
    $fakeMsBuildPath = Join-Path $ScenarioRoot 'fake-msbuild.cmd'

    foreach ($directory in @($fakeGeneXusDirectory, $fakeKbDirectory, $workingDirectory)) {
        [System.IO.Directory]::CreateDirectory($directory) | Out-Null
    }

    [System.IO.File]::WriteAllText(
        (Join-Path $fakeGeneXusDirectory 'Genexus.Tasks.targets'),
        '<Project />',
        [System.Text.UTF8Encoding]::new($false))

    $cmdLines = @(
        '@echo off',
        'echo __KB_OPEN__=true'
    )
    $cmdLines += $ContextLines
    if ($FakeExitCode -eq 0) {
        $cmdLines += @(
            'echo ^> Build All Task Sucesso',
            'echo ========== Build All Task terminado ==========',
            'echo __BUILDALL_DONE__=true'
        )
    }
    foreach ($line in $StdErrLines) {
        $cmdLines += ('1>&2 echo ' + $line)
    }
    $cmdLines += ('exit /b {0}' -f $FakeExitCode)
    [System.IO.File]::WriteAllText(
        $fakeMsBuildPath,
        ($cmdLines -join "`r`n") + "`r`n",
        [System.Text.Encoding]::ASCII)

    $wrapperPath = Join-Path $ScriptsRoot 'Invoke-GeneXusKbBuildAll.ps1'
    $wrapperOutput = & $wrapperPath `
        -KbPath $fakeKbDirectory `
        -WorkingDirectory $workingDirectory `
        -LogPath $logPath `
        -GeneXusDir $fakeGeneXusDirectory `
        -MsBuildPath $fakeMsBuildPath `
        -EnvironmentName 'TestEnvironment' `
        @ExtraWrapperParams
    $wrapperExitCode = $LASTEXITCODE
    $jsonText = @($wrapperOutput) -join [Environment]::NewLine

    return [ordered]@{
        ExitCode = $wrapperExitCode
        Diagnostic = ($jsonText | ConvertFrom-Json -Depth 16)
    }
}

function Invoke-StartMolde {
    # Molde Start-KbBuildAll como processo dedicado, a unica forma suportada: argv, stdout, stderr e exit separados.
    param(
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [string]$SharedSkillsRoot = (Split-Path -Parent $PSScriptRoot)
    )

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new('pwsh')
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $moldePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'xpz-kb-parallel-setup\examples\Start-KbBuildAll.example.ps1'
    foreach ($argument in @('-NoProfile', '-NonInteractive', '-File', $moldePath, '-SharedSkillsRoot', $SharedSkillsRoot) + $Arguments) {
        $startInfo.ArgumentList.Add($argument)
    }
    $process = [System.Diagnostics.Process]::Start($startInfo)
    try {
        $stdOutTask = $process.StandardOutput.ReadToEndAsync()
        $stdErrTask = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(180000)) {
            $process.Kill($true)
            throw 'Molde Start-KbBuildAll nao terminou em 180 segundos.'
        }
        $process.WaitForExit()
        return [pscustomobject]@{ ExitCode = $process.ExitCode; StdOut = $stdOutTask.Result; StdErr = $stdErrTask.Result }
    }
    finally {
        $process.Dispose()
    }
}

function New-FakeEngineRoot {
    # Motor falso com o param() real do BuildAll; so o corpo muda.
    param([string]$Root, [string]$Body)

    $tokens = $null
    $errors = $null
    $engineAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Invoke-GeneXusKbBuildAll.ps1'), [ref]$tokens, [ref]$errors)
    [System.IO.Directory]::CreateDirectory((Join-Path $Root 'scripts')) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $Root 'scripts\Invoke-GeneXusKbBuildAll.ps1'), ($engineAst.ParamBlock.Extent.Text + "`n" + $Body), [System.Text.UTF8Encoding]::new($false))
    return $Root
}

function New-StartMoldeFixture {
    # KB, GeneXus, MSBuild falso e pasta paralela com metadata; devolve os argumentos comuns do molde.
    param([string]$Root, [string]$WebDirectory = '', [string]$HostingKind = '')

    foreach ($directory in @('GeneXus', 'Kb', 'parallel')) {
        [System.IO.Directory]::CreateDirectory((Join-Path $Root $directory)) | Out-Null
    }
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText((Join-Path $Root 'GeneXus\Genexus.Tasks.targets'), '<Project />', $utf8)
    $metadata = @('---', 'deployment_environment_name: TestEnvironment', 'kb_environment_count: 1', 'kb_environment_names: TestEnvironment')
    if ($HostingKind) { $metadata += "deployment_hosting_kind: $HostingKind" }
    if ($WebDirectory) { $metadata += "kb_environment_web_dirs: TestEnvironment=$WebDirectory" }
    [System.IO.File]::WriteAllText((Join-Path $Root 'parallel\kb-source-metadata.md'), ((@($metadata) + @('---', '')) -join "`n"), $utf8)
    # O sentinela ao lado do .cmd prova se o MSBuild chegou a rodar.
    $cmdLines = @(
        '@echo off'
        'echo x> "%~dp0msbuild-rodou.txt"'
        'echo __KB_OPEN__=true'
        "echo The active environment is 'TestEnvironment'"
        "echo The active environment is 'TestEnvironment'"
        'echo ^> Build All Task Sucesso'
        'echo ========== Build All Task terminado =========='
        'echo __BUILDALL_DONE__=true'
        'exit /b 0'
    )
    [System.IO.File]::WriteAllText((Join-Path $Root 'fake-msbuild.cmd'), ($cmdLines -join "`r`n") + "`r`n", [System.Text.Encoding]::ASCII)
    return @(
        '-KbPath', (Join-Path $Root 'Kb')
        '-ParallelKbRoot', (Join-Path $Root 'parallel')
        '-GeneXusDir', (Join-Path $Root 'GeneXus')
        '-MsBuildPath', (Join-Path $Root 'fake-msbuild.cmd')
    )
}

function Assert-StartMoldeResult {
    # Codigo do processo igual ao do JSON gravado, e stdout com esse JSON e nada mais.
    param([string]$Name, $Run, [string]$LogPath, [int]$ExitCode)

    Assert-True -Condition (Test-Path -LiteralPath $LogPath -PathType Leaf) -Message ("{0}: log ausente; exit {1}, stderr '{2}'." -f $Name, $Run.ExitCode, $Run.StdErr)
    $json = [System.IO.File]::ReadAllText($LogPath) | ConvertFrom-Json -Depth 16
    Assert-True -Condition ($Run.ExitCode -eq $ExitCode -and $json.exitCode -eq $ExitCode) -Message ("{0}: esperado exit {1}; processo {2}, JSON {3}, status '{4}', motivos '{5}'." -f $Name, $ExitCode, $Run.ExitCode, $json.exitCode, $json.status, (@($json.blockingReasons) -join ' / '))
    $stdOutJson = $null
    try { $stdOutJson = $Run.StdOut | ConvertFrom-Json -Depth 16 } catch { $stdOutJson = $null }
    Assert-True -Condition ($null -ne $stdOutJson -and $stdOutJson.exitCode -eq $ExitCode) -Message ("{0}: stdout deveria ter so o JSON do motor." -f $Name)
    return $json
}

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('gx-buildall-e2e-selftest-' + [System.Guid]::NewGuid().ToString('N'))
$noise = "context [anonymous] 1:12 attribute component isn't defined"
$artifactDirectories = New-Object System.Collections.Generic.List[string]

try {
    [System.IO.Directory]::CreateDirectory($testRoot) | Out-Null

    $noiseOnly = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'noise-only') -StdErrLines @($noise, $noise, $noise)
    $noiseOnlyArtifact = [string]$noiseOnly.Diagnostic.artifacts.MsBuildFilePath
    $artifactDirectories.Add($noiseOnlyArtifact)

    Assert-True -Condition ($noiseOnly.ExitCode -eq 0) -Message ("BuildAll com ruido conhecido deveria encerrar com exit 0; recebeu exit {0}, status '{1}', resumo '{2}'." -f $noiseOnly.ExitCode, $noiseOnly.Diagnostic.status, $noiseOnly.Diagnostic.summary)
    Assert-True -Condition ($noiseOnly.Diagnostic.executionEvidence.msBuildExitCode -eq 0) -Message 'executionEvidence.msBuildExitCode deveria ser 0.'
    Assert-True -Condition ($noiseOnly.Diagnostic.observedContext.KbOpen -eq $true) -Message 'KbOpen deveria ser true.'
    Assert-True -Condition ($noiseOnly.Diagnostic.observedContext.BuildAllDone -eq $true) -Message 'BuildAllDone deveria ser true.'
    Assert-True -Condition ($noiseOnly.Diagnostic.postProcessingFailed -eq $false) -Message ("postProcessingFailed deveria ser false; erro: {0}" -f $noiseOnly.Diagnostic.postProcessingError)
    Assert-True -Condition ((Get-ArrayCount -Value $noiseOnly.Diagnostic.stderrFilteredNoise) -eq 3) -Message 'As tres linhas de ruido conhecido deveriam permanecer em stderrFilteredNoise.'
    Assert-True -Condition ((Get-ArrayCount -Value $noiseOnly.Diagnostic.stderrContent) -eq 0) -Message 'stderrContent deveria ficar vazio quando stderr contem somente ruido conhecido.'
    Assert-True -Condition ($noiseOnly.Diagnostic.status -eq 'compilou limpo') -Message 'Ruido conhecido isolado nao pode degradar a classificacao operacional.'
    Assert-True -Condition ($noiseOnly.Diagnostic.exitCode -eq 0 -and -not $noiseOnly.Diagnostic.msBuildCategoryBBlocked) -Message 'Cenario de ruido conhecido deveria permanecer como sucesso operacional.'

    # Ruido GAM no stdout com msBuildExitCode 0 (diagnostico 2026-11-28): o filtro GAM isola a linha,
    # e o reparse do log bruto nao pode reintroduzi-la como erro de Categoria B (exit 48 indevido).
    $gamStdoutLine = "C:\Program Files\dotnet\sdk\10.0.404\NuGet.targets(198,5): error : Access to the path 'C:\Program Files (x86)\GeneXus\GeneXus18\Library\GAM\Platforms\NetCorePostgreSQL\obj\f314c7c2.tmp' is denied. [C:\GxModels\X\GxDeps.csproj]"
    $gamStdout = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'gam-stdout-noise') -StdErrLines @() -ContextLines @(
        "echo The active environment is 'TestEnvironment'",
        "echo The active environment is 'TestEnvironment'",
        (ConvertTo-CmdEchoLine -Line $gamStdoutLine)
    )
    $gamArtifact = [string]$gamStdout.Diagnostic.artifacts.MsBuildFilePath
    $artifactDirectories.Add($gamArtifact)

    Assert-True -Condition ($gamStdout.Diagnostic.executionEvidence.msBuildExitCode -eq 0) -Message 'Ruido GAM no stdout deveria preservar msBuildExitCode 0.'
    Assert-True -Condition (-not $gamStdout.Diagnostic.msBuildCategoryBBlocked) -Message ("Ruido GAM no stdout nao pode acionar Categoria B; recebeu exitCode {0}, blockingReasons: {1}." -f $gamStdout.Diagnostic.exitCode, (@($gamStdout.Diagnostic.blockingReasons) -join ' / '))
    Assert-True -Condition ($gamStdout.Diagnostic.exitCode -ne 48) -Message ("Ruido GAM isolado nao pode sair 48; recebeu {0}." -f $gamStdout.Diagnostic.exitCode)
    Assert-True -Condition ([string]$gamStdout.Diagnostic.stdoutFilteredNoise -match 'GAM\\Platforms') -Message 'A linha GAM deveria aparecer em stdoutFilteredNoise.'

    # Controle negativo: erro real de compilacao no stdout, com msBuildExitCode 0, continua sendo Categoria B (exit 48).
    # Forma reconhecida pelo reparse (Get-ErrorLines): "error :". Linhas no formato "error CSxxxx:" nao entram em buildErrors (comportamento atual, nao coberto aqui).
    $realStdoutLine = "C:\Projeto\Foo.csproj(10,5): error : The name 'x' does not exist in the current context."
    $realStdout = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'real-stdout-error') -StdErrLines @() -ContextLines @(
        "echo The active environment is 'TestEnvironment'",
        "echo The active environment is 'TestEnvironment'",
        (ConvertTo-CmdEchoLine -Line $realStdoutLine)
    )
    $realArtifact = [string]$realStdout.Diagnostic.artifacts.MsBuildFilePath
    $artifactDirectories.Add($realArtifact)

    Assert-True -Condition ($realStdout.ExitCode -eq 48 -and $realStdout.Diagnostic.exitCode -eq 48) -Message ("Erro real no stdout deveria continuar sendo Categoria B (exit 48); recebeu {0}." -f $realStdout.ExitCode)
    Assert-True -Condition ([bool]$realStdout.Diagnostic.msBuildCategoryBBlocked) -Message 'Erro real no stdout deveria marcar msBuildCategoryBBlocked.'

    $mixed = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'mixed') -StdErrLines @($noise, $noise, $noise, 'ERRO REAL: detalhe preservado')
    $mixedArtifact = [string]$mixed.Diagnostic.artifacts.MsBuildFilePath
    $artifactDirectories.Add($mixedArtifact)

    Assert-True -Condition ($mixed.ExitCode -eq 0) -Message 'Stderr misto nao deve alterar o exitCode bruto do wrapper neste cenario.'
    Assert-True -Condition ($mixed.Diagnostic.executionEvidence.msBuildExitCode -eq 0) -Message 'Stderr misto deveria preservar msBuildExitCode 0.'
    Assert-True -Condition ($mixed.Diagnostic.observedContext.KbOpen -eq $true -and $mixed.Diagnostic.observedContext.BuildAllDone -eq $true) -Message 'Stderr misto deveria preservar os sinais de conclusao operacional.'
    Assert-True -Condition ((Get-ArrayCount -Value $mixed.Diagnostic.stderrFilteredNoise) -eq 3) -Message 'Stderr misto deveria manter as tres linhas conhecidas em stderrFilteredNoise.'
    Assert-True -Condition ((Get-ArrayCount -Value $mixed.Diagnostic.stderrContent) -eq 1) -Message 'Stderr misto deveria preservar uma linha real em stderrContent.'
    Assert-True -Condition ([string]$mixed.Diagnostic.stderrContent[0] -eq 'ERRO REAL: detalhe preservado') -Message 'A linha real do stderr misto foi perdida ou alterada.'
    Assert-True -Condition ($mixed.Diagnostic.postProcessingFailed -eq $false) -Message 'Stderr misto nao deveria causar falha de pos-processamento.'
    Assert-True -Condition ($mixed.Diagnostic.status -eq 'operacao concluida, pendente de confirmacao funcional') -Message 'Stderr misto deveria rebaixar a classificacao conforme o contrato do wrapper.'
    Assert-True -Condition ($mixed.Diagnostic.exitCode -eq 0 -and -not $mixed.Diagnostic.msBuildCategoryBBlocked) -Message 'Stderr misto deveria manter exit 0 sem declarar sucesso limpo.'

    # Troca de environment bem-sucedida: o efetivo e a leitura posterior ao SetActiveEnvironment,
    # nao a de abertura (caso real: build em NETPostgreSQL relatado como '.Net Environment').
    $switched = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'environment-switch') -StdErrLines @() -ContextLines @(
        "echo The active environment is '.Net Environment'",
        'echo ^> Set Active Environment Sucesso',
        "echo The active environment is 'TestEnvironment'"
    )
    $artifactDirectories.Add([string]$switched.Diagnostic.artifacts.MsBuildFilePath)

    Assert-True -Condition ($switched.ExitCode -eq 0) -Message ("Troca de environment deveria encerrar com exit 0; recebeu exit {0}, status '{1}'." -f $switched.ExitCode, $switched.Diagnostic.status)
    Assert-True -Condition ([string]$switched.Diagnostic.observedContext.ActiveEnvironment -eq 'TestEnvironment') -Message ("ActiveEnvironment deveria ser o environment efetivo apos SetActiveEnvironment; recebeu '{0}'." -f $switched.Diagnostic.observedContext.ActiveEnvironment)
    Assert-True -Condition ([string]$switched.Diagnostic.observedContext.ActiveEnvironmentAtOpen -eq '.Net Environment') -Message ("ActiveEnvironmentAtOpen deveria preservar o environment de abertura; recebeu '{0}'." -f $switched.Diagnostic.observedContext.ActiveEnvironmentAtOpen)
    Assert-True -Condition (@($switched.Diagnostic.warnings | Where-Object { [string]$_ -match 'GetActiveEnvironment' }).Count -eq 0) -Message 'Troca bem-sucedida com leitura posterior nao deveria gerar aviso de leitura ausente.'
    Assert-True -Condition ($switched.Diagnostic.status -eq 'compilou limpo') -Message ("Troca de environment bem-sucedida nao deveria rebaixar o status; recebeu '{0}'." -f $switched.Diagnostic.status)

    # O .msbuild gerado precisa ler o environment antes e depois do SetActiveEnvironment, e so entao compilar.
    $msBuildText = [System.IO.File]::ReadAllText([string]$switched.Diagnostic.artifacts.MsBuildFilePath)
    $firstGetEnvironment = $msBuildText.IndexOf('<GetActiveEnvironment', [System.StringComparison]::Ordinal)
    $setEnvironment = $msBuildText.IndexOf('<SetActiveEnvironment', [System.StringComparison]::Ordinal)
    $lastGetEnvironment = $msBuildText.LastIndexOf('<GetActiveEnvironment', [System.StringComparison]::Ordinal)
    $buildAll = $msBuildText.IndexOf('<BuildAll', [System.StringComparison]::Ordinal)
    Assert-True -Condition ($firstGetEnvironment -ge 0 -and $firstGetEnvironment -lt $setEnvironment -and $setEnvironment -lt $lastGetEnvironment -and $lastGetEnvironment -lt $buildAll) -Message 'O .msbuild deveria ter GetActiveEnvironment antes e depois de SetActiveEnvironment, ambos antes de BuildAll.'

    # Troca pedida sem leitura posterior: nao reportar o environment de abertura como efetivo.
    $unconfirmed = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'environment-unconfirmed') -StdErrLines @() -ContextLines @(
        "echo The active environment is '.Net Environment'"
    )
    $artifactDirectories.Add([string]$unconfirmed.Diagnostic.artifacts.MsBuildFilePath)

    Assert-True -Condition ($null -eq $unconfirmed.Diagnostic.observedContext.ActiveEnvironment) -Message ("Sem leitura posterior ao Set, ActiveEnvironment deveria ficar nulo; recebeu '{0}'." -f $unconfirmed.Diagnostic.observedContext.ActiveEnvironment)
    Assert-True -Condition ([string]$unconfirmed.Diagnostic.observedContext.ActiveEnvironmentAtOpen -eq '.Net Environment') -Message 'ActiveEnvironmentAtOpen deveria registrar a leitura de abertura.'
    Assert-True -Condition (@($unconfirmed.Diagnostic.warnings | Where-Object { [string]$_ -match 'posterior a SetActiveEnvironment' }).Count -eq 1) -Message 'Sem leitura posterior ao Set, o wrapper deveria avisar que o environment efetivo nao foi observado.'

    # SetActiveEnvironment falhou: o bloqueio cita o environment de abertura, que segue ativo.
    $setFailed = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'environment-set-failed') -StdErrLines @() -FakeExitCode 1 -ContextLines @(
        "echo The active environment is '.Net Environment'",
        "echo Ambiente 'TestEnvironment' nao existe",
        'echo Set Active Environment falhou'
    )
    $artifactDirectories.Add([string]$setFailed.Diagnostic.artifacts.MsBuildFilePath)

    $setFailedReason = @($setFailed.Diagnostic.blockingReasons | Where-Object { [string]$_ -match '^SetActiveEnvironment falhou' })
    Assert-True -Condition ($setFailedReason.Count -eq 1) -Message 'Falha de SetActiveEnvironment deveria gerar um blockingReason especifico.'
    Assert-True -Condition ([string]$setFailedReason[0] -match "momento da abertura era '\.Net Environment'") -Message ("O blockingReason deveria citar o environment de abertura; recebeu '{0}'." -f $setFailedReason[0])
    Assert-True -Condition ([string]$setFailed.Diagnostic.observedContext.ActiveEnvironment -eq '.Net Environment') -Message 'Com SetActiveEnvironment falho, o environment efetivo continua sendo o de abertura.'

    # --- T2 S1–S6: caso conhecido do compressor de estaticos (dispensa Categoria B) ---
    if (-not (Get-Command -Name node -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'ASSERT_FAILED: node e pre-requisito dos cenarios S1-S6 (node --check por arquivo corrigido).'
    }

    $cssPropertiesLine = "O acesso ao caminho 'C:\Program Files (x86)\GeneXus\GeneXus18\CssProperties.json' foi negado."

    # S1: um arquivo → exit 0 pendente, recognized=true, buildErrors vazio.
    $s1Root = Join-Path $testRoot 'static-s1'
    $s1Kb = Join-Path $s1Root 'Kb'
    [System.IO.Directory]::CreateDirectory($s1Kb) | Out-Null
    $s1Web = New-StaticCompressorWebDir -KbDirectory $s1Kb -JsFileNames @('arquivo-generico.js')
    $s1 = Invoke-BuildAllScenario -ScenarioRoot $s1Root -StdErrLines @() -ContextLines (
        New-StaticCompressorContextLines -WebDir $s1Web -SyntaxFiles @('arquivo-generico.js'))
    $artifactDirectories.Add([string]$s1.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($s1.ExitCode -eq 0) -Message ("S1 deveria exit 0; recebeu {0}, status '{1}'." -f $s1.ExitCode, $s1.Diagnostic.status)
    Assert-True -Condition ($s1.Diagnostic.status -eq 'operacao concluida, pendente de confirmacao funcional') -Message ("S1 status pendente esperado; recebeu '{0}'." -f $s1.Diagnostic.status)
    Assert-True -Condition ($s1.Diagnostic.staticCompressorKnownCase.recognized -eq $true) -Message ("S1 recognized deveria ser true; reason={0}" -f $s1.Diagnostic.staticCompressorKnownCase.reason)
    Assert-True -Condition ((Get-ArrayCount -Value $s1.Diagnostic.buildErrors) -eq 0) -Message 'S1 buildErrors deveria ficar vazio apos a dispensa.'
    Assert-True -Condition ((Get-ArrayCount -Value $s1.Diagnostic.staticCompressorKnownCase.files) -eq 1) -Message 'S1 deveria listar 1 arquivo no caso conhecido.'
    # O caso conhecido do compressor e causa propria da pendencia: o veredito de base do registro nao o aceita.
    Assert-True -Condition (@($s1.Diagnostic.pendingCauses) -contains 'staticCompressor') -Message ("S1 pendingCauses deveria conter staticCompressor; recebeu '{0}'." -f (@($s1.Diagnostic.pendingCauses) -join ', '))

    # S2: dois arquivos → mesmo resultado.
    $s2Root = Join-Path $testRoot 'static-s2'
    $s2Kb = Join-Path $s2Root 'Kb'
    [System.IO.Directory]::CreateDirectory($s2Kb) | Out-Null
    $s2Web = New-StaticCompressorWebDir -KbDirectory $s2Kb -JsFileNames @('arquivo-generico.js', 'outro-generico.js')
    $s2 = Invoke-BuildAllScenario -ScenarioRoot $s2Root -StdErrLines @() -ContextLines (
        New-StaticCompressorContextLines -WebDir $s2Web -SyntaxFiles @('arquivo-generico.js', 'outro-generico.js'))
    $artifactDirectories.Add([string]$s2.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($s2.ExitCode -eq 0) -Message ("S2 deveria exit 0; recebeu {0}." -f $s2.ExitCode)
    Assert-True -Condition ($s2.Diagnostic.staticCompressorKnownCase.recognized -eq $true) -Message ("S2 recognized deveria ser true; reason={0}" -f $s2.Diagnostic.staticCompressorKnownCase.reason)
    Assert-True -Condition ((Get-ArrayCount -Value $s2.Diagnostic.staticCompressorKnownCase.files) -eq 2) -Message 'S2 deveria listar 2 arquivos.'
    Assert-True -Condition ((Get-ArrayCount -Value $s2.Diagnostic.buildErrors) -eq 0) -Message 'S2 buildErrors deveria ficar vazio.'

    # S3: sem [APLICADO] → exit 48.
    $s3Root = Join-Path $testRoot 'static-s3'
    $s3Kb = Join-Path $s3Root 'Kb'
    [System.IO.Directory]::CreateDirectory($s3Kb) | Out-Null
    $s3Web = New-StaticCompressorWebDir -KbDirectory $s3Kb -JsFileNames @('arquivo-generico.js')
    $s3 = Invoke-BuildAllScenario -ScenarioRoot $s3Root -StdErrLines @() -ContextLines (
        New-StaticCompressorContextLines -WebDir $s3Web -SyntaxFiles @('arquivo-generico.js') -OmitApplied)
    $artifactDirectories.Add([string]$s3.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($s3.ExitCode -eq 48) -Message ("S3 sem [APLICADO] deveria exit 48; recebeu {0}, status '{1}'." -f $s3.ExitCode, $s3.Diagnostic.status)
    Assert-True -Condition ($s3.Diagnostic.staticCompressorKnownCase.recognized -ne $true) -Message 'S3 nao deveria reconhecer o caso conhecido.'

    # S4: erro CS extra no stdout → exit 48.
    $s4Root = Join-Path $testRoot 'static-s4'
    $s4Kb = Join-Path $s4Root 'Kb'
    [System.IO.Directory]::CreateDirectory($s4Kb) | Out-Null
    $s4Web = New-StaticCompressorWebDir -KbDirectory $s4Kb -JsFileNames @('arquivo-generico.js')
    $s4 = Invoke-BuildAllScenario -ScenarioRoot $s4Root -StdErrLines @() -ContextLines (
        New-StaticCompressorContextLines -WebDir $s4Web -SyntaxFiles @('arquivo-generico.js') `
            -ExtraAfterSyntaxLines @('C:\exemplo\gerado.cs(2342,15): error CS0019: Operator "+" cannot be applied.'))
    $artifactDirectories.Add([string]$s4.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($s4.ExitCode -eq 48) -Message ("S4 com CS extra deveria exit 48; recebeu {0}." -f $s4.ExitCode)
    Assert-True -Condition ($s4.Diagnostic.staticCompressorKnownCase.recognized -ne $true) -Message 'S4 nao deveria reconhecer o caso conhecido.'

    # S5: erro no stderr → exit 48.
    $s5Root = Join-Path $testRoot 'static-s5'
    $s5Kb = Join-Path $s5Root 'Kb'
    [System.IO.Directory]::CreateDirectory($s5Kb) | Out-Null
    $s5Web = New-StaticCompressorWebDir -KbDirectory $s5Kb -JsFileNames @('arquivo-generico.js')
    $s5 = Invoke-BuildAllScenario -ScenarioRoot $s5Root -StdErrLines @('error : falha') -ContextLines (
        New-StaticCompressorContextLines -WebDir $s5Web -SyntaxFiles @('arquivo-generico.js'))
    $artifactDirectories.Add([string]$s5.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($s5.ExitCode -eq 48) -Message ("S5 com erro no stderr deveria exit 48; recebeu {0}." -f $s5.ExitCode)
    Assert-True -Condition ($s5.Diagnostic.staticCompressorKnownCase.recognized -ne $true) -Message 'S5 nao deveria reconhecer o caso conhecido.'

    # S6: caso valido + CssProperties (A2) → exit 0 pendente.
    $s6Root = Join-Path $testRoot 'static-s6'
    $s6Kb = Join-Path $s6Root 'Kb'
    [System.IO.Directory]::CreateDirectory($s6Kb) | Out-Null
    $s6Web = New-StaticCompressorWebDir -KbDirectory $s6Kb -JsFileNames @('arquivo-generico.js')
    $s6 = Invoke-BuildAllScenario -ScenarioRoot $s6Root -StdErrLines @() -ContextLines (
        New-StaticCompressorContextLines -WebDir $s6Web -SyntaxFiles @('arquivo-generico.js') `
            -ExtraStdoutLines @($cssPropertiesLine))
    $artifactDirectories.Add([string]$s6.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($s6.ExitCode -eq 0) -Message ("S6 com CssProperties deveria exit 0; recebeu {0}, reason={1}." -f $s6.ExitCode, $s6.Diagnostic.staticCompressorKnownCase.reason)
    Assert-True -Condition ($s6.Diagnostic.status -eq 'operacao concluida, pendente de confirmacao funcional') -Message ("S6 status pendente esperado; recebeu '{0}'." -f $s6.Diagnostic.status)
    Assert-True -Condition ($s6.Diagnostic.staticCompressorKnownCase.recognized -eq $true) -Message ("S6 recognized deveria ser true (A2); reason={0}" -f $s6.Diagnostic.staticCompressorKnownCase.reason)
    Assert-True -Condition ((Get-ArrayCount -Value $s6.Diagnostic.buildErrors) -eq 0) -Message 'S6 buildErrors deveria ficar vazio.'

    # --- Registro de eventos pos-build (cenario dedicado; S1-S6 e New-StaticCompressorContextLines nao mudam) ---
    function New-PostBuildContextLines {
        param([string[]]$Events)

        $lines = New-Object System.Collections.Generic.List[string]
        [void]$lines.Add("echo The active environment is 'TestEnvironment'")
        [void]$lines.Add("echo The active environment is 'TestEnvironment'")
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line 'Executando eventos pos-construcao ...'))
        foreach ($event in $Events) {
            [void]$lines.Add((ConvertTo-CmdEchoLine -Line $event))
        }
        [void]$lines.Add((ConvertTo-CmdEchoLine -Line '========== fim dos eventos pos-construcao =========='))
        return @($lines)
    }

    $pbA1 = '[APLICADO] .js varridos=2966 | arquivos com chave negativa em gx.domain=1 | chaves corrigidas=1'
    $pbB1 = 'Verify-GxJs: verificados 2176 .js (modulos pulados: 389 | placeholders pulados: 0) | invalidos: 0 | tempo: 2237 ms'
    $pbC1 = 'CommonRspHealth: OK - genexus.programs.common.rsp ok (439 itens, 221 dominios); 218 gxdomain*.cs no disco'
    $pbA2 = '[APLICADO] .js varridos=2977 | arquivos com chave negativa em gx.domain=4 | chaves corrigidas=5'
    $pbB2 = 'Verify-GxJs: verificados 2190 .js (modulos pulados: 391 | placeholders pulados: 0) | invalidos: 0 | tempo: 9 ms'
    $pbC2 = 'CommonRspHealth: OK - genexus.programs.common.rsp ok (450 itens, 230 dominios); 220 gxdomain*.cs no disco'
    $pbB3 = 'Verify-GxJs: verificados 2190 .js (modulos pulados: 391 | placeholders pulados: 0) | invalidos: 1 | tempo: 9 ms'
    $pbC3 = 'CommonRspHealth: OK - genexus.programs.common.bld ok (450 itens, 230 dominios); 220 gxdomain*.cs no disco'

    $pbParallelRoot = Join-Path $testRoot 'pb-parallel'
    [System.IO.Directory]::CreateDirectory($pbParallelRoot) | Out-Null
    $pbMetadataText = @(
        '---'
        'deployment_environment_name: TestEnvironment'
        'deployment_hosting_kind: dotnet-core-self-host'
        'kb_environment_count: 1'
        'kb_environment_names: TestEnvironment'
        '---'
        ''
        '## Notas'
        ''
        'conteudo preexistente'
        ''
    ) -join "`n"
    [System.IO.File]::WriteAllText((Join-Path $pbParallelRoot 'kb-source-metadata.md'), $pbMetadataText, [System.Text.UTF8Encoding]::new($false))
    $pbWrapperParams = @{ ParallelKbRoot = $pbParallelRoot }

    # PB1: sem metadata -> o registro nao e consultado, e o wrapper avisa; pendente.
    $pbN1 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'pb-no-metadata') -StdErrLines @() -ContextLines (New-PostBuildContextLines -Events @($pbA1, $pbB1, $pbC1))
    $artifactDirectories.Add([string]$pbN1.Diagnostic.artifacts.MsBuildFilePath)
    $pbN1Classification = $pbN1.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition ([string]$pbN1Classification.registryStatus.state -eq 'metadataNotProvided') -Message ("PB1 registryStatus.state deveria ser metadataNotProvided; recebeu '{0}'." -f $pbN1Classification.registryStatus.state)
    Assert-True -Condition ($pbN1.Diagnostic.status -eq 'operacao concluida, pendente de confirmacao funcional') -Message ("PB1 deveria ficar pendente sem registro; recebeu '{0}'." -f $pbN1.Diagnostic.status)
    Assert-True -Condition (@($pbN1.Diagnostic.warnings | Where-Object { [string]$_ -match 'Registro de eventos pos-build nao consultado: kb-source-metadata\.md nao informado' }).Count -eq 1) -Message 'PB1 deveria avisar que o registro nao foi consultado.'

    # PB2: metadata sem entrada para o environment -> pendente; o aviso indica o registro.
    $pbN2 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'pb-no-entry') -StdErrLines @() -ContextLines (New-PostBuildContextLines -Events @($pbA1, $pbB1, $pbC1)) -ExtraWrapperParams $pbWrapperParams
    $artifactDirectories.Add([string]$pbN2.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ([string]$pbN2.Diagnostic.stdoutSignals.postBuildEventClassification.registryStatus.state -eq 'noEntryForEnvironment') -Message 'PB2 registryStatus.state deveria ser noEntryForEnvironment.'
    Assert-True -Condition ($pbN2.Diagnostic.status -eq 'operacao concluida, pendente de confirmacao funcional') -Message 'PB2 deveria ficar pendente sem entrada registrada.'
    Assert-True -Condition (@($pbN2.Diagnostic.warnings | Where-Object { [string]$_ -match "Nenhum evento pos-build registrado para 'TestEnvironment'" }).Count -eq 1) -Message 'PB2 deveria avisar que nenhum evento esta registrado para o environment.'

    # nextStep: sem metadata o registro nao foi consultado (sem nextStep); sem entrada, o build encaminha
    # para a auditoria de setup da skill xpz-kb-parallel-setup, sem citar script de registro.
    Assert-True -Condition ($null -eq $pbN1Classification.nextStep) -Message 'PB1 nao deveria ter nextStep quando o registro nao foi consultado.'
    $pbN2NextStep = [string]$pbN2.Diagnostic.stdoutSignals.postBuildEventClassification.nextStep
    Assert-True -Condition ($pbN2NextStep -match 'xpz-kb-parallel-setup' -and $pbN2NextStep -match 'auditoria de setup' -and $pbN2NextStep -notmatch 'Register-') -Message ("PB2 nextStep deveria apontar para a auditoria de setup sem citar script de registro; recebeu '{0}'." -f $pbN2NextStep)
    Assert-True -Condition (@($pbN2.Diagnostic.warnings | Where-Object { [string]$_ -eq $pbN2NextStep }).Count -eq 1) -Message 'PB2 deveria repetir o nextStep nos avisos.'
    Assert-True -Condition (@($pbN2.Diagnostic.warnings | Where-Object { [string]$_ -match 'Register-GeneXusKbPostBuildEvents' }).Count -eq 0) -Message 'PB2 nao deveria citar o script de registro nos avisos do build.'

    # Registro a partir do JSON do proprio build (linhas com contagens do PB1).
    & (Join-Path $PSScriptRoot 'Register-GeneXusKbPostBuildEvents.ps1') `
        -BuildResultJsonPath (Join-Path $testRoot 'pb-no-entry\result.json') `
        -EnvironmentName 'TestEnvironment' -KbParallelRoot $pbParallelRoot -ConfirmRegistration -AsJson | Out-Null

    # PB3: contagens novas (A, B e C) depois do registro -> compilou limpo, sem legado.
    $pbN3 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'pb-registered') -StdErrLines @() -ContextLines (New-PostBuildContextLines -Events @($pbA2, $pbB2, $pbC2)) -ExtraWrapperParams $pbWrapperParams
    $artifactDirectories.Add([string]$pbN3.Diagnostic.artifacts.MsBuildFilePath)
    $pbN3Classification = $pbN3.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition ([string]$pbN3Classification.registryStatus.state -eq 'available') -Message ("PB3 registryStatus.state deveria ser available; recebeu '{0}'." -f $pbN3Classification.registryStatus.state)
    Assert-True -Condition ($null -eq $pbN3Classification.nextStep) -Message 'PB3 nao deveria ter nextStep com o registro completo.'
    Assert-True -Condition ($pbN3.ExitCode -eq 0 -and $pbN3.Diagnostic.status -eq 'compilou limpo') -Message ("PB3 deveria compilar limpo apos o registro; exit {0}, status '{1}'." -f $pbN3.ExitCode, $pbN3.Diagnostic.status)
    Assert-True -Condition (@($pbN3Classification.expected).Count -eq 3 -and -not $pbN3Classification.shouldDowngrade -and [int]$pbN3Classification.legacyMatchCount -eq 0) -Message 'PB3 deveria ter 3 eventos esperados, sem rebaixar e sem legacyMatchCount.'

    # PB4 (negativo): depois do registro, invalidos 1 e nome diferente na familia C -> pendente.
    $pbN4 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'pb-negative') -StdErrLines @() -ContextLines (New-PostBuildContextLines -Events @($pbA2, $pbB3, $pbC3)) -ExtraWrapperParams $pbWrapperParams
    $artifactDirectories.Add([string]$pbN4.Diagnostic.artifacts.MsBuildFilePath)
    $pbN4Classification = $pbN4.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition ($pbN4.Diagnostic.status -eq 'operacao concluida, pendente de confirmacao funcional') -Message ("PB4 deveria ficar pendente; recebeu '{0}'." -f $pbN4.Diagnostic.status)
    Assert-True -Condition ([string]$pbN4Classification.nextStep -match 'evento nao registrado' -and [string]$pbN4Classification.nextStep -match 'auditoria de setup') -Message ("PB4 nextStep deveria indicar evento nao registrado e a auditoria de setup; recebeu '{0}'." -f $pbN4Classification.nextStep)
    Assert-True -Condition (@($pbN4Classification.unexpected).Count -eq 2) -Message ("PB4 deveria ter 2 eventos inesperados (invalidos 1 e nome C); atual={0}." -f @($pbN4Classification.unexpected).Count)

    # Veredito de base sobre a saida REAL do BuildAll: as causas da pendencia (pendingCauses) que o build publica
    # precisam continuar sendo lidas por Get-GeneXusPostBuildBaseVerdict (auditoria pos-build/base e Register);
    # se o build deixar de publicar a causa certa, este bloco falha em vez de o impasse voltar em silencio.
    Assert-True -Condition ((@($pbN2.Diagnostic.pendingCauses) -join ',') -eq 'postBuildEvent') -Message ("PB2 pendingCauses deveria ser so postBuildEvent; recebeu '{0}'." -f (@($pbN2.Diagnostic.pendingCauses) -join ', '))
    Assert-True -Condition ((@($pbN4.Diagnostic.pendingCauses) -join ',') -eq 'postBuildEvent') -Message ("PB4 pendingCauses deveria ser so postBuildEvent; recebeu '{0}'." -f (@($pbN4.Diagnostic.pendingCauses) -join ', '))
    Assert-True -Condition (@($pbN3.Diagnostic.pendingCauses).Count -eq 0) -Message ("PB3 compilou limpo e nao deveria ter pendingCauses; recebeu '{0}'." -f (@($pbN3.Diagnostic.pendingCauses) -join ', '))
    . (Join-Path $PSScriptRoot 'GeneXusMsBuildPostBuildEventsSupport.ps1')
    $pbVerdictCases = @(
        @{ Name = 'PB2 (environment sem registro, evento a registrar)'; Diagnostic = $pbN2.Diagnostic; ExpectOk = $true }
        @{ Name = 'PB3 (compilou limpo apos o registro)';                Diagnostic = $pbN3.Diagnostic; ExpectOk = $true }
        @{ Name = 'PB4 (environment registrado, evento novo)';           Diagnostic = $pbN4.Diagnostic; ExpectOk = $true }
        @{ Name = 'PB1 (registro nao consultado)';                       Diagnostic = $pbN1.Diagnostic; ExpectOk = $false }
    )
    foreach ($pbVerdictCase in $pbVerdictCases) {
        $pbVerdict = Get-GeneXusPostBuildBaseVerdict -Facts (Get-GeneXusPostBuildBaseFacts -BuildJson $pbVerdictCase.Diagnostic)
        Assert-True -Condition ([bool]$pbVerdict.ok -eq $pbVerdictCase.ExpectOk) -Message ("Veredito de base sobre a saida real do BuildAll, {0}: esperado ok={1}; obtido ok={2} ({3})." -f $pbVerdictCase.Name, $pbVerdictCase.ExpectOk, $pbVerdict.ok, $pbVerdict.reason)
    }

    # Copia do diagnostico no Temp\ da pasta paralela (onde a auditoria de setup procura o build mais recente):
    # com -ParallelKbRoot o wrapper grava a copia e cita o caminho; sem ele, nao grava nem cita.
    $pbCopyRoot = Join-Path (Join-Path $pbParallelRoot 'Temp') 'xpz-msbuild-build'
    foreach ($pbCopyCase in @(@{ Name = 'PB2'; Diagnostic = $pbN2.Diagnostic }, @{ Name = 'PB4'; Diagnostic = $pbN4.Diagnostic })) {
        $pbCopyPath = [string]$pbCopyCase.Diagnostic.artifacts.ParallelKbDiagnosticCopyPath
        Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($pbCopyPath)) -Message ("{0} deveria citar artifacts.ParallelKbDiagnosticCopyPath com -ParallelKbRoot." -f $pbCopyCase.Name)
        Assert-True -Condition ((Split-Path -Parent $pbCopyPath) -eq $pbCopyRoot -and (Split-Path -Leaf $pbCopyPath) -match '^buildall-\d{8}-\d{6}-[0-9a-f]{8}\.json$') -Message ("{0}: copia fora de <ParallelKbRoot>\Temp\xpz-msbuild-build\buildall-*.json: '{1}'." -f $pbCopyCase.Name, $pbCopyPath)
        Assert-True -Condition (Test-Path -LiteralPath $pbCopyPath -PathType Leaf) -Message ("{0}: copia do diagnostico nao gravada em '{1}'." -f $pbCopyCase.Name, $pbCopyPath)
        $pbCopyDoc = Get-Content -LiteralPath $pbCopyPath -Raw | ConvertFrom-Json
        Assert-True -Condition ($pbCopyDoc.status -eq $pbCopyCase.Diagnostic.status -and [string]$pbCopyDoc.observedContext.ActiveEnvironment -eq 'TestEnvironment' -and [string]$pbCopyDoc.artifacts.ParallelKbDiagnosticCopyPath -eq $pbCopyPath) -Message ("{0}: a copia deveria ser o mesmo diagnostico emitido (status, ActiveEnvironment e o proprio caminho)." -f $pbCopyCase.Name)
        $pbCopyBytes = [System.IO.File]::ReadAllBytes($pbCopyPath)
        Assert-True -Condition (-not ($pbCopyBytes.Length -ge 3 -and $pbCopyBytes[0] -eq 0xEF -and $pbCopyBytes[1] -eq 0xBB -and $pbCopyBytes[2] -eq 0xBF)) -Message ("{0}: a copia nao deveria ter BOM." -f $pbCopyCase.Name)
    }
    Assert-True -Condition ($null -eq $pbN1.Diagnostic.artifacts.PSObject.Properties['ParallelKbDiagnosticCopyPath']) -Message 'PB1 (sem -ParallelKbRoot) nao deveria citar nem gravar copia do diagnostico.'

    function New-ScriptsRootWithoutSignals {
        # Copia de scripts/ sem Read-MsBuildImportSignals.ps1: a leitura dos sinais de erro falha sem parametro de teste no motor.
        $copyRoot = Join-Path $testRoot 'copia\scripts'
        [System.IO.Directory]::CreateDirectory($copyRoot) | Out-Null
        Get-ChildItem -LiteralPath $PSScriptRoot -File |
            Where-Object { $_.Extension -in @('.ps1', '.psm1', '.json', '.py') -and $_.Name -notlike '*SelfTest.ps1' -and $_.Name -ne 'Read-MsBuildImportSignals.ps1' } |
            Copy-Item -Destination $copyRoot
        return $copyRoot
    }

    function New-ScriptsRootWithVanishingLog {
        # Copia de scripts/ em que o wrapper apaga um log do MSBuild logo depois de le-lo: o leitor de sinais existe e
        # responde "zero erros" para o arquivo ausente. A troca exige ocorrencia unica, para nao virar teste vazio.
        param([string]$LogVariable)

        $copyRoot = Join-Path $testRoot 'copia-log\scripts'
        [System.IO.Directory]::CreateDirectory($copyRoot) | Out-Null
        Get-ChildItem -LiteralPath $PSScriptRoot -File |
            Where-Object { $_.Extension -in @('.ps1', '.psm1', '.json', '.py') -and $_.Name -notlike '*SelfTest.ps1' } |
            Copy-Item -Destination $copyRoot
        $wrapperCopy = Join-Path $copyRoot 'Invoke-GeneXusKbBuildAll.ps1'
        $anchor = '    $stdErrText = Read-TextFileSafe -PathValue $stdErrPath'
        $wrapperText = [System.IO.File]::ReadAllText($wrapperCopy)
        Assert-True -Condition (([regex]::Matches($wrapperText, [regex]::Escape($anchor))).Count -eq 1) -Message 'A ancora da leitura do stderr deveria aparecer uma vez no wrapper.'
        $wrapperText = $wrapperText.Replace($anchor, ($anchor + "`n    Remove-Item -LiteralPath `$$LogVariable -Force"))
        [System.IO.File]::WriteAllText($wrapperCopy, $wrapperText, (New-Object System.Text.UTF8Encoding($false)))
        return $copyRoot
    }

    function Assert-RegisterRefuses {
        param([string]$Name, [string]$ResultJson, [string]$ParallelRoot, [string]$Match)

        $refusal = $null
        try {
            & (Join-Path $PSScriptRoot 'Register-GeneXusKbPostBuildEvents.ps1') -BuildResultJsonPath $ResultJson `
                -EnvironmentName 'TestEnvironment' -KbParallelRoot $ParallelRoot -ConfirmRegistration -AsJson | Out-Null
        }
        catch { $refusal = $_.Exception.Message }
        Assert-True -Condition ($null -ne $refusal -and $refusal -match 'BLOCK' -and $refusal -match $Match) -Message ("{0}: o registro deveria recusar com BLOCK citando {1}; obtido '{2}'." -f $Name, $Match, $refusal)
    }

    # --- Linha por arquivo do contorno do compressor dentro do bloco de eventos pos-build (SP1-SP5) ---
    $spPending = 'operacao concluida, pendente de confirmacao funcional'
    $spForeign = 'call c:\scripts\evento-estranho.bat'
    $spRun = {
        param([string]$Name, [hashtable]$LineParams = @{}, [bool]$Registered = $true)

        $root = Join-Path $testRoot $Name
        $kb = Join-Path $root 'Kb'
        [System.IO.Directory]::CreateDirectory($kb) | Out-Null
        $web = New-StaticCompressorWebDir -KbDirectory $kb -JsFileNames @('arquivo-generico.js', 'outro-generico.js')
        # Registro de todas as linhas do contorno, menos as por arquivo, que nao sao evento a registrar.
        $registeredLines = @(
            'PostBuild-Gx: app_offline.htm removido - site religado.'
            ('Fix-GxNegativeDomainKeys: raiz = {0}' -f $web)
            $pbA1
            ('Verify-GxJs: raiz         = {0}  (via argumento)' -f $web)
            $pbB1
        )
        $parallel = Join-Path $root 'parallel'
        [System.IO.Directory]::CreateDirectory($parallel) | Out-Null
        $metadata = @(
            '---'
            'deployment_environment_name: TestEnvironment'
            'deployment_hosting_kind: dotnet-core-self-host'
            'kb_environment_count: 1'
            'kb_environment_names: TestEnvironment'
            "kb_environment_web_dirs: TestEnvironment=$web"
        )
        if ($Registered) {
            $metadata += ('kb_environment_post_build_event_hashes: TestEnvironment={0}' -f (@($registeredLines | ForEach-Object { Get-GeneXusPostBuildEventFamilyHash -Line $_ }) -join ','))
        }
        $metadata += @('---', '')
        [System.IO.File]::WriteAllText((Join-Path $parallel 'kb-source-metadata.md'), ($metadata -join "`n"), [System.Text.UTF8Encoding]::new($false))
        $run = Invoke-BuildAllScenario -ScenarioRoot $root -StdErrLines @() -ExtraWrapperParams @{ ParallelKbRoot = $parallel } -ContextLines (
            New-StaticCompressorContextLines -WebDir $web -SyntaxFiles @('arquivo-generico.js', 'outro-generico.js') -PostBuildBlock @LineParams)
        $artifactDirectories.Add([string]$run.Diagnostic.artifacts.MsBuildFilePath)
        return $run
    }

    # SP1: caso reconhecido, resto registrado -> causa unica staticCompressor, sem pedir registro.
    $sp1 = & $spRun 'sp1-recognized'
    $sp1Class = $sp1.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition ($sp1.Diagnostic.staticCompressorKnownCase.recognized -eq $true) -Message ("SP1 deveria reconhecer o caso; reason={0}" -f $sp1.Diagnostic.staticCompressorKnownCase.reason)
    Assert-True -Condition ($sp1.ExitCode -eq 0 -and $sp1.Diagnostic.status -eq $spPending -and (@($sp1.Diagnostic.pendingCauses) -join ',') -eq 'staticCompressor') -Message ("SP1 deveria ficar pendente so por staticCompressor; exit {0}, causas '{1}'." -f $sp1.ExitCode, (@($sp1.Diagnostic.pendingCauses) -join ','))
    Assert-True -Condition (@($sp1Class.explainedByKnownCase).Count -eq 2 -and @($sp1Class.unconfirmedCompressorLines).Count -eq 0 -and @($sp1Class.unexpected).Count -eq 0 -and $null -eq $sp1Class.nextStep) -Message ("SP1 deveria explicar as 2 linhas, sem inesperado nem nextStep; inesperados: {0}" -f (@($sp1Class.unexpected) -join ' / '))
    Assert-True -Condition (@($sp1.Diagnostic.warnings | Where-Object { [string]$_ -match '-> 1 chave\(s\)' }).Count -eq 0) -Message 'SP1 nao deveria avisar sobre as linhas explicadas.'

    # SP2: evento estranho junto do caso reconhecido continua rebaixando e pedindo a auditoria.
    $sp2 = & $spRun 'sp2-foreign' @{ ExtraStdoutLines = @($spForeign) }
    $sp2Class = $sp2.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition ($sp2.Diagnostic.staticCompressorKnownCase.recognized -eq $true -and ((@($sp2.Diagnostic.pendingCauses) | Sort-Object) -join ',') -eq 'postBuildEvent,staticCompressor') -Message ("SP2 deveria ter as causas staticCompressor e postBuildEvent; recebeu '{0}'." -f (@($sp2.Diagnostic.pendingCauses) -join ','))
    Assert-True -Condition (@($sp2Class.unexpected).Count -eq 1 -and [string]$sp2Class.unexpected[0] -eq $spForeign -and [string]$sp2Class.nextStep -match 'auditoria de setup') -Message 'SP2 deveria apontar so o evento estranho e ter nextStep.'
    Assert-True -Condition ([string]$sp2.Diagnostic.summary -match 'chave negativa' -and [string]$sp2.Diagnostic.summary -match 'evento pos-build nao registrado') -Message ("SP2 o summary deveria citar os dois motivos; recebeu '{0}'." -f $sp2.Diagnostic.summary)

    # SP3: outro erro no build -> recusa e exit 48; os eventos continuam classificados.
    $sp3 = & $spRun 'sp3-refused' @{ ExtraStdoutLines = @($spForeign); ExtraAfterSyntaxLines = @('C:\exemplo\Foo.csproj(10,5): error : falha real.') }
    $sp3Class = $sp3.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition ($sp3.ExitCode -eq 48 -and $sp3.Diagnostic.msBuildCategoryBBlocked -eq $true -and [string]$sp3.Diagnostic.status -ne $spPending) -Message ("SP3 deveria manter exit 48 e Categoria B; recebeu {0}, '{1}'." -f $sp3.ExitCode, $sp3.Diagnostic.status)
    Assert-True -Condition (@($sp3Class.unexpected).Count -eq 1 -and @($sp3Class.unconfirmedCompressorLines).Count -eq 2 -and @($sp3Class.explainedByKnownCase).Count -eq 0) -Message 'SP3 deveria classificar o evento estranho e deixar as 2 linhas do contorno nao confirmadas.'

    # SP4: exit 0, sem erro contado (o reconhecedor nao roda), com linha do contorno -> pendente com causa propria, sem pedir registro.
    $sp4 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'sp4-unconfirmed') -StdErrLines @() -ExtraWrapperParams $pbWrapperParams -ContextLines (New-PostBuildContextLines -Events @($pbA2, '    arquivo-generico.js -> 1 chave(s)', $pbB2, $pbC2))
    $artifactDirectories.Add([string]$sp4.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($sp4.ExitCode -eq 0 -and $sp4.Diagnostic.status -eq $spPending -and (@($sp4.Diagnostic.pendingCauses) -join ',') -eq 'staticCompressorUnconfirmed') -Message ("SP4 deveria ficar pendente so por staticCompressorUnconfirmed; recebeu '{0}', '{1}'." -f $sp4.Diagnostic.status, (@($sp4.Diagnostic.pendingCauses) -join ','))
    Assert-True -Condition ($null -eq $sp4.Diagnostic.stdoutSignals.postBuildEventClassification.nextStep -and [string]$sp4.Diagnostic.summary -match 'contorno do compressor') -Message 'SP4 nao deveria ter nextStep e o summary deveria citar o contorno.'

    # SP5: environment sem registro e linhas do contorno explicadas: pede registro pelos outros eventos, nunca por elas.
    $sp5 = & $spRun 'sp5-no-entry' @{} $false
    $sp5Class = $sp5.Diagnostic.stdoutSignals.postBuildEventClassification
    Assert-True -Condition (@($sp5Class.explainedByKnownCase).Count -eq 2 -and @($sp5Class.unknownFallback | Where-Object { [string]$_ -match '-> \d+ chave\(s\)' }).Count -eq 0 -and [string]$sp5Class.nextStep -match 'sem registro') -Message 'SP5 deveria pedir registro so pelos demais eventos.'

    # --- Falha na leitura dos sinais de erro: nunca vira "compilou limpo" nem base do registro (FS1-FS3) ---
    $fsScripts = New-ScriptsRootWithoutSignals
    $fs1 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'fs1-clean') -StdErrLines @() -ScriptsRoot $fsScripts
    $artifactDirectories.Add([string]$fs1.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($fs1.ExitCode -eq 0 -and $fs1.Diagnostic.status -eq $spPending -and (@($fs1.Diagnostic.pendingCauses) -join ',') -eq 'errorSignalsUnavailable') -Message ("FS1 build limpo sem leitura de sinais deveria ficar pendente; recebeu '{0}', '{1}'." -f $fs1.Diagnostic.status, (@($fs1.Diagnostic.pendingCauses) -join ','))
    $fs2 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'fs2-event') -StdErrLines @() -ScriptsRoot $fsScripts -ExtraWrapperParams $pbWrapperParams -ContextLines (New-PostBuildContextLines -Events @($pbA2, $pbB3, $pbC2))
    $artifactDirectories.Add([string]$fs2.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition (((@($fs2.Diagnostic.pendingCauses) | Sort-Object) -join ',') -eq 'errorSignalsUnavailable,postBuildEvent') -Message ("FS2 deveria acumular as duas causas; recebeu '{0}'." -f (@($fs2.Diagnostic.pendingCauses) -join ','))
    Assert-RegisterRefuses -Name 'FS2' -ResultJson (Join-Path $testRoot 'fs2-event\result.json') -ParallelRoot $pbParallelRoot -Match 'errorSignalsUnavailable'
    # FS3: leitor presente, mas o stderr.log sumiu: "zero erros" do leitor nao vale.
    $fs3 = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot 'fs3-missing-log') -StdErrLines @() -ScriptsRoot (New-ScriptsRootWithVanishingLog -LogVariable 'stdErrPath')
    $artifactDirectories.Add([string]$fs3.Diagnostic.artifacts.MsBuildFilePath)
    Assert-True -Condition ($fs3.ExitCode -eq 0 -and $fs3.Diagnostic.status -eq $spPending -and (@($fs3.Diagnostic.pendingCauses) -join ',') -eq 'errorSignalsUnavailable') -Message ("FS3 log ausente deveria deixar o build pendente; recebeu '{0}', '{1}'." -f $fs3.Diagnostic.status, (@($fs3.Diagnostic.pendingCauses) -join ','))

    # Raiz paralela invalida (inexistente, arquivo, sob Program Files (x86)): exit 46 com causeId,
    # antes do gate de metadado, sem criar a raiz.
    $irMissing = Join-Path $testRoot 'raiz-paralela-inexistente'
    $irFile = Join-Path $testRoot 'raiz-paralela-arquivo.txt'
    [System.IO.File]::WriteAllText($irFile, 'x', [System.Text.UTF8Encoding]::new($false))
    $irCases = @(
        @{ Name = 'inexistente'; Root = $irMissing },
        @{ Name = 'arquivo'; Root = $irFile }
    )
    $irProgramFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    if (-not [string]::IsNullOrWhiteSpace($irProgramFilesX86) -and (Test-Path -LiteralPath $irProgramFilesX86 -PathType Container)) {
        $irCases += @{ Name = 'program-files-x86'; Root = $irProgramFilesX86 }
    }
    foreach ($irCase in $irCases) {
        $irRun = Invoke-BuildAllScenario -ScenarioRoot (Join-Path $testRoot ('root-invalid-' + $irCase.Name)) -StdErrLines @() -ExtraWrapperParams @{ ParallelKbRoot = $irCase.Root }
        Assert-True -Condition ($irRun.ExitCode -eq 46) -Message ("[raiz {0}] deveria dar exit 46; recebeu {1}." -f $irCase.Name, $irRun.ExitCode)
        Assert-True -Condition ($irRun.Diagnostic.causeId -eq 'parallel-kb-root-invalid') -Message ("[raiz {0}] causeId deveria ser parallel-kb-root-invalid; recebeu '{1}'." -f $irCase.Name, $irRun.Diagnostic.causeId)
    }
    Assert-True -Condition (-not (Test-Path -LiteralPath $irMissing)) -Message '[raiz inexistente] nao deve criar a raiz paralela.'

    # --- Molde Start-KbBuildAll com motor falso: repasse, omissoes e codigo de saida (SB1-SB8) ---
    $sbEchoRoot = New-FakeEngineRoot -Root (Join-Path $testRoot 'motor-eco') -Body @'
$echo = [ordered]@{}
foreach ($key in $PSBoundParameters.Keys) {
    $value = $PSBoundParameters[$key]
    $echo[$key] = if ($value -is [switch]) { 'switch:' + $value.IsPresent } else { $value }
}
$echo | ConvertTo-Json
'@
    $sbExitRoot = New-FakeEngineRoot -Root (Join-Path $testRoot 'motor-saida') -Body "'{}'`nexit `$TimeoutSeconds`n"
    $sbThrowRoot = New-FakeEngineRoot -Root (Join-Path $testRoot 'motor-throw') -Body "`$global:LASTEXITCODE = 0`nthrow 'falha simulada do motor'`n"
    $sbParallel = Join-Path $testRoot 'sb parallel'
    $sbBase = @('-KbPath', 'C:\kb ficticia', '-ParallelKbRoot', $sbParallel)
    $sbSwitches = @('AllowReorg', 'ConfirmReorg', 'AllowWideRebuild', 'ConfirmWideRebuild', 'AllowCostlyBuildOptions', 'ConfirmCostlyBuildOptions', 'StartWatcher', 'VerboseLog', 'PostImportDeployValidation', 'SkipDeployBinCheck', 'StrictDeployBinCheck')

    function Assert-StartMoldeEcho {
        param([string]$Name, [string[]]$Arguments, [System.Collections.IDictionary]$Expected)

        $run = Invoke-StartMolde -Arguments $Arguments -SharedSkillsRoot $sbEchoRoot
        Assert-True -Condition ($run.ExitCode -eq 0) -Message ("{0}: motor sem exit deveria sair 0; recebeu {1}, stderr '{2}'." -f $Name, $run.ExitCode, $run.StdErr)
        $echo = $run.StdOut | ConvertFrom-Json -AsHashtable
        $actualKeys = @($echo.Keys | Sort-Object) -join ','
        $expectedKeys = @($Expected.Keys | Sort-Object) -join ','
        Assert-True -Condition ($actualKeys -ceq $expectedKeys) -Message ("{0}: chaves repassadas '{1}'; esperado '{2}'." -f $Name, $actualKeys, $expectedKeys)
        foreach ($key in $Expected.Keys) {
            Assert-True -Condition ([string]$echo[$key] -clike [string]$Expected[$key]) -Message ("{0}: -{1} chegou como '{2}'; esperado '{3}'." -f $Name, $key, $echo[$key], $Expected[$key])
        }
        return $echo
    }

    # SB1: so o minimo -> defaults do motor e caminhos resolvidos; texto opcional e switches ausentes.
    $sbDefaults = [ordered]@{
        KbPath = 'C:\kb ficticia'; ParallelKbRoot = $sbParallel
        WorkingDirectory = (Join-Path $sbParallel 'Temp\xpz-build-*'); LogPath = (Join-Path $sbParallel 'Temp\xpz-build-*\build-all.log')
        ForceRebuild = 'false'; CompileMains = 'false'; DetailedNavigation = 'false'; FailIfReorg = 'true'; DoNotExecuteReorg = 'false'
        TimeoutSeconds = 0; WatcherIntervalSeconds = 5; WatcherSilenceThresholdSeconds = 120
    }
    $sb1 = Assert-StartMoldeEcho -Name 'SB1' -Arguments $sbBase -Expected $sbDefaults
    Assert-True -Condition ([string]$sb1['LogPath'] -ceq (Join-Path ([string]$sb1['WorkingDirectory']) 'build-all.log')) -Message 'SB1: LogPath deveria ficar dentro do WorkingDirectory da rodada.'

    # SB2: -X:$false nao vira presenca no motor.
    $null = Assert-StartMoldeEcho -Name 'SB2' -Arguments ($sbBase + @($sbSwitches | ForEach-Object { "-${_}:`$false" })) -Expected $sbDefaults

    # SB3 e SB4: todos os parametros com valor proprio; os textos true/false aparecem trocados entre os dois casos.
    $sbTexts = [ordered]@{
        KbPath = 'C:\kb ficticia'; ParallelKbRoot = $sbParallel; WorkingDirectory = 'C:\sb\trabalho'; LogPath = 'C:\sb\resultado.json'
        EnvironmentName = 'Env SB'; KbMetadataPath = 'C:\sb\meta.md'; GeneXusDir = 'C:\sb\gx'; MsBuildPath = 'C:\sb\msbuild.exe'
        VersionName = 'Versao SB'; Configuration = 'Performance Test'; MonitorLogPath = 'C:\sb\monitor.log'
        TimeoutSeconds = 77; WatcherIntervalSeconds = 9; WatcherSilenceThresholdSeconds = 45
    }
    $sbFlags = @('ForceRebuild', 'CompileMains', 'DetailedNavigation', 'FailIfReorg', 'DoNotExecuteReorg')
    foreach ($sbCase in @(
            @{ Name = 'SB3'; Values = @('true', 'true', 'false', 'false', 'true'); Parity = 0 }
            @{ Name = 'SB4'; Values = @('false', 'false', 'true', 'true', 'false'); Parity = 1 })) {
        $sbExpected = [ordered]@{}
        $sbArguments = [System.Collections.Generic.List[string]]::new()
        foreach ($key in $sbTexts.Keys) { $sbExpected[$key] = $sbTexts[$key]; $sbArguments.AddRange([string[]]@("-$key", [string]$sbTexts[$key])) }
        for ($i = 0; $i -lt $sbFlags.Count; $i++) { $sbExpected[$sbFlags[$i]] = $sbCase.Values[$i]; $sbArguments.AddRange([string[]]@("-$($sbFlags[$i])", $sbCase.Values[$i])) }
        # Switches alternados: cada um aparece ligado em um caso e ausente no outro.
        for ($i = 0; $i -lt $sbSwitches.Count; $i++) {
            if ($i % 2 -eq $sbCase.Parity) { $sbExpected[$sbSwitches[$i]] = 'switch:True'; $sbArguments.Add("-$($sbSwitches[$i])") }
        }
        $null = Assert-StartMoldeEcho -Name $sbCase.Name -Arguments $sbArguments.ToArray() -Expected $sbExpected
    }

    # SB5: qualquer codigo do motor chega intacto ao processo.
    foreach ($code in @(0, 13, 45, 46, 47, 48, 49, 50, 90)) {
        $sb5 = Invoke-StartMolde -Arguments ($sbBase + @('-TimeoutSeconds', [string]$code)) -SharedSkillsRoot $sbExitRoot
        Assert-True -Condition ($sb5.ExitCode -eq $code -and $sb5.StdOut.Trim() -ceq '{}') -Message ("SB5: motor saiu {0}; molde devolveu {1}, stdout '{2}'." -f $code, $sb5.ExitCode, $sb5.StdOut)
    }

    # SB6: excecao com LASTEXITCODE 0 deixado antes nao vira sucesso.
    $sb6 = Invoke-StartMolde -Arguments $sbBase -SharedSkillsRoot $sbThrowRoot
    Assert-True -Condition ($sb6.ExitCode -eq 1 -and $sb6.StdOut -eq '' -and $sb6.StdErr -match 'falha simulada do motor') -Message ("SB6: esperado exit 1, stdout vazio e motivo no stderr; recebeu {0}, '{1}', '{2}'." -f $sb6.ExitCode, $sb6.StdOut, $sb6.StdErr)

    # SB7: recusa na leitura dos parametros do molde, antes do motor: exit diferente de zero e sem JSON.
    foreach ($sbInvalid in @(@('-WatcherIntervalSeconds', '0'), @('-SelfTestForceOuterRecovery'))) {
        $sb7 = Invoke-StartMolde -Arguments ($sbBase + $sbInvalid) -SharedSkillsRoot $sbEchoRoot
        Assert-True -Condition ($sb7.ExitCode -ne 0 -and $sb7.StdOut -notmatch '\{' -and $sb7.StdErr -match $sbInvalid[0].TrimStart('-')) -Message ("SB7 {0}: deveria ser recusado pelo molde citando o parametro; exit {1}, stdout '{2}', stderr '{3}'." -f $sbInvalid[0], $sb7.ExitCode, $sb7.StdOut, $sb7.StdErr)
    }

    # SB8: motor ausente na base compartilhada -> exit 1, sem JSON, com o caminho a corrigir e sem criar pasta de rodada.
    $sb8Parallel = Join-Path $testRoot 'sb8 parallel'
    $sb8 = Invoke-StartMolde -Arguments @('-KbPath', 'C:\kb ficticia', '-ParallelKbRoot', $sb8Parallel) -SharedSkillsRoot (Join-Path $testRoot 'motor-ausente')
    Assert-True -Condition ($sb8.ExitCode -eq 1 -and $sb8.StdOut -eq '' -and $sb8.StdErr -match 'Motor de build nao encontrado' -and $sb8.StdErr -match 'motor-ausente') -Message ("SB8: esperado exit 1, stdout vazio e motor ausente no stderr; recebeu {0}, '{1}', '{2}'." -f $sb8.ExitCode, $sb8.StdOut, $sb8.StdErr)
    Assert-True -Condition (-not (Test-Path -LiteralPath $sb8Parallel)) -Message 'SB8: nenhuma pasta deveria ser criada sem motor.'

    # --- Molde Start-KbBuildAll com motor real e MSBuild falso (SC1-SC5) ---
    # SC1: caminhos locais padrao, com espaco no caminho e -Configuration de duas palavras.
    $sc1Root = Join-Path $testRoot 'sc1 com espaco'
    $sc1Args = New-StartMoldeFixture -Root $sc1Root
    foreach ($sc1Extra in @(@(), @('-Configuration', 'Performance Test'))) {
        $sc1 = Invoke-StartMolde -Arguments ($sc1Args + $sc1Extra)
        $sc1Runs = @(Get-ChildItem -LiteralPath (Join-Path $sc1Root 'parallel\Temp') -Directory -Filter 'xpz-build-*')
        Assert-True -Condition ($sc1Runs.Count -eq 1) -Message ("SC1: esperada 1 pasta de rodada; ha {0}. stderr '{1}'." -f $sc1Runs.Count, $sc1.StdErr)
        $sc1Json = Assert-StartMoldeResult -Name 'SC1' -Run $sc1 -LogPath (Join-Path $sc1Runs[0].FullName 'build-all.log') -ExitCode 0
        Assert-True -Condition ($sc1Json.status -eq 'compilou limpo') -Message ("SC1: status '{0}'." -f $sc1Json.status)
        $sc1Expected = if ($sc1Extra.Count -gt 0) { $sc1Extra[1] } else { '' }
        Assert-True -Condition ([string]$sc1Json.requestedContext.Configuration -ceq $sc1Expected) -Message ("SC1: Configuration '{0}'; esperado '{1}'." -f $sc1Json.requestedContext.Configuration, $sc1Expected)
        Remove-Item -LiteralPath $sc1Runs[0].FullName -Recurse -Force
    }

    # SC2: monitor ausente na base compartilhada -> aviso e build prossegue, sem abrir janela.
    $sc2Shared = Join-Path $testRoot 'copia-sem-monitor'
    [System.IO.Directory]::CreateDirectory((Join-Path $sc2Shared 'scripts')) | Out-Null
    Get-ChildItem -LiteralPath $PSScriptRoot -File |
        Where-Object { $_.Extension -in @('.ps1', '.psm1', '.json', '.py') -and $_.Name -notlike '*SelfTest.ps1' -and $_.Name -ne 'Watch-GeneXusMsBuildLog.ps1' } |
        Copy-Item -Destination (Join-Path $sc2Shared 'scripts')
    $sc2Root = Join-Path $testRoot 'sc2'
    $sc2Log = Join-Path $sc2Root 'result.json'
    $sc2 = Invoke-StartMolde -SharedSkillsRoot $sc2Shared -Arguments ((New-StartMoldeFixture -Root $sc2Root) + @('-LogPath', $sc2Log, '-StartWatcher', '-MonitorLogPath', (Join-Path $sc2Root 'monitor.log')))
    $sc2Json = Assert-StartMoldeResult -Name 'SC2' -Run $sc2 -LogPath $sc2Log -ExitCode 0
    Assert-True -Condition ($sc2Json.watcherContext.watcherLaunched -eq $false -and $sc2Json.watcherContext.watcherLaunchError -eq 'script nao localizado') -Message ("SC2: monitor deveria constar como nao localizado; recebeu '{0}'." -f $sc2Json.watcherContext.watcherLaunchError)
    Assert-True -Condition (@($sc2Json.warnings | Where-Object { [string]$_ -match 'Watcher nao iniciado' }).Count -eq 1 -and (Test-Path -LiteralPath (Join-Path $sc2Root 'msbuild-rodou.txt'))) -Message 'SC2: deveria avisar e ainda assim rodar o MSBuild.'

    # SC3: reorg autorizada e confirmada por parametro prevalece sobre -DoNotExecuteReorg true.
    $sc3Root = Join-Path $testRoot 'sc3'
    $sc3Log = Join-Path $sc3Root 'result.json'
    $sc3 = Invoke-StartMolde -Arguments ((New-StartMoldeFixture -Root $sc3Root) + @('-LogPath', $sc3Log, '-AllowReorg', '-ConfirmReorg', '-DoNotExecuteReorg', 'true'))
    $sc3Json = Assert-StartMoldeResult -Name 'SC3' -Run $sc3 -LogPath $sc3Log -ExitCode 0
    Assert-True -Condition ($sc3Json.requestedContext.EffectiveFailIfReorg -eq 'false' -and $sc3Json.requestedContext.EffectiveDoNotExecuteReorg -eq 'false') -Message 'SC3: FailIfReorg e DoNotExecuteReorg efetivos deveriam ser false.'

    # SC4: reorg sem confirmacao em processo sem terminal -> exit 90 antes do MSBuild. O stdout traz o aviso
    # do motor antes do JSON, por isso so o log e lido.
    $sc4Root = Join-Path $testRoot 'sc4'
    $sc4Log = Join-Path $sc4Root 'result.json'
    $sc4 = Invoke-StartMolde -Arguments ((New-StartMoldeFixture -Root $sc4Root) + @('-LogPath', $sc4Log, '-AllowReorg'))
    $sc4Json = [System.IO.File]::ReadAllText($sc4Log) | ConvertFrom-Json -Depth 16
    Assert-True -Condition ($sc4.ExitCode -eq 90 -and $sc4Json.exitCode -eq 90 -and $sc4Json.requestedContext.ConfirmReorgMode -eq 'interactive' -and (@($sc4Json.blockingReasons) -join ' ') -match 'NonInteractive') -Message ("SC4: esperado exit 90 por falta de terminal; recebeu {0}, motivos '{1}'." -f $sc4.ExitCode, (@($sc4Json.blockingReasons) -join ' / '))
    Assert-True -Condition (-not (Test-Path -LiteralPath (Join-Path $sc4Root 'msbuild-rodou.txt'))) -Message 'SC4: o MSBuild nao poderia ter rodado.'

    # SC5: gate de publicacao com destino desatualizado, nao mapeado e pulado.
    $sc5Root = Join-Path $testRoot 'sc5'
    $sc5Web = Join-Path $sc5Root 'Kb\TestEnvironment\web'
    [System.IO.Directory]::CreateDirectory((Join-Path $sc5Web 'bin')) | Out-Null
    $sc5Dll = Join-Path $sc5Web 'bin\minhaapp.dll'
    [System.IO.File]::WriteAllText($sc5Dll, 'x')
    [System.IO.File]::SetLastWriteTime($sc5Dll, (Get-Date).AddDays(-1))
    foreach ($sc5Case in @(
            @{ Name = 'SC5 stale'; Web = $sc5Web; Flags = @('-PostImportDeployValidation'); Exit = 49; Freshness = 'stale'; Reason = 'deploy-bin-desatualizado' }
            @{ Name = 'SC5 strict'; Web = $sc5Web; Flags = @('-StrictDeployBinCheck'); Exit = 49; Freshness = 'stale'; Reason = 'deploy-bin-desatualizado' }
            @{ Name = 'SC5 unknown'; Web = ''; Flags = @('-PostImportDeployValidation'); Exit = 49; Freshness = 'unknown'; Reason = 'deploy-bin-cheque-inconclusivo' }
            @{ Name = 'SC5 skip'; Web = $sc5Web; Flags = @('-PostImportDeployValidation', '-SkipDeployBinCheck'); Exit = 0; Freshness = 'skipped'; Reason = '' })) {
        $sc5Log = Join-Path $sc5Root (($sc5Case.Name -replace ' ', '-') + '.json')
        $sc5 = Invoke-StartMolde -Arguments ((New-StartMoldeFixture -Root $sc5Root -WebDirectory $sc5Case.Web -HostingKind 'dotnet-framework-iis') + @('-LogPath', $sc5Log) + $sc5Case.Flags)
        $sc5Json = Assert-StartMoldeResult -Name $sc5Case.Name -Run $sc5 -LogPath $sc5Log -ExitCode $sc5Case.Exit
        $sc5Gate = $sc5Case.Exit -eq 49
        Assert-True -Condition ($sc5Json.deployBinFreshness -eq $sc5Case.Freshness -and $sc5Json.deployBinCheck.gateEnabled -eq $sc5Gate -and $sc5Json.deployBinCheck.shouldRun -eq $sc5Gate) -Message ("{0}: freshness '{1}', gateEnabled {2}, shouldRun {3}." -f $sc5Case.Name, $sc5Json.deployBinFreshness, $sc5Json.deployBinCheck.gateEnabled, $sc5Json.deployBinCheck.shouldRun)
        if ($sc5Gate) {
            Assert-True -Condition ((@($sc5Json.blockingReasons) -join ' ') -match $sc5Case.Reason) -Message ("{0}: motivo esperado {1}; recebeu '{2}'." -f $sc5Case.Name, $sc5Case.Reason, (@($sc5Json.blockingReasons) -join ' / '))
        }
        else {
            Assert-True -Condition ($sc5Json.deployBinCheck.mode -eq 'skipped' -and $sc5Json.deployBinCheck.skipReason -eq 'SkipDeployBinCheck informado.') -Message ("{0}: mode '{1}', skipReason '{2}'." -f $sc5Case.Name, $sc5Json.deployBinCheck.mode, $sc5Json.deployBinCheck.skipReason)
        }
    }
}
finally {
    foreach ($msBuildFilePath in $artifactDirectories) {
        try {
            Remove-WrapperArtifactDirectory -MsBuildFilePath $msBuildFilePath -RepositoryRoot $repositoryRoot
        }
        catch {
            Write-Warning $_.Exception.Message
        }
    }

    if (Test-Path -LiteralPath $testRoot -PathType Container) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}

Write-Output 'GENEXUS_MSBUILD_BUILDALL_E2E_SELFTEST_OK'
