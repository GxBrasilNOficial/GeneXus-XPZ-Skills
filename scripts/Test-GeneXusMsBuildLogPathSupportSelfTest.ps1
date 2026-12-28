#requires -Version 7.4

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$utf8NoBomEncodingSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'Utf8NoBomEncodingSupport.ps1'
if (-not (Test-Path -LiteralPath $utf8NoBomEncodingSupportPath -PathType Leaf)) {
    throw "UTF-8 no-BOM encoding support script not found: $utf8NoBomEncodingSupportPath"
}
. $utf8NoBomEncodingSupportPath

$supportPath = Join-Path $PSScriptRoot 'GeneXusMsBuildLogPathSupport.ps1'
# (casos da base de artefatos, plano v10 D5/D9, no fim deste arquivo)
if (-not (Test-Path -LiteralPath $supportPath -PathType Leaf)) {
    throw "GeneXusMsBuildLogPathSupport.ps1 nao encontrado: $supportPath"
}
. $supportPath

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Assert-Equal {
    param(
        [object]$Expected,
        [object]$Actual,
        [string]$Message
    )

    if ($Expected -ne $Actual) {
        throw ("{0} Esperado: {1}; obtido: {2}" -f $Message, $Expected, $Actual)
    }
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('gx-msbuild-logpath-selftest-' + [System.Guid]::NewGuid().ToString('N'))

try {
    [System.IO.Directory]::CreateDirectory($tempRoot) | Out-Null

    # Cenario 1: -LogPath aponta para um diretorio existente -> bloqueia.
    $existingDirectory = Join-Path $tempRoot 'artefatos'
    [System.IO.Directory]::CreateDirectory($existingDirectory) | Out-Null
    $dirRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath $existingDirectory
    Assert-Equal -Expected $true -Actual $dirRejection.rejected -Message 'Diretorio existente deveria ser rejeitado.'
    Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($dirRejection.reason)) -Message 'Rejeicao deveria trazer reason.'
    Assert-Equal -Expected $existingDirectory -Actual $dirRejection.resolvedLogPath -Message 'resolvedLogPath deveria ecoar a entrada.'

    # Cenario 2: arquivo-a-criar (inexistente, com pai valido) -> NAO bloqueia.
    # Caso legitimo: -LogPath ainda nao existe; o wrapper o cria. A condicao
    # -PathType Container (e nao -not -PathType Leaf) e o que preserva este caso.
    $fileToCreate = Join-Path $existingDirectory 'build.log'
    $createRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath $fileToCreate
    Assert-Equal -Expected $false -Actual $createRejection.rejected -Message 'Arquivo-a-criar com pai valido nao deveria ser rejeitado.'
    Assert-Equal -Expected $null -Actual $createRejection.reason -Message 'Caso valido nao deveria ter reason.'

    # Cenario 3: arquivo de log ja existente -> NAO bloqueia (sobrescrita legitima).
    $existingFile = Join-Path $existingDirectory 'previo.log'
    [System.IO.File]::WriteAllText($existingFile, 'conteudo', (Get-Utf8NoBomEncoding))
    $fileRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath $existingFile
    Assert-Equal -Expected $false -Actual $fileRejection.rejected -Message 'Arquivo de log existente nao deveria ser rejeitado.'

    # Cenario 4: vazio / whitespace / null -> NAO bloqueia (sem -LogPath, sem gate).
    $emptyRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath ''
    Assert-Equal -Expected $false -Actual $emptyRejection.rejected -Message 'String vazia nao deveria ser rejeitada.'
    $whitespaceRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath '   '
    Assert-Equal -Expected $false -Actual $whitespaceRejection.rejected -Message 'Whitespace nao deveria ser rejeitado.'
    $nullRejection = Get-GeneXusMsBuildLogPathRejection -ResolvedLogPath $null
    Assert-Equal -Expected $false -Actual $nullRejection.rejected -Message 'Null nao deveria ser rejeitado.'

    # Cenario 5: o bloco JSON de bloqueio carrega exitCode 50 e contrato minimo.
    $json = New-GeneXusMsBuildLogPathBlockJson -WrapperName 'Invoke-GeneXusKbBuildAll.ps1' -ResolvedLogPath $existingDirectory -Reason $dirRejection.reason
    $parsed = $json | ConvertFrom-Json -Depth 8
    Assert-Equal -Expected 50 -Actual ([int]$parsed.exitCode) -Message 'Bloco de bloqueio deveria carregar exitCode 50.'
    Assert-Equal -Expected 'bloqueado por parametro invalido' -Actual $parsed.status -Message 'Bloco deveria trazer status de parametro invalido.'
    Assert-Equal -Expected 'Invoke-GeneXusKbBuildAll.ps1' -Actual $parsed.wrapper -Message 'Bloco deveria ecoar o wrapper.'
    Assert-Equal -Expected $existingDirectory -Actual $parsed.resolvedPaths.LogPath -Message 'Bloco deveria carregar o LogPath resolvido.'
    Assert-True -Condition (@($parsed.blockingReasons).Count -ge 1) -Message 'Bloco deveria ter blockingReasons nao vazio.'

    # --- Base da pasta da rodada (plano v10, D1, D4, D5, D9) ---
    $repoRootFixture = Join-Path $tempRoot 'repo'
    $validParallel = Join-Path $tempRoot 'parallel-valid'
    New-Item -ItemType Directory -Path $validParallel -Force | Out-Null
    $fileParallel = Join-Path $tempRoot 'arquivo-no-lugar-de-raiz.txt'
    [System.IO.File]::WriteAllText($fileParallel, 'x')

    $noParallel = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot '' -RepositoryRoot $repoRootFixture -Family 'build'
    Assert-Equal -Expected (Join-Path (Join-Path $repoRootFixture 'Temp') 'xpz-msbuild-build') -Actual $noParallel.baseDirectory -Message 'Sem ParallelKbRoot, a base deve ser o Temp do repositorio (build).'
    Assert-True -Condition (-not $noParallel.rejected) -Message 'Sem ParallelKbRoot nao deve bloquear.'

    foreach ($family in @('build', 'import-export')) {
        $withoutAreas = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot $validParallel -RepositoryRoot $repoRootFixture -Family $family
        Assert-Equal -Expected ($family -eq 'import-export') -Actual $withoutAreas.rejected -Message "Sem as areas de XPZ, so import-export deve bloquear ($family)."
    }
    New-Item -ItemType Directory -Path (Join-Path $validParallel 'XpzExportadosParaSincronizacao') -Force | Out-Null
    $oneArea = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot $validParallel -RepositoryRoot $repoRootFixture -Family 'import-export'
    Assert-True -Condition ($oneArea.rejected -and $oneArea.reason -match '^AUDIT_REQUIRED: .*XpzJaSincronizados ausente') -Message "Faltando uma area, o motivo deve nomea-la: $($oneArea.reason)"
    $auditBlock = New-GeneXusParallelKbRootBlockJson -WrapperName 'Teste.ps1' -ParallelKbRoot $validParallel -Reason $oneArea.reason | ConvertFrom-Json
    Assert-Equal -Expected 'parallel-kb-setup-audit-required' -Actual $auditBlock.causeId -Message 'Setup pendente deve ter causeId proprio.'

    # Omitir a raiz e passar so o indice convencional nao contorna a regra.
    New-Item -ItemType Directory -Path (Join-Path $validParallel 'ObjetosDaKbEmXml') -Force | Out-Null
    $indexOnly = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot '' -RepositoryRoot $repoRootFixture -Family 'import-export' -IndexPath (Join-Path $validParallel 'KbIntelligence\kb-intelligence.sqlite')
    Assert-True -Condition $indexOnly.rejected -Message 'Indice de pasta paralela sem as areas deve bloquear.'
    New-Item -ItemType Directory -Path (Join-Path $validParallel 'XpzJaSincronizados') -Force | Out-Null

    $importBase = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot $validParallel -RepositoryRoot $repoRootFixture -Family 'import-export'
    Assert-Equal -Expected (Join-Path (Join-Path $validParallel 'Temp') 'xpz-msbuild-import-export') -Actual $importBase.baseDirectory -Message 'Com raiz valida, import-export deve ir para <raiz>\Temp\xpz-msbuild-import-export.'
    Assert-True -Condition (-not $importBase.rejected) -Message 'Raiz valida nao deve bloquear.'
    Assert-True -Condition (-not (Test-Path -LiteralPath (Join-Path $validParallel 'Temp'))) -Message 'A funcao nao deve criar diretorio.'

    $missingRejected = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot (Join-Path $tempRoot 'nao-existe') -RepositoryRoot $repoRootFixture -Family 'build'
    Assert-True -Condition $missingRejected.rejected -Message 'Raiz inexistente deve bloquear.'

    $fileRejected = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot $fileParallel -RepositoryRoot $repoRootFixture -Family 'build'
    Assert-True -Condition $fileRejected.rejected -Message 'Raiz que e arquivo deve bloquear.'

    $pfX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    if (-not [string]::IsNullOrWhiteSpace($pfX86)) {
        # Nas duas familias a causa e a raiz; em import-export, a falta das areas de XPZ nao pode encobri-la.
        foreach ($family in @('build', 'import-export')) {
            $pfRejected = Get-GeneXusMsBuildArtifactBaseDirectory -ParallelKbRoot $pfX86 -RepositoryRoot $repoRootFixture -Family $family
            Assert-True -Condition $pfRejected.rejected -Message "Raiz sob Program Files (x86) deve bloquear ($family)."
            $pfBlock = New-GeneXusParallelKbRootBlockJson -WrapperName 'Teste.ps1' -ParallelKbRoot $pfX86 -Reason $pfRejected.reason | ConvertFrom-Json
            Assert-Equal -Expected 'parallel-kb-root-invalid' -Actual $pfBlock.causeId -Message "Raiz sob Program Files (x86) deve sair como raiz invalida ($family)."
        }
    }

    $blockJson = New-GeneXusParallelKbRootBlockJson -WrapperName 'Teste.ps1' -ParallelKbRoot 'C:\x' -Reason 'motivo'
    $blockParsed = $blockJson | ConvertFrom-Json
    Assert-Equal -Expected 46 -Actual $blockParsed.exitCode -Message 'Bloco de raiz invalida deve trazer exitCode 46.'
    Assert-Equal -Expected 'parallel-kb-root-invalid' -Actual $blockParsed.causeId -Message 'Bloco de raiz invalida deve trazer causeId.'

    Write-Output 'GENEXUS_MSBUILD_LOGPATH_SUPPORT_SELFTEST_OK'
}
finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
