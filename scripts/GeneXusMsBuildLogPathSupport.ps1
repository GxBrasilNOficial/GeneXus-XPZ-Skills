#requires -Version 7.4

Set-StrictMode -Version Latest

# Gate fail-fast de -LogPath compartilhado pelos wrappers MSBuild.
#
# Motivacao: o -LogPath dos wrappers e resolvido cedo, mas sem validar que
# aponta para um ARQUIVO. Quando o chamador passa por engano um DIRETORIO
# existente como -LogPath, o wrapper roda a operacao inteira (abre KB, builda,
# importa) e so falha no fim, ao gravar o diagnostico JSON via
# [System.IO.File]::WriteAllText(<diretorio>, ...): a escrita estoura "Access
# denied", o wrapper cai no catch e retorna exit 90 ("falha operacional"),
# parecendo falha de build quando a operacao na verdade concluiu. O guard
# existente em volta da escrita so checa o diretorio-PAI, e um diretorio
# existente passa nesse gate.
#
# Este motor e a fonte unica da decisao do gate. Escopo minimo e deliberado:
# "o -LogPath resolvido e um diretorio existente?". A condicao e
# Test-Path -PathType Container (NUNCA -not -PathType Leaf), para nao bloquear
# o caso legitimo de arquivo-a-criar (-LogPath ainda inexistente com pai valido).
#
# O motor e funcao pura: NAO grava nada e NAO resolve caminho (recebe o
# -LogPath ja resolvido pelo Get-FullPathSafe local de cada wrapper, para nao
# substituir os helpers que cada wrapper redefine). O wrapper emite o JSON de
# bloqueio so no stdout (sem Write-JsonLog), porque o proprio -LogPath e o alvo
# invalido e gravar nele reintroduziria a falha que o gate evita.

function Get-GeneXusMsBuildLogPathRejection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [AllowNull()]
        [string]$ResolvedLogPath
    )

    if ([string]::IsNullOrWhiteSpace($ResolvedLogPath)) {
        return [pscustomobject]@{
            rejected        = $false
            reason          = $null
            resolvedLogPath = $ResolvedLogPath
        }
    }

    if (Test-Path -LiteralPath $ResolvedLogPath -PathType Container) {
        $reason = "O -LogPath resolvido aponta para um diretorio existente ($ResolvedLogPath); informe um caminho de ARQUIVO de log (ex.: <pasta>/build.log). O wrapper grava o diagnostico JSON nesse arquivo; um diretorio faria a operacao concluir e so falhar na gravacao final, mascarando o resultado como falha operacional (exit 90)."
        return [pscustomobject]@{
            rejected        = $true
            reason          = $reason
            resolvedLogPath = $ResolvedLogPath
        }
    }

    return [pscustomobject]@{
        rejected        = $false
        reason          = $null
        resolvedLogPath = $ResolvedLogPath
    }
}

function New-GeneXusMsBuildLogPathBlockJson {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$WrapperName,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$ResolvedLogPath,

        [Parameter(Mandatory = $true)]
        [string]$Reason
    )

    $block = [ordered]@{
        status           = 'bloqueado por parametro invalido'
        summary          = $Reason
        exitCode         = 50
        stage            = 'pre-validate-logpath'
        wrapper          = $WrapperName
        requestedContext = [ordered]@{
            LogPathIsExistingDirectory = $true
        }
        resolvedPaths    = [ordered]@{
            LogPath = $ResolvedLogPath
        }
        blockingReasons  = @($Reason)
    }

    return ($block | ConvertTo-Json -Depth 8)
}

# Base da pasta da rodada dos produtores MSBuild (plano v10, D1, D4, D5, D9).
#
# Sem -ParallelKbRoot, a base e o Temp do repositorio do motor (comportamento atual).
# Com -ParallelKbRoot, a raiz informada precisa ser um diretorio existente fora de
# Program Files (x86); qualquer outra coisa bloqueia com exit 46, causa
# 'parallel-kb-root-invalid'. A funcao so calcula e valida: nao cria diretorio.
# Na familia 'import-export', pasta paralela sem as duas areas de XPZ bloqueia com exit 46,
# causa 'parallel-kb-setup-audit-required' (ver XpzProtectedAreaSupport.ps1).
# Quem cria a pasta e o chamador, depois desta validacao.
#
# Familias: 'build' -> <raiz>\Temp\xpz-msbuild-build ; 'import-export' -> <raiz>\Temp\xpz-msbuild-import-export.

function Get-GeneXusMsBuildArtifactBaseDirectory {
    [CmdletBinding()]
    param(
        [AllowEmptyString()]
        [AllowNull()]
        [string]$ParallelKbRoot,

        [Parameter(Mandatory = $true)]
        [string]$RepositoryRoot,

        [Parameter(Mandatory = $true)]
        [ValidateSet('build', 'import-export')]
        [string]$Family,

        [AllowEmptyString()]
        [AllowNull()]
        [string]$IndexPath
    )

    $familyDirectory = if ($Family -eq 'build') { 'xpz-msbuild-build' } else { 'xpz-msbuild-import-export' }

    # A raiz informada e validada antes das areas de XPZ: raiz proibida nao pode virar pedido de auditoria.
    $root = $null
    $reason = $null
    if (-not [string]::IsNullOrWhiteSpace($ParallelKbRoot)) {
        try {
            $root = [System.IO.Path]::GetFullPath($ParallelKbRoot).TrimEnd('\')
        } catch {
            $root = $null
        }

        if ([string]::IsNullOrWhiteSpace($root)) {
            $reason = "O -ParallelKbRoot informado ($ParallelKbRoot) nao e um caminho valido."
        } elseif (-not (Test-Path -LiteralPath $root -PathType Container)) {
            $reason = "O -ParallelKbRoot informado ($root) nao e um diretorio existente. Informe a raiz da pasta paralela ja criada; o wrapper nao cria essa raiz."
        } else {
            $programFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
            if (-not [string]::IsNullOrWhiteSpace($programFilesX86) -and
                $root.StartsWith($programFilesX86.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
                $reason = "O -ParallelKbRoot informado ($root) esta sob Program Files (x86). Use uma pasta paralela fora dessa arvore."
            }
        }
    }

    if ($null -ne $reason) {
        return [pscustomobject]@{
            rejected      = $true
            reason        = $reason
            baseDirectory = $null
            parallel      = $true
        }
    }

    # Export, preview e import de pasta paralela exigem as duas areas de XPZ. O indice no
    # lugar convencional tambem identifica a pasta paralela, para omitir a raiz nao pular a regra.
    $setupRoot = $ParallelKbRoot
    if ([string]::IsNullOrWhiteSpace($setupRoot) -and -not [string]::IsNullOrWhiteSpace($IndexPath)) {
        $indexFolder = Split-Path -Parent ([System.IO.Path]::GetFullPath($IndexPath))
        if ((Split-Path -Leaf $indexFolder) -eq 'KbIntelligence') {
            $candidateRoot = Split-Path -Parent $indexFolder
            if (Test-Path -LiteralPath (Join-Path $candidateRoot 'ObjetosDaKbEmXml') -PathType Container) {
                $setupRoot = $candidateRoot
            }
        }
    }
    if ($Family -eq 'import-export' -and -not [string]::IsNullOrWhiteSpace($setupRoot) -and
        (Test-Path -LiteralPath $setupRoot -PathType Container)) {
        . (Join-Path $PSScriptRoot 'XpzProtectedAreaSupport.ps1')
        $transferAreas = Get-XpzTransferAreaState -ParallelKbRoot $setupRoot
        if (-not $transferAreas.Ready) {
            return [pscustomobject]@{
                rejected      = $true
                reason        = "AUDIT_REQUIRED: $($transferAreas.Reason). Executar a auditoria de xpz-kb-parallel-setup em $($transferAreas.Root) antes de exportar ou importar."
                baseDirectory = $null
                parallel      = $true
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($ParallelKbRoot)) {
        return [pscustomobject]@{
            rejected      = $false
            reason        = $null
            baseDirectory = (Join-Path (Join-Path $RepositoryRoot 'Temp') $familyDirectory)
            parallel      = $false
        }
    }

    return [pscustomobject]@{
        rejected      = $false
        reason        = $null
        baseDirectory = (Join-Path (Join-Path $root 'Temp') $familyDirectory)
        parallel      = $true
    }
}

function New-GeneXusParallelKbRootBlockJson {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$WrapperName,

        [AllowEmptyString()]
        [AllowNull()]
        [string]$ParallelKbRoot,

        [Parameter(Mandatory = $true)]
        [string]$Reason
    )

    $setupPending = $Reason.StartsWith('AUDIT_REQUIRED:', [System.StringComparison]::Ordinal)
    $status = 'bloqueado por raiz paralela invalida'
    $causeId = 'parallel-kb-root-invalid'
    if ($setupPending) {
        $status = 'bloqueado por setup pendente da pasta paralela'
        $causeId = 'parallel-kb-setup-audit-required'
    }

    $block = [ordered]@{
        status           = $status
        summary          = $Reason
        exitCode         = 46
        causeId          = $causeId
        stage            = 'pre-validate-parallelkbroot'
        wrapper          = $WrapperName
        requestedContext = [ordered]@{
            ParallelKbRoot = $ParallelKbRoot
        }
        resolvedPaths    = [ordered]@{
            ParallelKbRoot = $ParallelKbRoot
        }
        blockingReasons  = @($Reason)
    }

    return ($block | ConvertTo-Json -Depth 8)
}
