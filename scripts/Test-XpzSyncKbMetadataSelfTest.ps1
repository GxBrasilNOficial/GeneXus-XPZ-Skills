#requires -Version 7.4

<#
.SYNOPSIS
    Valida que Update-XpzKbSourceMetadataFromSync preserva last_setup_audit_run_at, setup_contract_signature_* e EOL LF.

.DESCRIPTION
    Fixture LF com carimbo/assinatura de setup e tabelas minimas; simula refresh de materialização
    e verifica campos de setup intactos, CR=0 e campos de materialização atualizados.

    Cobre também o ciclo do XPZ (XpzProtectedAreaSupport.ps1 + molde Update-KbFromXpz, com o
    motor real e rebuild de índice simulado, em pasta paralela sintética): migração das áreas,
    precondição, publicação, arquivamento, decisões pendentes, retomada, trava e identidade.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$utf8NoBomEncodingSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'Utf8NoBomEncodingSupport.ps1'
if (-not (Test-Path -LiteralPath $utf8NoBomEncodingSupportPath -PathType Leaf)) {
    throw "UTF-8 no-BOM encoding support script not found: $utf8NoBomEncodingSupportPath"
}
. $utf8NoBomEncodingSupportPath

$scriptDir = Split-Path -Parent $PSCommandPath
$editSupportPath = Join-Path $scriptDir 'XpzKbSourceMetadataEditSupport.ps1'
$auditTimestamp = '2026-01-15T08:00:00.0000000+00:00'
$setupSignatureVersion = '2026-06-04T00:00:00Z'
$setupSignatureHash = 'sha256:selftest-setup-contract'
$oldMaterializationTimestamp = '2026-01-01T00:00:00.0000000+00:00'

function Get-CarriageReturnCount {
    param([string]$Path)

    $raw = [System.IO.File]::ReadAllText($Path)
    return ([regex]::Matches($raw, "`r")).Count
}

function New-LfMetadataFixture {
    param([string]$RootPath)

    $lines = @(
        '---'
        'name: KB Source Metadata'
        'description: fixture de self-test'
        'last_xpz_materialization_run_at: 2026-01-01T00:00:00.0000000+00:00'
        'last_setup_audit_run_at: ' + $auditTimestamp
        'setup_contract_signature_version: ' + $setupSignatureVersion
        'setup_contract_signature_hash: ' + $setupSignatureHash
        'custom_future_field: keep-me'
        'source_xpz: C:\Old\Package.xpz'
        'source_refresh_status: partial-preserved'
        '---'
        ''
        '## KMW'
        ''
        '| Campo | Valor |'
        '|---|---|'
        '| MajorVersion | 17 |'
        '| MinorVersion | 0 |'
        '| Build | 100 |'
        ''
        '## Source'
        ''
        '| Campo | Valor |'
        '|---|---|'
        '| kb (GUID) | {11111111-1111-1111-1111-111111111111} |'
        '| username | olduser |'
        '| UNCPath | \\old\share |'
        ''
        '## Source/Version'
        ''
        '| Campo | Valor |'
        '|---|---|'
        '| guid | {22222222-2222-2222-2222-222222222222} |'
        '| name | OldVersion |'
        ''
        '## Uso'
        ''
        'Texto auxiliar preservado pelo self-test.'
    )

    $content = ($lines -join "`n") + "`n"
    $metadataPath = Join-Path $RootPath 'kb-source-metadata.md'
    $utf8NoBom = (Get-Utf8NoBomEncoding)
    [System.IO.File]::WriteAllText($metadataPath, $content, $utf8NoBom)
    return $metadataPath
}

function New-MinimalExportFileXml {
    param([string]$Path)

    $xml = @'
<?xml version="1.0" encoding="utf-8"?>
<ExportFile>
  <KMW>
    <MajorVersion>18</MajorVersion>
    <MinorVersion>1</MinorVersion>
    <Build>200</Build>
  </KMW>
  <Source kb="{33333333-3333-3333-3333-333333333333}" username="newuser" UNCPath="\\new\share">
    <Version guid="{44444444-4444-4444-4444-444444444444}" name="NewVersion" />
  </Source>
  <Objects />
</ExportFile>
'@

    $utf8NoBom = (Get-Utf8NoBomEncoding)
    [System.IO.File]::WriteAllText($Path, $xml, $utf8NoBom)
}

function Assert-ZeroCr {
    param(
        [string]$Path,
        [string]$Message
    )

    $crCount = Get-CarriageReturnCount -Path $Path
    if ($crCount -ne 0) {
        throw "ASSERT_FAILED: $Message | crCount=$crCount path=$Path"
    }
}

function Assert-ContainsPattern {
    param(
        [string]$Path,
        [string]$Pattern,
        [string]$Message
    )

    $raw = [System.IO.File]::ReadAllText($Path)
    if ($raw -notmatch $Pattern) {
        throw "ASSERT_FAILED: $Message | path=$Path"
    }
}

function Assert-NotContainsPattern {
    param(
        [string]$Path,
        [string]$Pattern,
        [string]$Message
    )

    $raw = [System.IO.File]::ReadAllText($Path)
    if ($raw -match $Pattern) {
        throw "ASSERT_FAILED: $Message | path=$Path"
    }
}

. $editSupportPath

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-sync-kb-metadata-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
$packageXmlPath = Join-Path $tempRoot 'minimal-export.xml'
$sourceXpzPath = 'C:\Dev\Test\Packages\SelfTestPackage.xpz'

try {
    [void](New-Item -ItemType Directory -Path $tempRoot -Force)
    $metadataPath = New-LfMetadataFixture -RootPath $tempRoot
    New-MinimalExportFileXml -Path $packageXmlPath

    Assert-ZeroCr -Path $metadataPath -Message 'fixture deve iniciar sem CR'
    Assert-ContainsPattern -Path $metadataPath -Pattern ('last_setup_audit_run_at:\s*' + [regex]::Escape($auditTimestamp)) -Message 'fixture deve conter carimbo de setup'
    Assert-ContainsPattern -Path $metadataPath -Pattern ('setup_contract_signature_version:\s*' + [regex]::Escape($setupSignatureVersion)) -Message 'fixture deve conter versao da assinatura de setup'
    Assert-ContainsPattern -Path $metadataPath -Pattern ('setup_contract_signature_hash:\s*' + [regex]::Escape($setupSignatureHash)) -Message 'fixture deve conter hash da assinatura de setup'

    [xml]$packageXml = Get-Content -LiteralPath $packageXmlPath -Raw
    $result = Update-XpzKbSourceMetadataFromSync -XmlDocument $packageXml -SourceXpzPath $sourceXpzPath -MetadataPath $metadataPath

    if ($result.WriteMode -ne 'surgical-update') {
        throw "ASSERT_FAILED: esperado WriteMode surgical-update | actual=$($result.WriteMode)"
    }

    Assert-ZeroCr -Path $metadataPath -Message 'refresh de materializacao deve preservar EOL LF'
    Assert-ContainsPattern -Path $metadataPath -Pattern ('last_setup_audit_run_at:\s*' + [regex]::Escape($auditTimestamp)) -Message 'carimbo de setup deve permanecer intacto'
    Assert-ContainsPattern -Path $metadataPath -Pattern ('setup_contract_signature_version:\s*' + [regex]::Escape($setupSignatureVersion)) -Message 'versao da assinatura de setup deve permanecer intacta'
    Assert-ContainsPattern -Path $metadataPath -Pattern ('setup_contract_signature_hash:\s*' + [regex]::Escape($setupSignatureHash)) -Message 'hash da assinatura de setup deve permanecer intacto'
    Assert-NotContainsPattern -Path $metadataPath -Pattern ('last_xpz_materialization_run_at:\s*' + [regex]::Escape($oldMaterializationTimestamp)) -Message 'timestamp de materializacao antigo deve ser substituido'

    $rawAfter = [System.IO.File]::ReadAllText($metadataPath)
    if ($rawAfter -notmatch '(?m)^updated:\s*(.+)$') {
        throw 'ASSERT_FAILED: campo updated ausente apos refresh'
    }
    $updatedValue = $Matches[1].Trim()
    if ($rawAfter -notmatch '(?m)^last_xpz_materialization_run_at:\s*(.+)$') {
        throw 'ASSERT_FAILED: campo last_xpz_materialization_run_at ausente apos refresh'
    }
    $materializedValue = $Matches[1].Trim()
    if ($updatedValue -ne $materializedValue) {
        throw "ASSERT_FAILED: updated e last_xpz_materialization_run_at devem coincidir | updated=$updatedValue materialized=$materializedValue"
    }
    if ($materializedValue -eq $oldMaterializationTimestamp) {
        throw 'ASSERT_FAILED: timestamp de materializacao nao foi atualizado'
    }
    Assert-ContainsPattern -Path $metadataPath -Pattern ('source_xpz:\s*' + [regex]::Escape($sourceXpzPath)) -Message 'source_xpz deve ser atualizado'
    Assert-ContainsPattern -Path $metadataPath -Pattern 'source_refresh_status:\s*complete' -Message 'source_refresh_status deve refletir Source completo do pacote'
    Assert-ContainsPattern -Path $metadataPath -Pattern '\| MajorVersion \| 18 \|' -Message 'tabela KMW MajorVersion deve ser atualizada'
    Assert-ContainsPattern -Path $metadataPath -Pattern '\| username \| newuser \|' -Message 'tabela Source username deve ser atualizada'
    Assert-ContainsPattern -Path $metadataPath -Pattern 'custom_future_field:\s*keep-me' -Message 'frontmatter fora do escopo do sync deve ser preservado'
    Assert-ContainsPattern -Path $metadataPath -Pattern 'Texto auxiliar preservado pelo self-test' -Message 'secao ## Uso deve ser preservada'
    Assert-NotContainsPattern -Path $metadataPath -Pattern '\| username \| olduser \|' -Message 'valor antigo de username nao deve permanecer'

    # =====================================================================
    # Ciclo do XPZ
    # =====================================================================
    . (Join-Path $scriptDir 'XpzProtectedAreaSupport.ps1')
    $skillsRoot = Split-Path -Parent $scriptDir
    $moldPath = Join-Path $skillsRoot 'xpz-kb-parallel-setup\examples\Update-KbFromXpz.example.ps1'
    $utf8 = Get-Utf8NoBomEncoding

    function Assert-Cycle {
        param([bool]$Condition, [string]$Message, $Run)
        if ($Condition) { return }
        $detail = ''
        if ($null -ne $Run) { $detail = " | exit=$($Run.ExitCode) stdout=[$($Run.StdOut)] stderr=[$($Run.StdErr)]" }
        throw "ASSERT_FAILED: $Message$detail"
    }

    function New-TestXpz {
        param([string]$Path, [string]$Name = 'Gamma', [string]$LastUpdate = '2026-01-01T00:00:00.0000000Z', [string]$Description = '', [switch]$Empty)
        $attributes = "<Attributes><Attribute lastUpdate=`"$LastUpdate`" guid=`"$([guid]::new([Security.Cryptography.MD5]::HashData([Text.Encoding]::UTF8.GetBytes($Name))))`" name=`"$Name`" description=`"$Description`"><Part type=`"ad3ca970-19d0-44e1-a7b7-db05556e820c`" /></Attribute></Attributes>"
        if ($Empty) { $attributes = '<Attributes />' }
        $folder = Join-Path $tempRoot ([guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($folder)
        [IO.File]::WriteAllText((Join-Path $folder 'pkg.xml'), "<?xml version=`"1.0`" encoding=`"utf-8`"?><ExportFile><Objects />$attributes</ExportFile>", $utf8)
        [IO.Compression.ZipFile]::CreateFromDirectory($folder, $Path)
    }

    function New-TestKb {
        param([string]$Name, [switch]$WithoutAreas)
        $root = Join-Path $tempRoot $Name
        foreach ($folder in @('scripts', 'ObjetosDaKbEmXml', 'KbIntelligence')) { [void][IO.Directory]::CreateDirectory((Join-Path $root $folder)) }
        if (-not $WithoutAreas) { [void](Invoke-XpzTransferAreaMigration -ParallelKbRoot $root -Apply) }
        Copy-Item -LiteralPath $moldPath -Destination (Join-Path $root 'scripts\Update-DemoKbFromXpz.ps1')
        $fullMold = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $moldPath) 'Test-KbFullSnapshot.example.ps1'))
        [IO.File]::WriteAllText((Join-Path $root 'scripts\Test-DemoKbFullSnapshot.ps1'), $fullMold.Replace('"Update-KbFromXpz.ps1"', '"Update-DemoKbFromXpz.ps1"'), $utf8)
        # Rebuild simulado: conta as chamadas, tenta trocar o XPZ da entrada durante o sync e falha sob pedido.
        [IO.File]::WriteAllText((Join-Path $root 'scripts\Rebuild-KbIntelligenceIndex.ps1'), @'
param([string]$SharedSkillsRoot, [switch]$AllowMaskDegraded)
$root = Split-Path -Parent $PSScriptRoot
Add-Content -LiteralPath (Join-Path $root 'rebuild.log') -Value 'x'
$swap = Join-Path $root 'swap.txt'
if (Test-Path -LiteralPath $swap) {
    try { [IO.File]::WriteAllText([IO.File]::ReadAllText($swap).Trim(), 'trocado'); $r = 'trocou' } catch { $r = 'recusado' }
    [IO.File]::WriteAllText((Join-Path $root 'swap.result'), $r)
}
$fail = Join-Path $root 'fail.txt'
if (Test-Path -LiteralPath $fail) { exit ([int][IO.File]::ReadAllText($fail)) }
exit 0
'@, $utf8)
        return [pscustomobject]@{
            Root = $root; Inbox = Join-Path $root 'XpzExportadosParaSincronizacao'; Archive = Join-Path $root 'XpzJaSincronizados'
            Legacy = Join-Path $root 'XpzExportadosPelaIDE'; Acervo = Join-Path $root 'ObjetosDaKbEmXml'
        }
    }

    function Invoke-Update {
        param($Kb, [string]$InputPath, [string[]]$Extra = @())
        $errPath = Join-Path $tempRoot ([guid]::NewGuid().ToString('N') + '.err')
        $out = & pwsh -NoProfile -File (Join-Path $Kb.Root 'scripts\Update-DemoKbFromXpz.ps1') -InputPath $InputPath -SharedSkillsRoot $skillsRoot -NoGitSummary @Extra 2>$errPath
        $code = $LASTEXITCODE
        $rebuildLog = Join-Path $Kb.Root 'rebuild.log'
        $rebuilds = 0
        if (Test-Path -LiteralPath $rebuildLog) { $rebuilds = @([IO.File]::ReadAllLines($rebuildLog)).Count }
        return [pscustomobject]@{ ExitCode = $code; StdOut = (@($out) -join "`n"); StdErr = [IO.File]::ReadAllText($errPath); Rebuilds = $rebuilds }
    }

    # Conferencia full: chama o Update em processo, sem -SharedSkillsRoot; o caminho vem fixado na copia.
    function Invoke-FullCheck {
        param($Kb, [string]$InputPath)
        $updatePath = Join-Path $Kb.Root 'scripts\Update-DemoKbFromXpz.ps1'
        $updateText = [IO.File]::ReadAllText($updatePath).Replace('C:\CAMINHO\PARA\GeneXus-XPZ-Skills', $skillsRoot)
        [IO.File]::WriteAllText($updatePath, $updateText, $utf8)
        $errPath = Join-Path $tempRoot ([guid]::NewGuid().ToString('N') + '.err')
        $out = & pwsh -NoProfile -File (Join-Path $Kb.Root 'scripts\Test-DemoKbFullSnapshot.ps1') -InputPath $InputPath 2>$errPath
        return [pscustomobject]@{ ExitCode = $LASTEXITCODE; StdOut = (@($out) -join "`n"); StdErr = [IO.File]::ReadAllText($errPath) }
    }

    function Get-Xpz { param([string]$Folder) return @(Get-ChildItem -LiteralPath $Folder -Filter '*.xpz' -File -Recurse | ForEach-Object Name | Sort-Object) }
    function Get-Entry {
        param($Kb, [string]$Sha)
        return Read-XpzSyncLedgerEntry -Path (Join-Path $Kb.Archive ".registro\$Sha.json")
    }

    # --- Migracao: plano nao altera; aplicar preserva tudo; repetir nao muda nada; colisao preserva ambas.
    $mig = New-TestKb -Name 'mig' -WithoutAreas
    [void][IO.Directory]::CreateDirectory((Join-Path $mig.Legacy 'sub'))
    [IO.File]::WriteAllText((Join-Path $mig.Legacy 'processado_a.xpz'), 'a')
    [IO.File]::WriteAllText((Join-Path $mig.Legacy 'sub\b.xpz'), 'b')
    $plan = Invoke-XpzTransferAreaMigration -ParallelKbRoot $mig.Root
    Assert-Cycle ($plan.Status -eq 'planned' -and (Test-Path $mig.Legacy) -and -not (Test-Path $mig.Archive)) 'plano de migracao nao pode alterar pastas'
    Assert-Cycle (($plan.NextSteps -join ' ') -match '2 arquivo') 'plano deveria informar a premissa para a pasta inteira'
    Assert-Cycle ((Invoke-XpzTransferAreaMigration -ParallelKbRoot $mig.Root -Apply).Status -eq 'applied') 'migracao deveria ser aplicada sem triagem por prefixo'
    Assert-Cycle (-not (Test-Path $mig.Legacy) -and [IO.File]::ReadAllText((Join-Path $mig.Archive 'sub\b.xpz')) -eq 'b' -and (Test-Path (Join-Path $mig.Archive 'processado_a.xpz'))) 'nomes, subpastas e conteudo deveriam ser preservados'
    Assert-Cycle ((Test-Path (Join-Path $mig.Inbox '.gitkeep')) -and (Test-Path (Join-Path $mig.Archive '.gitkeep'))) 'as duas areas deveriam ter .gitkeep'
    Assert-Cycle ((Invoke-XpzTransferAreaMigration -ParallelKbRoot $mig.Root -Apply).Status -eq 'up-to-date') 'repetir o setup nao deveria ter acao'
    [void][IO.Directory]::CreateDirectory($mig.Legacy)
    [IO.File]::WriteAllText((Join-Path $mig.Legacy 'novo.xpz'), 'n')
    $recreated = Get-XpzTransferAreaState -ParallelKbRoot $mig.Root
    Assert-Cycle ($recreated.Ready -and $recreated.Notice -match '1 arquivo') 'pasta antiga recriada deveria so avisar'
    [IO.Directory]::Delete($mig.Inbox, $true)
    Assert-Cycle ((Invoke-XpzTransferAreaMigration -ParallelKbRoot $mig.Root -Apply).Status -eq 'collision') 'legada + arquivo sem entrada deveria ser colisao'
    Assert-Cycle ((Test-Path (Join-Path $mig.Legacy 'novo.xpz')) -and (Test-Path (Join-Path $mig.Archive 'processado_a.xpz')) -and -not (Test-Path $mig.Inbox)) 'colisao deveria preservar as duas pastas'

    # --- Areas criadas a mao (.gitkeep junto com o .gitignore) antes da migracao: colisao, nunca up-to-date.
    $manual = New-TestKb -Name 'manual'
    foreach ($area in @($manual.Inbox, $manual.Archive)) { [IO.File]::WriteAllText((Join-Path $area '.gitkeep'), '') }
    [void][IO.Directory]::CreateDirectory($manual.Legacy)
    [IO.File]::WriteAllText((Join-Path $manual.Legacy '.gitkeep'), '')
    Assert-Cycle ((Get-XpzTransferAreaState -ParallelKbRoot $manual.Root).Ready) 'pasta antiga sem arquivos nao deveria bloquear'
    $old = Join-Path $manual.Legacy 'velho.xpz'
    [IO.File]::WriteAllText($old, 'v')
    $stopped = Invoke-XpzTransferAreaMigration -ParallelKbRoot $manual.Root -Apply
    Assert-Cycle ($stopped.Status -eq 'collision' -and (Test-Path $old)) "areas criadas a mao com a antiga ocupada deveriam dar colisao; obtido $($stopped.Status)"
    # Saida decidida com o usuario: retirar a area vazia e migrar.
    [IO.Directory]::Delete($manual.Archive, $true)
    Assert-Cycle ((Invoke-XpzTransferAreaMigration -ParallelKbRoot $manual.Root -Apply).Status -eq 'applied' -and (Test-Path (Join-Path $manual.Archive 'velho.xpz'))) 'sem a area vazia, a migracao deveria ser aplicada'

    # --- .gitignore: "*.xpz" sozinho deixaria o registro .json do sync aparecer no Git.
    $ign = New-TestKb -Name 'ign'
    & git -C $ign.Root init -q 2>$null
    $ignorePath = Join-Path $ign.Root '.gitignore'
    [IO.File]::WriteAllText($ignorePath, "*.xpz`n")
    Assert-Cycle ((Get-XpzTransferAreaGitIgnoreState -ParallelKbRoot $ign.Root) -eq 'pending') 'so *.xpz nao cobre o registro do sync'
    [IO.File]::WriteAllText($ignorePath, "*.xpz`nXpzExportadosParaSincronizacao/*`n!XpzExportadosParaSincronizacao/.gitkeep`nXpzJaSincronizados/*`n!XpzJaSincronizados/.gitkeep`n")
    Assert-Cycle ((Get-XpzTransferAreaGitIgnoreState -ParallelKbRoot $ign.Root) -eq 'ok') 'as linhas propostas deveriam bastar'

    # --- Precondicao: falta de uma pasta para o sync sem criar nada nem tocar no acervo.
    $pre = New-TestKb -Name 'pre' -WithoutAreas
    [void][IO.Directory]::CreateDirectory($pre.Inbox)
    New-TestXpz -Path (Join-Path $pre.Inbox 'a.xpz')
    $r = Invoke-Update $pre (Join-Path $pre.Inbox 'a.xpz')
    Assert-Cycle ($r.ExitCode -eq 10 -and $r.StdOut -eq '' -and $r.StdErr -match 'AUDIT_REQUIRED: pasta XpzJaSincronizados ausente') 'sync sem uma das areas deveria pedir auditoria' $r
    $r = Invoke-FullCheck $pre (Join-Path $pre.Inbox 'a.xpz')
    Assert-Cycle ($r.ExitCode -eq 10 -and $r.StdOut -eq '' -and $r.StdErr -match 'AUDIT_REQUIRED') 'conferencia full deveria repassar a parada do sync' $r
    Assert-Cycle (-not (Test-Path $pre.Archive) -and @(Get-ChildItem $pre.Acervo -Recurse -File).Count -eq 0) 'consumidor nao pode criar area nem materializar'

    # --- Publicacao direta: recusa incompleto e nome ocupado.
    $kb = New-TestKb -Name 'kb'
    $ready = Join-Path $tempRoot 'a.xpz'
    New-TestXpz -Path $ready
    $truncated = Join-Path $tempRoot 'cortado.xpz'
    [IO.File]::WriteAllBytes($truncated, [byte[]]([IO.File]::ReadAllBytes($ready) | Select-Object -First 80))
    foreach ($bad in @($truncated, (Join-Path $kb.Root 'nao-existe.xpz'))) {
        $refused = $false
        try { [void](Publish-XpzForSync -ParallelKbRoot $kb.Root -XpzPath $bad) } catch { $refused = $_.Exception.Message -match '^BLOCK' }
        Assert-Cycle $refused "publicacao deveria recusar $bad"
    }
    $published = Publish-XpzForSync -ParallelKbRoot $kb.Root -XpzPath $ready
    $refused = $false
    try { [void](Publish-XpzForSync -ParallelKbRoot $kb.Root -XpzPath $ready) } catch { $refused = $_.Exception.Message -match 'ja existe na entrada' }
    Assert-Cycle ($refused -and (Test-Path $ready) -and @(Get-ChildItem $kb.Inbox -File -Force | Where-Object Name -ne '.gitkeep').Count -eq 1) 'publicar nao sobrescreve, mantem a origem e nao deixa residuo'

    # --- Conferencia nao move; sync arquiva; tentativa de troca durante o sync e recusada pelo Windows.
    $r = Invoke-Update $kb $published.Path @('-VerifyOnly')
    Assert-Cycle ((Test-Path $published.Path) -and $null -eq (Get-Entry $kb $published.Sha256) -and $r.Rebuilds -eq 0) 'VerifyOnly nao pode mover nem registrar' $r
    $r = Invoke-FullCheck $kb $published.Path
    Assert-Cycle ($r.ExitCode -eq 1 -and (Test-Path $published.Path)) 'conferencia full com divergencia deveria falhar sem mover' $r
    [IO.File]::WriteAllText((Join-Path $kb.Root 'swap.txt'), $published.Path)
    $r = Invoke-Update $kb $published.Path
    [IO.File]::Delete((Join-Path $kb.Root 'swap.txt'))
    Assert-Cycle ($r.ExitCode -eq 0 -and ($r.StdOut | ConvertFrom-Json).Created -eq 1 -and @($r.StdOut -split "`n").Count -eq 1) 'primeira carga deveria criar o objeto e manter stdout com uma linha JSON' $r
    Assert-Cycle ($r.StdErr -match 'ARCHIVE_STATUS: archived' -and @(Get-Xpz $kb.Inbox).Count -eq 0 -and (Get-Xpz $kb.Archive) -contains 'a.xpz') 'consumido deveria ir para o arquivo' $r
    Assert-Cycle ([IO.File]::ReadAllText((Join-Path $kb.Root 'swap.result')) -eq 'recusado') 'o XPZ em uso pelo sync nao pode ser trocado'
    Assert-Cycle ((Get-Entry $kb $published.Sha256).state -eq 'archived') 'registro deveria terminar em archived'

    $r = Invoke-FullCheck $kb $ready
    Assert-Cycle ($r.ExitCode -eq 0 -and ($r.StdOut | ConvertFrom-Json).FullSnapshotMissing -eq 0) 'conferencia full igual ao acervo deveria sair com 0' $r

    # --- Mesmo nome, conteudo novo: sufixo numerico, sem sobrescrever.
    $inboxA = Join-Path $kb.Inbox 'a.xpz'
    New-TestXpz -Path $inboxA -LastUpdate '2026-02-01T00:00:00.0000000Z' -Description 'v2'
    $r = Invoke-Update $kb $inboxA
    Assert-Cycle ($r.ExitCode -eq 0 -and (Get-Xpz $kb.Archive) -contains 'a.xpz' -and (Get-Xpz $kb.Archive) -contains 'a_2.xpz') 'nome repetido deveria receber sufixo' $r

    # --- Conteudo ja arquivado volta a entrada: preserva as duas copias ate a decisao.
    Copy-Item -LiteralPath (Join-Path $kb.Archive 'a_2.xpz') -Destination $inboxA
    $before = $r.Rebuilds
    $r = Invoke-Update $kb $inboxA
    Assert-Cycle ($r.ExitCode -eq 13 -and $r.StdOut -eq '' -and $r.Rebuilds -eq $before -and (Test-Path $inboxA) -and $r.StdErr -match 'duas copias foram preservadas') 'copia identica deveria aguardar decisao' $r
    $r = Invoke-Update $kb $inboxA @('-PendingDecision', 'archive')
    Assert-Cycle ($r.ExitCode -eq 0 -and $r.Rebuilds -eq $before -and -not (Test-Path $inboxA)) 'decisao archive deveria so mover' $r

    # --- lastUpdate mais antigo: sync OK, XPZ fica, item listado, nova chamada espera.
    $old = Join-Path $kb.Inbox 'velho.xpz'
    New-TestXpz -Path $old -LastUpdate '2025-01-01T00:00:00.0000000Z' -Description 'velho'
    $r = Invoke-Update $kb $old
    Assert-Cycle ($r.ExitCode -eq 0 -and (Test-Path $old) -and $r.StdErr -match 'awaiting-decision; 1 item\(ns\).*Gamma') 'item mais antigo deveria aguardar decisao' $r
    $count = $r.Rebuilds
    $r = Invoke-Update $kb $old @('-Automatic')
    Assert-Cycle ($r.ExitCode -eq 13 -and $r.Rebuilds -eq $count -and (Test-Path $old)) 'pendencia nao pode voltar ao consumo automatico' $r
    $r = Invoke-Update $kb $old @('-PendingDecision', 'archive')
    Assert-Cycle ($r.ExitCode -eq 0 -and $r.Rebuilds -eq $count -and (Get-Xpz $kb.Archive) -contains 'velho.xpz') 'decisao archive deveria arquivar sem sync' $r

    $empty = Join-Path $kb.Inbox 'vazio.xpz'
    New-TestXpz -Path $empty -Empty
    $r = Invoke-Update $kb $empty
    Assert-Cycle ((Test-Path $empty) -and $r.StdErr -match 'pacote sem objetos exportaveis') 'pacote vazio nao pode ser arquivado sozinho' $r
    [IO.File]::Delete($empty)

    # --- Falha no indice: XML gravado, XPZ fica; monitor nao insiste; chamada explicita refaz e arquiva.
    $f = Join-Path $kb.Inbox 'falha.xpz'
    New-TestXpz -Path $f -Name 'Delta'
    [IO.File]::WriteAllText((Join-Path $kb.Root 'fail.txt'), '8')
    $r = Invoke-Update $kb $f
    Assert-Cycle ($r.ExitCode -ne 0 -and (Test-Path $f) -and $r.StdErr -match 'ARCHIVE_STATUS: failed') 'indice falho deveria manter o XPZ na entrada' $r
    [IO.File]::Delete((Join-Path $kb.Root 'fail.txt'))
    $count = $r.Rebuilds
    $r = Invoke-Update $kb $f @('-Automatic')
    Assert-Cycle ($r.ExitCode -eq 13 -and $r.Rebuilds -eq $count) 'monitor nao pode repetir conteudo que falhou' $r
    $r = Invoke-Update $kb $f
    Assert-Cycle ($r.ExitCode -eq 0 -and $r.Rebuilds -eq ($count + 1) -and (Get-Xpz $kb.Archive) -contains 'falha.xpz') 'chamada explicita deveria refazer e arquivar' $r

    # --- Retomadas: processo morto antes do resultado; morto antes e depois do movimento.
    $i = Join-Path $kb.Inbox 'interrompido.xpz'
    New-TestXpz -Path $i -Name 'Epsilon'
    $killed = Open-XpzSyncSession -ParallelKbRoot $kb.Root -InputPath $i
    Assert-Cycle ($killed.Proceed -and (Get-Entry $kb $killed.Sha256).state -eq 'in-progress') 'tentativa deveria estar registrada antes do motor'
    $busy = Invoke-Update $kb $i
    Assert-Cycle ($busy.ExitCode -eq 12 -and $busy.StdErr -match 'SYNC_BUSY') 'segundo sync simultaneo deveria ser recusado' $busy
    Close-XpzSyncSession -Session $killed
    $r = Invoke-Update $kb $i @('-Automatic')
    Assert-Cycle ($r.ExitCode -eq 13 -and (Test-Path $i)) 'interrompido e inconclusivo para o monitor' $r

    $killed = Open-XpzSyncSession -ParallelKbRoot $kb.Root -InputPath $i
    $target = Join-Path $kb.Archive 'interrompido.xpz'
    Write-XpzSyncLedgerEntry -Session $killed -State 'archive-pending' -Reason 'teste' -DestinationPath $target
    Close-XpzSyncSession -Session $killed
    $count = $r.Rebuilds
    $r = Invoke-Update $kb $i
    Assert-Cycle ($r.ExitCode -eq 0 -and $r.Rebuilds -eq $count -and (Test-Path $target) -and -not (Test-Path $i)) 'com sync concluido, retomar so o movimento' $r
    Write-XpzSyncLedgerEntry -Session $killed -State 'archive-pending' -Reason 'teste' -DestinationPath $target
    $r = Invoke-Update $kb $i
    Assert-Cycle ($r.ExitCode -eq 0 -and $r.Rebuilds -eq $count -and (Get-Entry $kb $killed.Sha256).state -eq 'archived') 'ja no destino deveria ser confirmado pelo conteudo' $r
    $r = Invoke-Update $kb (Join-Path $kb.Inbox 'nunca-existiu.xpz')
    Assert-Cycle ($r.ExitCode -eq 1 -and $r.StdErr -match 'INPUT_NOT_FOUND') 'entrada desconhecida deveria falhar' $r

    # --- Conteudo trocado depois da identidade (trava do arquivo perdida): o novo fica na entrada.
    $t = Join-Path $kb.Inbox 'troca.xpz'
    New-TestXpz -Path $t -Name 'Zeta'
    $swapped = Open-XpzSyncSession -ParallelKbRoot $kb.Root -InputPath $t
    $swapped.Stream.Dispose()
    [IO.File]::WriteAllText($t, 'conteudo novo')
    Complete-XpzSyncSession -Session $swapped -Result ([pscustomobject]@{ PackageHasExportedItems = $true; SkippedOlderLastUpdate = 0; ExpectedMissingCount = $null })
    Close-XpzSyncSession -Session $swapped
    Assert-Cycle ($swapped.ArchiveStatus -eq 'content-changed' -and [IO.File]::ReadAllText($t) -eq 'conteudo novo' -and (Get-Xpz $kb.Archive) -notcontains 'troca.xpz') 'conteudo trocado nao pode ser arquivado'
    [IO.File]::Delete($t)

    # --- Nas duas gravacoes de archive-pending (antes de soltar o arquivo e ja preso para mover): nem escrita, nem exclusao, nem rename.
    New-TestXpz -Path $t -Name 'Zeta'
    $sha = Get-XpzFileSha256 -Path $t
    $pinned = Open-XpzSyncSession -ParallelKbRoot $kb.Root -InputPath $t
    $attempts = [System.Collections.Generic.List[string]]::new()
    $realLedger = ${function:Write-XpzSyncLedgerEntry}
    function Write-XpzSyncLedgerEntry {
        param($Session, [string]$State, [string]$Reason, [string[]]$Items = @(), [string]$DestinationPath)
        if ($State -eq 'archive-pending') {
            foreach ($attack in @({ [IO.File]::WriteAllText($t, 'trocado') }, { [IO.File]::Delete($t) }, { [IO.File]::Move($t, "$t.fora") })) {
                try { & $attack; $attempts.Add('passou') } catch { $attempts.Add('recusado') }
            }
        }
        & $realLedger @PSBoundParameters
    }
    try {
        Complete-XpzSyncSession -Session $pinned -Result ([pscustomobject]@{ PackageHasExportedItems = $true; SkippedOlderLastUpdate = 0; ExpectedMissingCount = $null })
    } finally {
        Remove-Item -LiteralPath Function:\Write-XpzSyncLedgerEntry
        ${function:Write-XpzSyncLedgerEntry} = $realLedger
        Close-XpzSyncSession -Session $pinned
    }
    Assert-Cycle (($attempts -join ',') -eq ((@('recusado') * 6) -join ',')) "arquivo deveria ficar preso ate o fim do movimento; obtido $($attempts -join ',')"
    Assert-Cycle ($pinned.ArchiveStatus -eq 'archived' -and -not (Test-Path $t) -and (Get-XpzFileSha256 -Path (Join-Path $kb.Archive 'troca.xpz')) -eq $sha) "o arquivo sincronizado deveria ser o arquivado; mensagens: $($pinned.Messages -join ' | ')"

    # --- Outro programa lendo o XPZ impede mover: o registro diz que so falta mover, e repetir nao refaz o sync.
    foreach ($retryArguments in @(@(), @('-Automatic'))) {
        $o = Join-Path $kb.Inbox "aberto$($retryArguments.Count).xpz"
        New-TestXpz -Path $o -Name "Aberto$($retryArguments.Count)"
        $sha = Get-XpzFileSha256 -Path $o
        $reader = [IO.File]::Open($o, 'Open', 'Read', 'Read')
        try { $r = Invoke-Update $kb $o } finally { $reader.Dispose() }
        Assert-Cycle ($r.ExitCode -eq 0 -and (Test-Path $o) -and $r.StdErr -match 'ARCHIVE_STATUS: archive-pending') 'arquivo aberto por outro programa deveria deixar so o movimento pendente' $r
        Assert-Cycle ((Get-Entry $kb $sha).state -eq 'archive-pending') 'o registro deveria dizer que so falta mover' $r
        $count = $r.Rebuilds
        $r = Invoke-Update $kb $o $retryArguments
        Assert-Cycle ($r.ExitCode -eq 0 -and $r.Rebuilds -eq $count -and -not (Test-Path $o) -and (Get-Entry $kb $sha).state -eq 'archived') 'repetir deveria retomar so o movimento' $r
    }

    # --- Se nem esse registro puder ser gravado, a mensagem nao promete retomar so o movimento.
    $u = Join-Path $kb.Inbox 'sem-registro.xpz'
    New-TestXpz -Path $u -Name 'SemRegistro'
    $unrecorded = Open-XpzSyncSession -ParallelKbRoot $kb.Root -InputPath $u
    [IO.File]::SetAttributes($unrecorded.LedgerPath, 'ReadOnly')
    Complete-XpzSyncSession -Session $unrecorded -Result ([pscustomobject]@{ PackageHasExportedItems = $true; SkippedOlderLastUpdate = 0; ExpectedMissingCount = $null })
    Close-XpzSyncSession -Session $unrecorded
    [IO.File]::SetAttributes($unrecorded.LedgerPath, 'Normal')
    Assert-Cycle ($unrecorded.ArchiveStatus -eq 'unrecorded' -and (Test-Path $u) -and ($unrecorded.Messages -join ' ') -notmatch 'retoma so o movimento') "registro falho deveria sair como unrecorded; mensagens: $($unrecorded.Messages -join ' | ')"
    [IO.File]::Delete($u)

    # --- Escrita em andamento; mascara degradada; XPZ externo; pedido com o caminho antigo.
    $w = Join-Path $kb.Inbox 'escrevendo.xpz'
    New-TestXpz -Path $w -Name 'Eta'
    $writer = [IO.File]::Open($w, 'Open', 'Write', 'ReadWrite')
    try { $r = Invoke-Update $kb $w } finally { $writer.Dispose() }
    Assert-Cycle ($r.ExitCode -eq 14 -and $r.StdErr -match 'INPUT_IN_USE') 'XPZ ainda em escrita nao pode ser consumido' $r
    $r = Invoke-Update $kb $w @('-AllowMaskDegraded')
    Assert-Cycle ($r.ExitCode -eq 0 -and (Test-Path $w) -and $r.StdErr -match 'mascara de Source degradada') 'indice degradado ou ilegivel deveria manter o XPZ na entrada' $r

    $external = Join-Path $tempRoot 'externo.xpz'
    New-TestXpz -Path $external -Name 'Theta'
    $r = Invoke-Update $kb $external
    Assert-Cycle ($r.ExitCode -eq 0 -and (Test-Path $external) -and $r.StdErr -notmatch 'ARCHIVE_STATUS') 'XPZ externo mantem o comportamento anterior' $r
    $r = Invoke-Update $kb (Join-Path $kb.Legacy 'falha.xpz')
    Assert-Cycle ($r.ExitCode -eq 0 -and $r.StdErr -match 'caminho renomeado' -and (Get-Xpz $kb.Archive) -contains 'falha.xpz') 'pedido com o caminho antigo deveria usar o arquivo renomeado' $r

    # --- Erro na abertura ou no encerramento: nada fica preso no PowerShell que continua aberto.
    function Get-LockProbe {
        # Outro processo tenta abrir a sessao: a trava pertence a thread que a pegou.
        param($Kb)
        $probe = { param($Library, $Root, $File) . $Library; $s = Open-XpzSyncSession -ParallelKbRoot $Root -InputPath $File -LockTimeoutMilliseconds 400; "$($s.ExitCode)"; Close-XpzSyncSession -Session $s }
        return (& pwsh -NoProfile -Command $probe -args (Join-Path $PSScriptRoot 'XpzProtectedAreaSupport.ps1'), $Kb.Root, $external)
    }
    $lock = New-TestKb -Name 'trava'
    $message = ''
    try { [void](Open-XpzSyncSession -ParallelKbRoot $lock.Root -InputPath $external -PendingDecision archive) } catch { $message = $_.Exception.Message }
    Assert-Cycle ($message -match '-PendingDecision so vale') "a mensagem de validacao deveria ser mantida; obtida '$message'"
    Assert-Cycle ((Get-LockProbe $lock) -eq '0') 'decisao recusada nao pode deixar a trava presa'

    $ledgerFolder = Join-Path $lock.Archive '.registro'
    $l = Join-Path $lock.Inbox 'registro.xpz'
    New-TestXpz -Path $l -Name 'Iota'
    [IO.File]::WriteAllText($ledgerFolder, 'arquivo no lugar da pasta')
    $threw = $false
    try { [void](Open-XpzSyncSession -ParallelKbRoot $lock.Root -InputPath $l) } catch { $threw = $true }
    Assert-Cycle $threw 'registro impossivel deveria impedir o sync'
    $writable = $true
    try { [IO.File]::Open($l, 'Open', 'ReadWrite', 'None').Dispose() } catch { $writable = $false }
    Assert-Cycle ($writable -and (Get-LockProbe $lock) -eq '0') 'falha ao registrar nao pode deixar o XPZ nem a trava presos'
    [IO.File]::Delete($ledgerFolder)

    $failing = Open-XpzSyncSession -ParallelKbRoot $lock.Root -InputPath $l
    [IO.File]::SetAttributes($failing.LedgerPath, 'ReadOnly')
    $message = ''
    try {
        try { throw 'erro original do sync' } finally { Close-XpzSyncSession -Session $failing -FailureMessage 'erro original do sync' }
    } catch { $message = $_.Exception.Message }
    [IO.File]::SetAttributes($failing.LedgerPath, 'Normal')
    Assert-Cycle ($message -eq 'erro original do sync') "falha ao registrar nao pode esconder o erro do sync; obtido '$message'"
    Assert-Cycle ($failing.ArchiveStatus -eq 'failed' -and ($failing.Messages -join ' ') -match 'registro local falhou') 'a falha do registro deveria ser informada'
    Assert-Cycle ((Get-LockProbe $lock) -eq '0') 'encerramento com registro falho deveria soltar a trava'

    Write-Output 'XPZ_SYNC_KB_METADATA_SELFTEST_OK'
    exit 0
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
