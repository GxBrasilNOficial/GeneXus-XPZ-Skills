#requires -Version 7.4

<#
.SYNOPSIS
    Guardas de caminho compartilhados das skills XPZ (areas protegidas,
    contencao sob base, pontos de reanalise) e ciclo das areas de XPZ
    (estrutura, migracao, publicacao, sync gerenciado e arquivamento).

.DESCRIPTION
    Extracao da decisao D2 do desenho de Edit-GeneXusXmlBatchMetadata.ps1: as
    primitivas de caminho que o relatorio de execucao do empacotamento ja usava
    passam a viver aqui, com os MESMOS nomes de funcao, para que mais de um
    motor as consuma sem duplicar implementacao.

    Compatibilidade: XpzExecutionReportSupport.ps1 passa a dot-sourcear este
    arquivo e continua expondo as mesmas funcoes aos seus consumidores
    (New-XpzImportPackage.ps1). Nenhum consumidor existente migra.
#>

Set-StrictMode -Version Latest

function Get-XpzCanonicalPath {
    param([Parameter(Mandatory = $true)][string]$Path)

    return [IO.Path]::GetFullPath($Path)
}

function Test-XpzPathEqualOrUnder {
    param(
        [Parameter(Mandatory = $true)][string]$Candidate,
        [Parameter(Mandatory = $true)][string]$Base
    )

    $candidateFull = Get-XpzCanonicalPath -Path $Candidate
    $baseFull = Get-XpzCanonicalPath -Path $Base
    if ($candidateFull.Equals($baseFull, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }
    $basePrefix = $baseFull.TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    return $candidateFull.StartsWith($basePrefix, [StringComparison]::OrdinalIgnoreCase)
}

function Get-XpzReparsePointInPath {
    param([Parameter(Mandatory = $true)][string]$Path)

    $cursor = Get-XpzCanonicalPath -Path $Path
    while (-not [string]::IsNullOrWhiteSpace($cursor)) {
        $item = Get-Item -LiteralPath $cursor -Force -ErrorAction SilentlyContinue
        if ($null -ne $item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            return $item.FullName
        }
        $parent = [IO.Directory]::GetParent($cursor)
        if ($null -eq $parent -or $parent.FullName.Equals($cursor, [StringComparison]::OrdinalIgnoreCase)) {
            break
        }
        $cursor = $parent.FullName
    }
    return $null
}

function Get-XpzProtectedAreaPaths {
    param([Parameter(Mandatory = $true)][string]$RepoRoot)

    return @(
        (Join-Path $RepoRoot 'ObjetosDaKbEmXml'),
        (Join-Path $RepoRoot 'ObjetosGeradosParaImportacaoNaKbNoGenexus'),
        (Join-Path $RepoRoot 'PacotesGeradosParaImportacaoNaKbNoGenexus'),
        (Join-Path $RepoRoot 'XpzExportadosParaSincronizacao'),
        (Join-Path $RepoRoot 'XpzJaSincronizados'),
        (Join-Path $RepoRoot 'XpzExportadosPelaIDE'),
        (Join-Path $RepoRoot 'scripts'),
        (Join-Path $RepoRoot 'KbIntelligence'),
        (Join-Path $RepoRoot '.git'),
        (Join-Path $RepoRoot 'ArquivoMorto'),
        (Join-Path $RepoRoot 'historico'),
        (Join-Path $RepoRoot 'kb-source-metadata.md')
    )
}

function Test-XpzProtectedArea {
    param(
        [Parameter(Mandatory = $true)][string]$Candidate,
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [AllowEmptyCollection()]
        [string[]]$ExemptAreas = @()
    )

    $exempt = @($ExemptAreas)
    foreach ($area in (Get-XpzProtectedAreaPaths -RepoRoot $RepoRoot)) {
        $isExempt = $false
        foreach ($allowed in $exempt) {
            if ([string]::IsNullOrWhiteSpace($allowed)) { continue }
            if ((Get-XpzCanonicalPath -Path $allowed).Equals((Get-XpzCanonicalPath -Path $area), [StringComparison]::OrdinalIgnoreCase)) {
                $isExempt = $true
                break
            }
        }
        if ($isExempt) { continue }
        if (Test-XpzPathEqualOrUnder -Candidate $Candidate -Base $area) {
            return [pscustomobject]@{ blocked = $true; reason = "caminho pertence a area protegida: $area"; area = (Get-XpzCanonicalPath -Path $area) }
        }
    }
    return [pscustomobject]@{ blocked = $false; reason = $null; area = $null }
}

# ---------------------------------------------------------------------------
# Areas de transferencia de XPZ da pasta paralela (entrada e arquivo)
#
# Dono do contrato de comportamento: xpz-sync/SKILL.md (ciclo do XPZ) e
# xpz-kb-parallel-setup/SKILL.md (estrutura e migracao).
#   XpzExportadosParaSincronizacao : entrada; XPZ novos, da IDE ou do MSBuild
#   XpzJaSincronizados             : arquivo; XPZ ja consumidos
#   XpzExportadosPelaIDE           : nome antigo; so existe ate a migracao
# Consumidores nunca criam essas pastas: sem as duas, AUDIT_REQUIRED.
# ---------------------------------------------------------------------------

$script:XpzInboxFolderName = 'XpzExportadosParaSincronizacao'
$script:XpzArchiveFolderName = 'XpzJaSincronizados'
$script:XpzLegacyTransferFolderName = 'XpzExportadosPelaIDE'
$script:XpzSyncLedgerFolderName = '.registro'

function Get-XpzTransferAreaState {
    param([Parameter(Mandatory = $true)][string]$ParallelKbRoot)

    $root = (Get-XpzCanonicalPath -Path $ParallelKbRoot).TrimEnd('\', '/')
    $inboxPath = Join-Path $root $script:XpzInboxFolderName
    $archivePath = Join-Path $root $script:XpzArchiveFolderName
    $legacyPath = Join-Path $root $script:XpzLegacyTransferFolderName

    $problems = [System.Collections.Generic.List[string]]::new()
    foreach ($path in @($inboxPath, $archivePath)) {
        $leaf = Split-Path -Leaf $path
        $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($null -eq $item) {
            $problems.Add("pasta $leaf ausente")
        } elseif (-not $item.PSIsContainer) {
            $problems.Add("$leaf existe, mas nao e pasta")
        } elseif (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            # Junction/symlink pode apontar para outro volume, onde mover deixa de ser atomico.
            $problems.Add("$leaf e um link; use pasta comum")
        }
    }

    $legacyExists = Test-Path -LiteralPath $legacyPath -PathType Container
    $legacyFileCount = 0
    if ($legacyExists) {
        $legacyFileCount = @(Get-ChildItem -LiteralPath $legacyPath -File -Recurse -Force | Where-Object { $_.Name -ne '.gitkeep' }).Count
    }

    $archiveExists = Test-Path -LiteralPath $archivePath -PathType Container
    # Arquivo ainda sem uso e pasta antiga ocupada: as areas foram criadas a mao antes da migracao.
    # Aceitar como pronta deixaria os XPZ antigos para tras. Com qualquer uso, a antiga e so recriacao.
    $archiveUnused = $archiveExists -and $legacyFileCount -gt 0 -and
        $null -eq (Get-ChildItem -LiteralPath $archivePath -File -Recurse -Force | Where-Object { $_.Name -ne '.gitkeep' } | Select-Object -First 1)
    $collision = ($archiveExists -and $legacyFileCount -gt 0 -and ($problems.Count -gt 0 -or $archiveUnused))
    if ($archiveUnused) {
        $problems.Add("$($script:XpzArchiveFolderName) esta vazia e $($script:XpzLegacyTransferFolderName) tem $legacyFileCount arquivo(s): area criada antes da migracao ou export feito na pasta antiga; decidir com o usuario")
    } elseif ($collision) {
        $problems.Add("$($script:XpzLegacyTransferFolderName) e $($script:XpzArchiveFolderName) coexistem; preservar ambas e decidir a migracao")
    } elseif ($problems.Count -gt 0 -and $legacyExists) {
        $problems.Add("$($script:XpzLegacyTransferFolderName) ainda nao foi migrada")
    }

    $ready = $problems.Count -eq 0
    $notice = $null
    if ($ready -and $legacyFileCount -gt 0) {
        $notice = "$($script:XpzLegacyTransferFolderName) contem $legacyFileCount arquivo(s) fora do fluxo atual; nao entram na selecao automatica. Exportar para $($script:XpzInboxFolderName)."
    }

    $reason = $null
    if (-not $ready) {
        $reason = ($problems -join '; ')
    }

    return [pscustomobject]@{
        Ready           = $ready
        Reason          = $reason
        Notice          = $notice
        Collision       = $collision
        Root            = $root
        InboxPath       = $inboxPath
        ArchivePath     = $archivePath
        LegacyPath      = $legacyPath
        LegacyExists    = $legacyExists
        LegacyFileCount = $legacyFileCount
    }
}

function Test-XpzPathUnderTransferArea {
    <#
        Indica se um caminho aponta para uma das areas de transferencia de XPZ
        (XpzExportadosParaSincronizacao ou XpzJaSincronizados) ou para dentro delas,
        pela raiz informada, pelo indice convencional da pasta paralela ou por
        ancestral com nome fixo da area (incluindo alvo resolvido de link/junction).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$CandidatePath,
        [string]$ParallelKbRoot,
        [string]$IndexPath
    )

    $resolved = Get-XpzCanonicalPath -Path $CandidatePath
    $areaNames = @($script:XpzInboxFolderName, $script:XpzArchiveFolderName)

    $rootsToCheck = [System.Collections.Generic.List[string]]::new()
    if (-not [string]::IsNullOrWhiteSpace($ParallelKbRoot)) {
        $rootsToCheck.Add($ParallelKbRoot)
    }
    if (-not [string]::IsNullOrWhiteSpace($IndexPath)) {
        $indexFolder = Split-Path -Parent (Get-XpzCanonicalPath -Path $IndexPath)
        if (-not [string]::IsNullOrWhiteSpace($indexFolder) -and (Split-Path -Leaf $indexFolder) -ieq 'KbIntelligence') {
            $candidateRoot = Split-Path -Parent $indexFolder
            if (-not [string]::IsNullOrWhiteSpace($candidateRoot) -and
                (Test-Path -LiteralPath (Join-Path $candidateRoot 'ObjetosDaKbEmXml') -PathType Container)) {
                $rootsToCheck.Add($candidateRoot)
            }
        }
    }

    foreach ($root in $rootsToCheck) {
        $state = Get-XpzTransferAreaState -ParallelKbRoot $root
        foreach ($area in @($state.InboxPath, $state.ArchivePath)) {
            if (Test-XpzPathEqualOrUnder -Candidate $resolved -Base $area) {
                return $true
            }
        }
    }

    $initialCursor = if (Test-Path -LiteralPath $resolved -PathType Container) {
        $resolved
    } else {
        [IO.Path]::GetDirectoryName($resolved)
    }
    $pendingCursors = [System.Collections.Generic.Queue[string]]::new()
    $visitedCursors = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if (-not [string]::IsNullOrWhiteSpace($initialCursor)) {
        $pendingCursors.Enqueue($initialCursor)
    }

    while ($pendingCursors.Count -gt 0) {
        $cursor = $pendingCursors.Dequeue()
        while (-not [string]::IsNullOrWhiteSpace($cursor)) {
            if (-not $visitedCursors.Add($cursor)) {
                break
            }
            $trimmed = $cursor.TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
            $leaf = [IO.Path]::GetFileName($trimmed)
            if (-not [string]::IsNullOrWhiteSpace($leaf)) {
                foreach ($areaName in $areaNames) {
                    if ($leaf.Equals($areaName, [StringComparison]::OrdinalIgnoreCase)) {
                        return $true
                    }
                }
            }
            try {
                $dirInfo = [IO.DirectoryInfo]::new($cursor)
                if ($dirInfo.Exists -and $null -ne $dirInfo.LinkTarget) {
                    $resolvedTarget = $dirInfo.ResolveLinkTarget($true)
                    if ($null -ne $resolvedTarget -and -not [string]::IsNullOrWhiteSpace($resolvedTarget.FullName)) {
                        $pendingCursors.Enqueue($resolvedTarget.FullName)
                    }
                }
            } catch {
                # Link quebrado ou inacessivel nao impede a checagem lexical dos ancestrais.
            }
            $parent = [IO.Path]::GetDirectoryName($cursor)
            if ([string]::IsNullOrWhiteSpace($parent) -or $parent.Equals($cursor, [StringComparison]::OrdinalIgnoreCase)) {
                break
            }
            $cursor = $parent
        }
    }

    return $false
}

function Get-XpzTransferAreaGitIgnoreState {
    # ok | pending | not-versioned | unknown. So diagnostica: mudar .gitignore e decisao do repositorio.
    param([Parameter(Mandatory = $true)][string]$ParallelKbRoot)

    if (-not (Test-Path -LiteralPath (Join-Path $ParallelKbRoot '.git'))) { return 'not-versioned' }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return 'unknown' }

    # 0 = ignorado, 1 = nao ignorado. O registro do sync e .json: "*.xpz" sozinho nao o cobre.
    $expected = [ordered]@{
        "$($script:XpzInboxFolderName)/exemplo.xpz" = 0
        "$($script:XpzInboxFolderName)/.gitkeep" = 1
        "$($script:XpzArchiveFolderName)/exemplo.xpz" = 0
        "$($script:XpzArchiveFolderName)/$($script:XpzSyncLedgerFolderName)/exemplo.json" = 0
        "$($script:XpzArchiveFolderName)/.gitkeep" = 1
    }
    foreach ($probe in $expected.GetEnumerator()) {
        & git -C $ParallelKbRoot check-ignore -q --no-index -- $probe.Key 2>$null
        if ($LASTEXITCODE -gt 1) { return 'unknown' }
        if ($LASTEXITCODE -ne $probe.Value) { return 'pending' }
    }
    return 'ok'
}

function Enter-XpzTransferAreaLock {
    # Mutex por raiz: o Windows o libera se o processo morrer, sem deixar arquivo de trava orfao.
    param(
        [Parameter(Mandatory = $true)][string]$ParallelKbRoot,
        [int]$TimeoutMilliseconds = 5000
    )

    $root = (Get-XpzCanonicalPath -Path $ParallelKbRoot).TrimEnd('\', '/').ToUpperInvariant()
    $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($root)))
    $mutex = $null
    try {
        $mutex = [Threading.Mutex]::new($false, "Global\XpzTransferArea_$hash")
        try {
            $acquired = $mutex.WaitOne($TimeoutMilliseconds)
        } catch [Threading.AbandonedMutexException] {
            $acquired = $true
        }
    } catch [UnauthorizedAccessException] {
        $acquired = $false
    }
    if (-not $acquired) {
        if ($null -ne $mutex) { $mutex.Dispose() }
        return $null
    }
    return $mutex
}

function Exit-XpzTransferAreaLock {
    param($Mutex)

    if ($null -eq $Mutex) { return }
    try { $Mutex.ReleaseMutex() } finally { $Mutex.Dispose() }
}

function Invoke-XpzTransferAreaMigration {
    <#
        Cria ou migra as areas de XPZ. Sem -Apply, so devolve o plano.
        Premissa da migracao: tudo na pasta antiga ja foi sincronizado. A pasta e
        renomeada inteira; nada e triado, copiado, apagado nem sobrescrito.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$ParallelKbRoot,
        [switch]$Apply,
        [int]$LockTimeoutMilliseconds = 60000
    )

    if (-not (Test-Path -LiteralPath $ParallelKbRoot -PathType Container)) {
        throw "BLOCK: raiz da pasta paralela inexistente: $ParallelKbRoot"
    }

    $mutex = $null
    if ($Apply) {
        $mutex = Enter-XpzTransferAreaLock -ParallelKbRoot $ParallelKbRoot -TimeoutMilliseconds $LockTimeoutMilliseconds
        if ($null -eq $mutex) {
            throw 'BLOCK: ha um sync em andamento nesta pasta paralela; aguardar o termino antes de migrar.'
        }
    }

    try {
        $state = Get-XpzTransferAreaState -ParallelKbRoot $ParallelKbRoot
        $actions = [System.Collections.Generic.List[string]]::new()
        $status = 'planned'
        $rename = $false

        foreach ($path in @($state.InboxPath, $state.ArchivePath, $state.LegacyPath)) {
            $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
            if ($null -ne $item -and (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
                $status = 'blocked'
                $actions.Add("nenhuma: $path nao e uma pasta comum")
            }
        }

        if ($status -ne 'blocked' -and $state.Collision) {
            $status = 'collision'
            $actions.Add("nenhuma: $($state.LegacyPath) e $($state.ArchivePath) preservadas; decidir com o usuario")
        }

        if ($status -eq 'planned') {
            $archiveExists = Test-Path -LiteralPath $state.ArchivePath -PathType Container
            if ($state.LegacyExists -and -not $archiveExists) {
                $rename = $true
                $actions.Add("renomear $($script:XpzLegacyTransferFolderName) para $($script:XpzArchiveFolderName) ($($state.LegacyFileCount) arquivo(s), assumidos como ja sincronizados)")
            } elseif (-not $archiveExists) {
                $actions.Add("criar $($script:XpzArchiveFolderName)")
            }
            if (-not (Test-Path -LiteralPath $state.InboxPath -PathType Container)) {
                $actions.Add("criar $($script:XpzInboxFolderName)")
            }
            if ($actions.Count -eq 0) { $status = 'up-to-date' }
        }

        $gitIgnore = Get-XpzTransferAreaGitIgnoreState -ParallelKbRoot $state.Root
        $next = [System.Collections.Generic.List[string]]::new()
        if ($rename -and $status -eq 'planned' -and -not $Apply) {
            $next.Add("informar ao usuario a premissa: os $($state.LegacyFileCount) arquivo(s) de $($script:XpzLegacyTransferFolderName) ja foram sincronizados, sem triagem; -Apply so com o plano aprovado")
        }
        if ($gitIgnore -eq 'pending') {
            $next.Add("propor no .gitignore, antes de qualquer git add: $($script:XpzInboxFolderName)/* | !$($script:XpzInboxFolderName)/.gitkeep | $($script:XpzArchiveFolderName)/* | !$($script:XpzArchiveFolderName)/.gitkeep. Nao criar essas pastas nem os .gitkeep a mao: o -Apply desta migracao os cria")
        }

        if ($Apply -and $status -eq 'planned') {
            if ($rename) {
                [IO.Directory]::Move($state.LegacyPath, $state.ArchivePath)
            }
            foreach ($path in @($state.ArchivePath, $state.InboxPath)) {
                [void][IO.Directory]::CreateDirectory($path)
                $keepPath = Join-Path $path '.gitkeep'
                if (-not (Test-Path -LiteralPath $keepPath)) {
                    [IO.File]::WriteAllBytes($keepPath, [byte[]]::new(0))
                }
            }
            $status = 'applied'
        }

        return [pscustomobject]@{
            Status      = $status
            Actions     = @($actions)
            NextSteps   = @($next)
            InboxPath   = $state.InboxPath
            ArchivePath = $state.ArchivePath
            Notice      = $state.Notice
            GitIgnore   = $gitIgnore
        }
    } finally {
        Exit-XpzTransferAreaLock -Mutex $mutex
    }
}

function Get-XpzFileSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)).ToLowerInvariant()
    } finally {
        $stream.Dispose()
    }
}

function Get-XpzAvailableFilePath {
    # Nome original ou, se ocupado, sufixo numerico: a.xpz, a_2.xpz, a_3.xpz...
    param([Parameter(Mandatory = $true)][string]$Path)

    $candidate = $Path
    $number = 2
    while (Test-Path -LiteralPath $candidate) {
        $leaf = '{0}_{1}{2}' -f [IO.Path]::GetFileNameWithoutExtension($Path), $number, [IO.Path]::GetExtension($Path)
        $candidate = Join-Path (Split-Path -Parent $Path) $leaf
        $number++
    }
    return $candidate
}

function Publish-XpzForSync {
    <#
        Publica na entrada um XPZ ja gerado e conferido fora dela. A copia usa nome
        temporario sem extensao .xpz e so recebe o nome final completa, por rename no
        mesmo volume. Nunca sobrescreve. O arquivo de origem e mantido.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$ParallelKbRoot,
        [Parameter(Mandatory = $true)][string]$XpzPath
    )

    $state = Get-XpzTransferAreaState -ParallelKbRoot $ParallelKbRoot
    if (-not $state.Ready) { throw "AUDIT_REQUIRED: $($state.Reason)" }

    $source = Get-XpzCanonicalPath -Path $XpzPath
    if ([IO.Path]::GetExtension($source) -ne '.xpz' -or -not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw "BLOCK: XPZ de origem inexistente ou sem extensao .xpz: $source"
    }
    foreach ($area in @($state.InboxPath, $state.ArchivePath)) {
        if (Test-XpzPathEqualOrUnder -Candidate $source -Base $area) {
            throw "BLOCK: a origem da publicacao precisa estar fora das areas de XPZ: $source"
        }
    }

    $target = Join-Path $state.InboxPath (Split-Path -Leaf $source)
    if (Test-Path -LiteralPath $target) { throw "BLOCK: ja existe na entrada: $target" }

    $partial = Join-Path $state.InboxPath ('.publicando-{0}.tmp' -f [guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::Copy($source, $partial, $false)
        $sha256 = Get-XpzFileSha256 -Path $partial
        $zip = $null
        try {
            $zip = [IO.Compression.ZipFile]::OpenRead($partial)
            $xmlCount = @($zip.Entries | Where-Object { $_.FullName -notmatch '[\\/]' -and $_.Name -like '*.xml' }).Count
        } catch {
            throw "BLOCK: XPZ incompleto ou ilegivel: $source ($($_.Exception.Message))"
        } finally {
            if ($null -ne $zip) { $zip.Dispose() }
        }
        if ($xmlCount -ne 1) { throw "BLOCK: XPZ deve conter exatamente um XML na raiz; encontrados: $xmlCount" }
        [IO.File]::Move($partial, $target, $false)
    } finally {
        if (Test-Path -LiteralPath $partial) { [IO.File]::Delete($partial) }
    }

    return [pscustomobject]@{ Path = $target; Sha256 = $sha256 }
}

# --- Registro local por identidade (SHA-256 do conteudo) ---------------------
# Estados: in-progress, failed, awaiting-decision, archive-pending, archived,
# content-changed. Um arquivo JSON por identidade, gravado por troca atomica.

function Read-XpzSyncLedgerEntry {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try {
        $entry = [IO.File]::ReadAllText($Path) | ConvertFrom-Json -ErrorAction Stop
        foreach ($name in @('sha256', 'state', 'attempts', 'sourcePath', 'destinationPath', 'reason')) {
            if ($null -eq $entry.PSObject.Properties[$name]) { throw "campo $name ausente" }
        }
        return $entry
    } catch {
        return [pscustomobject]@{
            sha256 = [IO.Path]::GetFileNameWithoutExtension($Path); state = 'unreadable'; attempts = 0
            sourcePath = $null; destinationPath = $null; reason = "registro ilegivel: $($_.Exception.Message)"
        }
    }
}

function Write-XpzSyncLedgerEntry {
    param(
        [Parameter(Mandatory = $true)]$Session,
        [Parameter(Mandatory = $true)][string]$State,
        [string]$Reason,
        [string]$DestinationPath,
        [string[]]$Items = @()
    )

    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Session.LedgerPath))
    $destinationRelative = $null
    if (-not [string]::IsNullOrWhiteSpace($DestinationPath)) {
        $destinationRelative = [IO.Path]::GetRelativePath($Session.Root, $DestinationPath)
    }
    $entry = [ordered]@{
        schemaVersion   = 1
        kind            = 'xpz-sync-ledger-entry'
        sha256          = $Session.Sha256
        state           = $State
        reason          = $Reason
        attempts        = $Session.Attempts
        sourcePath      = [IO.Path]::GetRelativePath($Session.Root, $Session.InputPath)
        destinationPath = $destinationRelative
        items           = @($Items)
        updatedAt       = [DateTimeOffset]::Now.ToString('o')
    }
    $temporary = "$($Session.LedgerPath).tmp"
    [IO.File]::WriteAllText($temporary, ($entry | ConvertTo-Json -Depth 5), [Text.UTF8Encoding]::new($false))
    [IO.File]::Move($temporary, $Session.LedgerPath, $true)
}

function Open-XpzExclusiveMoveHandle {
    # Abre com direito de renomear e so leitura compartilhada: ate fechar, ninguem escreve,
    # apaga ou renomeia. A API do .NET nao renomeia pelo identificador aberto, dai a chamada nativa.
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not ('XpzNative.MoveByHandle' -as [type])) {
        Add-Type -Namespace XpzNative -Name MoveByHandle -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
private static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
[DllImport("kernel32.dll", SetLastError = true)]
private static extern bool SetFileInformationByHandle(Microsoft.Win32.SafeHandles.SafeFileHandle handle, int infoClass, IntPtr info, uint size);

public static Microsoft.Win32.SafeHandles.SafeFileHandle Open(string path) {
    // GENERIC_READ | DELETE, FILE_SHARE_READ, OPEN_EXISTING
    var handle = CreateFileW(path, 0x80010000, 1, IntPtr.Zero, 3, 0, IntPtr.Zero);
    int error = Marshal.GetLastWin32Error();
    if (handle.IsInvalid) throw new System.IO.IOException(new System.ComponentModel.Win32Exception(error).Message + " " + path);
    return handle;
}

public static void Rename(Microsoft.Win32.SafeHandles.SafeFileHandle handle, string destination) {
    // FILE_RENAME_INFO: ReplaceIfExists fica zero, entao destino ocupado falha.
    byte[] name = System.Text.Encoding.Unicode.GetBytes(destination);
    int nameOffset = IntPtr.Size == 8 ? 20 : 12;
    int size = nameOffset + name.Length + 2;
    IntPtr buffer = Marshal.AllocHGlobal(size);
    try {
        Marshal.Copy(new byte[size], 0, buffer, size);
        Marshal.WriteInt32(buffer, nameOffset - 4, name.Length);
        Marshal.Copy(name, 0, IntPtr.Add(buffer, nameOffset), name.Length);
        if (!SetFileInformationByHandle(handle, 3, buffer, (uint)size)) {
            throw new System.IO.IOException(new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error()).Message + " " + destination);
        }
    } finally {
        Marshal.FreeHGlobal(buffer);
    }
}
'@
    }
    return [XpzNative.MoveByHandle]::Open($Path)
}

function Move-XpzSessionInputToArchive {
    param([Parameter(Mandatory = $true)]$Session)

    # Registrar que so falta mover antes de soltar o arquivo: se outro programa o mantiver aberto,
    # a abertura abaixo falha e a proxima chamada precisa saber que o sync ja terminou.
    try {
        Write-XpzSyncLedgerEntry -Session $Session -State 'archive-pending' -Reason 'sync concluido; falta mover'
    } catch {
        $Session.ArchiveStatus = 'unrecorded'
        $Session.Messages.Add("ARCHIVE_STATUS: unrecorded; sync concluido, mas o registro local falhou: $($_.Exception.Message) O XPZ ficou na entrada.")
        return
    }
    if ($null -ne $Session.Stream) { $Session.Stream.Dispose(); $Session.Stream = $null }
    $inbox = Join-Path $Session.Root $script:XpzInboxFolderName
    $archive = Join-Path $Session.Root $script:XpzArchiveFolderName
    $target = Join-Path $archive ([IO.Path]::GetRelativePath($inbox, $Session.InputPath))
    $handle = $null
    $stream = $null

    try {
        # Conferencia e movimento usam o mesmo identificador aberto: nao ha intervalo para troca.
        $handle = Open-XpzExclusiveMoveHandle -Path $Session.InputPath
        $stream = [IO.FileStream]::new($handle, [IO.FileAccess]::Read)
        $currentSha256 = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)).ToLowerInvariant()
        if ($currentSha256 -ne $Session.Sha256) {
            Write-XpzSyncLedgerEntry -Session $Session -State 'content-changed' -Reason 'o arquivo da entrada mudou depois do sync'
            $Session.ArchiveStatus = 'content-changed'
            $Session.Messages.Add("ARCHIVE_STATUS: content-changed; $($Session.InputPath) mudou e permanece na entrada como novo conteudo.")
            return
        }
        $destination = Get-XpzAvailableFilePath -Path $target
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $destination))
        # Origem e destino registrados antes do movimento: a retomada sabe o que conferir.
        Write-XpzSyncLedgerEntry -Session $Session -State 'archive-pending' -Reason 'sync concluido; falta mover' -DestinationPath $destination
        [XpzNative.MoveByHandle]::Rename($handle, $destination)
        Write-XpzSyncLedgerEntry -Session $Session -State 'archived' -DestinationPath $destination
        $Session.ArchiveStatus = 'archived'
        $Session.Messages.Add("ARCHIVE_STATUS: archived; $destination")
    } catch {
        $Session.ArchiveStatus = 'archive-pending'
        $Session.Messages.Add("ARCHIVE_STATUS: archive-pending; sync concluido, movimento pendente: $($_.Exception.Message) Repetir o wrapper com o mesmo -InputPath retoma so o movimento.")
    } finally {
        if ($null -ne $stream) { $stream.Dispose() }
        if ($null -ne $handle) { $handle.Dispose() }
    }
}

function Initialize-XpzSyncSession {
    # Parte de Open-XpzSyncSession que pega a trava e o arquivo; preenche $Session. Chamar so por ela,
    # que solta os recursos quando algo aqui lanca.
    param(
        [Parameter(Mandatory = $true)]$Session,
        [Parameter(Mandatory = $true)]$State,
        [Parameter(Mandatory = $true)][string]$ParallelKbRoot,
        [switch]$VerifyOnly,
        [switch]$Automatic,
        [string]$PendingDecision = '',
        [int]$LockTimeoutMilliseconds = 5000
    )

    if (-not $VerifyOnly -and $state.Ready) {
        $session.Mutex = Enter-XpzTransferAreaLock -ParallelKbRoot $state.Root -TimeoutMilliseconds $LockTimeoutMilliseconds
        if ($null -eq $session.Mutex) {
            $session.ExitCode = 12
            $session.Messages.Add('SYNC_BUSY: outro sync ou a migracao das areas esta em andamento nesta pasta paralela.')
            return
        }
        $state = Get-XpzTransferAreaState -ParallelKbRoot $ParallelKbRoot
    }
    if (-not $state.Ready) {
        $session.ExitCode = 10
        $session.Messages.Add("AUDIT_REQUIRED: $($state.Reason). Executar a auditoria de xpz-kb-parallel-setup antes do sync.")
        return
    }
    if ($state.Notice) { $session.Messages.Add("AVISO: $($state.Notice)") }

    # Pedido em andamento que apontava para a pasta antiga continua valendo, so para o proprio arquivo.
    if (-not (Test-Path -LiteralPath $session.InputPath) -and (Test-XpzPathEqualOrUnder -Candidate $session.InputPath -Base $state.LegacyPath)) {
        $renamed = Join-Path $state.ArchivePath ([IO.Path]::GetRelativePath($state.LegacyPath, $session.InputPath))
        if (Test-Path -LiteralPath $renamed) {
            $session.Messages.Add("AVISO: entrada encontrada no caminho renomeado: $renamed")
            $session.InputPath = $renamed
        }
    }

    $isInboxXpz = [IO.Path]::GetExtension($session.InputPath) -eq '.xpz' -and
        (Test-XpzPathEqualOrUnder -Candidate $session.InputPath -Base $state.InboxPath)
    if ($VerifyOnly -or -not $isInboxXpz) {
        if ($PendingDecision) { throw 'BLOCK: -PendingDecision so vale para .xpz da entrada, sem -VerifyOnly.' }
        $session.Proceed = $true
        return
    }

    $session.Managed = $true

    # Nao consumir .xpz da entrada enquanto o orquestrador incremental tiver pendingAttempt aberto.
    $incStatePath = Join-Path $session.Root 'sync-state.json'
    if (Test-Path -LiteralPath $incStatePath -PathType Leaf) {
        $incBlockedReason = $null
        try {
            $incStateObj = [IO.File]::ReadAllText($incStatePath, [Text.Encoding]::UTF8) | ConvertFrom-Json -Depth 12
            if ($null -ne $incStateObj -and $null -ne $incStateObj.PSObject.Properties['pendingAttempt'] -and $null -ne $incStateObj.pendingAttempt) {
                $incBlockedReason = 'sync-state.json possui pendingAttempt aberto; trate pelo sync incremental (-ResumePendingAttempt ou -DiscardPendingAttempt) antes de consumir este .xpz pelo sync diario/daemon.'
            }
        } catch {
            $incBlockedReason = "sync-state.json ilegivel ao verificar pendingAttempt ($($_.Exception.Message)); consumo automatico bloqueado por seguranca."
        }
        if ($incBlockedReason) {
            $session.ExitCode = 13
            $session.ArchiveStatus = 'awaiting-decision'
            $session.Messages.Add("ARCHIVE_STATUS: awaiting-decision; $incBlockedReason")
            return
        }
    }

    $ledgerRoot = Join-Path $state.ArchivePath $script:XpzSyncLedgerFolderName

    if (-not (Test-Path -LiteralPath $session.InputPath -PathType Leaf)) {
        $relative = [IO.Path]::GetRelativePath($session.Root, $session.InputPath)
        $entries = @()
        if (Test-Path -LiteralPath $ledgerRoot -PathType Container) {
            $entries = @(Get-ChildItem -LiteralPath $ledgerRoot -Filter '*.json' -File |
                Sort-Object LastWriteTimeUtc -Descending |
                ForEach-Object { Read-XpzSyncLedgerEntry -Path $_.FullName } |
                Where-Object { $_.state -in @('archive-pending', 'archived') -and $_.sourcePath -eq $relative -and $_.destinationPath })
        }
        foreach ($entry in $entries) {
            $destination = Join-Path $session.Root $entry.destinationPath
            if ((Test-Path -LiteralPath $destination -PathType Leaf) -and (Get-XpzFileSha256 -Path $destination) -eq $entry.sha256) {
                $session.Sha256 = $entry.sha256
                $session.Attempts = [int]$entry.attempts
                $session.LedgerPath = Join-Path $ledgerRoot "$($entry.sha256).json"
                if ($entry.state -ne 'archived') {
                    Write-XpzSyncLedgerEntry -Session $session -State 'archived' -DestinationPath $destination
                }
                $session.ArchiveStatus = 'archived'
                $session.Messages.Add("ARCHIVE_STATUS: archived; ja estava no destino: $destination. Sync nao repetido.")
                return
            }
        }
        $session.ExitCode = 1
        $session.Messages.Add("INPUT_NOT_FOUND: $($session.InputPath)")
        return
    }

    try {
        # Falha se alguem ainda escreve no arquivo; enquanto aberto, impede troca, rename e escrita.
        $session.Stream = [IO.File]::Open($session.InputPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    } catch [IO.IOException] {
        $session.ExitCode = 14
        $session.Messages.Add("INPUT_IN_USE: a escrita do XPZ ainda nao terminou ou outro programa o mantem aberto: $($_.Exception.Message)")
        return
    }
    $session.Sha256 = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($session.Stream)).ToLowerInvariant()
    $session.LedgerPath = Join-Path $ledgerRoot "$($session.Sha256).json"

    $previous = Read-XpzSyncLedgerEntry -Path $session.LedgerPath
    $previousState = 'none'
    if ($null -ne $previous) {
        $previousState = [string]$previous.state
        $session.Attempts = [int]$previous.attempts
    }

    # Copia identica no destino: nada garante qual e a sobra, entao as duas ficam ate a decisao.
    $duplicateOf = $null
    if ($previousState -in @('archive-pending', 'archived') -and $previous.destinationPath) {
        $destination = Join-Path $session.Root $previous.destinationPath
        if ((Test-Path -LiteralPath $destination -PathType Leaf) -and (Get-XpzFileSha256 -Path $destination) -eq $session.Sha256) {
            $duplicateOf = $destination
        }
    }

    if ($PendingDecision -eq 'archive') {
        if ($previousState -in @('awaiting-decision', 'archive-pending') -or $duplicateOf) {
            Move-XpzSessionInputToArchive -Session $session
            if ($session.ArchiveStatus -ne 'archived') { $session.ExitCode = 13 }
            return
        }
        $session.ExitCode = 13
        $session.ArchiveStatus = 'refused'
        $session.Messages.Add("ARCHIVE_STATUS: refused; estado '$previousState' nao tem sync concluido para arquivar.")
        return
    }

    if ($PendingDecision -ne 'resync') {
        $hold = $null
        if ($duplicateOf) {
            $hold = "mesmo conteudo ja arquivado em $duplicateOf; as duas copias foram preservadas"
        } elseif ($previousState -eq 'archive-pending') {
            Move-XpzSessionInputToArchive -Session $session
            if ($session.ArchiveStatus -ne 'archived') { $session.ExitCode = 13 }
            return
        } elseif ($previousState -in @('awaiting-decision', 'unreadable')) {
            $hold = [string]$previous.reason
        } elseif ($Automatic -and $previousState -in @('in-progress', 'failed')) {
            $hold = "tentativa anterior '$previousState' para este mesmo conteudo; consumo automatico nao repete. $($previous.reason)"
        }
        if ($hold) {
            $session.ExitCode = 13
            $session.ArchiveStatus = 'awaiting-decision'
            $session.Messages.Add("ARCHIVE_STATUS: awaiting-decision; $hold")
            return
        }
        if ($previousState -eq 'in-progress') {
            $session.Messages.Add('AVISO: a tentativa anterior foi interrompida sem resultado; refazendo sync e indice.')
        }
    }

    $session.Attempts++
    Write-XpzSyncLedgerEntry -Session $session -State 'in-progress' -Reason 'tentativa registrada antes do motor'
    $session.ArchiveStatus = 'in-progress'
    $session.Proceed = $true
}

function Open-XpzSyncSession {
    <#
        Abre a rodada de sync: exige as duas areas, serializa por pasta paralela e, para
        .xpz da entrada, prende o arquivo (sem escrita/rename por terceiros) enquanto o
        motor o le, com a tentativa registrada antes do motor.
        Proceed=$false: nao chamar o motor; ExitCode 10 AUDIT_REQUIRED, 12 sync em curso,
        13 aguarda decisao, 14 arquivo em uso, 1 entrada inexistente, 0 so retomada.
        Se lancar, a trava e o arquivo ja foram soltos: o chamador nao recebe a sessao.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$ParallelKbRoot,
        [Parameter(Mandatory = $true)][string]$InputPath,
        [switch]$VerifyOnly,
        [switch]$Automatic,
        [ValidateSet('', 'archive', 'resync')][string]$PendingDecision = '',
        [int]$LockTimeoutMilliseconds = 5000
    )

    if ($Automatic -and $PendingDecision) { throw 'BLOCK: -PendingDecision e decisao humana; nao combina com -Automatic.' }

    $state = Get-XpzTransferAreaState -ParallelKbRoot $ParallelKbRoot
    $session = [pscustomobject]@{
        Proceed = $false; ExitCode = 0; Managed = $false; Root = $state.Root
        InputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InputPath)
        Sha256 = $null; Attempts = 0; LedgerPath = $null; Stream = $null; Mutex = $null
        ArchiveStatus = 'not-managed'; Messages = [System.Collections.Generic.List[string]]::new()
    }

    try {
        Initialize-XpzSyncSession -Session $session -State $state -ParallelKbRoot $ParallelKbRoot -VerifyOnly:$VerifyOnly `
            -Automatic:$Automatic -PendingDecision $PendingDecision -LockTimeoutMilliseconds $LockTimeoutMilliseconds
    } catch {
        Close-XpzSyncSession -Session $session
        throw
    }
    return $session
}

function Complete-XpzSyncSession {
    # Chamar so depois de materializacao e indice concluidos. Nunca lanca: o sync ja deu certo
    # e o problema de arquivo e relatado em separado.
    param(
        [Parameter(Mandatory = $true)]$Session,
        [Parameter(Mandatory = $true)][AllowNull()]$Result,
        [bool]$SourceMaskDegraded = $false
    )

    if (-not $Session.Managed) { return }
    try {
        $reasons = [System.Collections.Generic.List[string]]::new()
        $items = @()
        if ($null -eq $Result -or -not [bool]$Result.PackageHasExportedItems) {
            $reasons.Add('pacote sem objetos exportaveis')
        }
        if ($null -ne $Result) {
            if ([int]$Result.SkippedOlderLastUpdate -gt 0) {
                $items = @($Result.SkippedOlderLastUpdateNames | ForEach-Object { [string]$_ })
                $reasons.Add("$($Result.SkippedOlderLastUpdate) item(ns) preservado(s) por lastUpdate mais antigo no pacote: $($items -join ', ')")
            }
            if ([int]$Result.ExpectedMissingCount -gt 0) {
                $reasons.Add("$($Result.ExpectedMissingCount) item(ns) esperado(s) ausente(s) do pacote")
            }
        }
        if ($SourceMaskDegraded) { $reasons.Add('indice gerado com mascara de Source degradada') }

        if ($reasons.Count -gt 0) {
            $reason = $reasons -join '; '
            Write-XpzSyncLedgerEntry -Session $Session -State 'awaiting-decision' -Reason $reason -Items $items
            $Session.ArchiveStatus = 'awaiting-decision'
            $Session.Messages.Add("ARCHIVE_STATUS: awaiting-decision; $reason. O XPZ ficou na entrada; decidir com -PendingDecision archive ou resync.")
            return
        }
        Move-XpzSessionInputToArchive -Session $Session
    } catch {
        $Session.ArchiveStatus = 'unrecorded'
        $Session.Messages.Add("ARCHIVE_STATUS: unrecorded; sync concluido, mas o registro local falhou: $($_.Exception.Message)")
    }
}

function Close-XpzSyncSession {
    # Idempotente; usar em finally. Com -FailureMessage, registra a tentativa como falha.
    param(
        [AllowNull()]$Session,
        [string]$FailureMessage
    )

    if ($null -eq $Session) { return }
    try {
        if ($FailureMessage -and $Session.Managed -and $Session.ArchiveStatus -eq 'in-progress') {
            $Session.ArchiveStatus = 'failed'
            try {
                Write-XpzSyncLedgerEntry -Session $Session -State 'failed' -Reason $FailureMessage
                $Session.Messages.Add('ARCHIVE_STATUS: failed; o XPZ ficou na entrada.')
            } catch {
                # Chamado em finally: lancar aqui esconderia o erro original do sync.
                $Session.Messages.Add("ARCHIVE_STATUS: failed; o XPZ ficou na entrada, e o registro local falhou: $($_.Exception.Message)")
            }
        }
    } finally {
        if ($null -ne $Session.Stream) { $Session.Stream.Dispose(); $Session.Stream = $null }
        $mutex = $Session.Mutex
        $Session.Mutex = $null
        Exit-XpzTransferAreaLock -Mutex $mutex
    }
}
