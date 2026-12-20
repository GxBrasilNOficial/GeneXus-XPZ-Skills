#requires -Version 7.4

<#
.SYNOPSIS
    Self-test do gate de troca de GUID de Item/LevelInfo em SDT no Sync-GeneXusXpzToXml.ps1.

.DESCRIPTION
    Exercita o motor por PROCESSO FILHO (pwsh -File), capturando stdout/stderr/exit separados.
    Cobre:
      1. SDT existente sem troca de GUID -> sync normal atualiza, status clean;
      2. troca de GUID em LevelInfo raiz, Item raiz, Item de Level aninhado, com adicao e
         remocao sem troca -> bloqueio antes de metadata/XML; stdout JSON parseavel; relatorio
         com os pares antigos/novos; stderr com SDT_GUID_CHURN e o marcador de bloqueio;
      3. autorizacao explicita exata cobrindo todos os pares -> sync aplica e atualiza;
      4. autorizacao incompleta -> bloqueia;
      5. autorizacao com entrada sobrando -> bloqueia;
      6. autorizacao invalida (kind incorreto) -> bloqueia;
      7. -VerifyOnly com troca -> bloqueia, nao grava XML nem metadata;
      8. SDT novo sem baseline no acervo -> cria normalmente, sem bloqueio;
      9. adicao/remocao de itens sem troca de GUIDs existentes -> atualiza sem bloqueio;
      10. rename por GUID com itens preservados (-FullSnapshot) -> renomeia sem bloqueio;
      11. baseline SDT ilegivel no acervo -> bloqueia por falha de confianca da comparacao;
      12. pacote com lastUpdate mais antigo que o acervo e troca de GUID -> nao bloqueia; o item
          sai como skipped-older-lastUpdate e o arquivo nao muda;
      13. lastUpdate igual ao do acervo e troca de GUID -> bloqueia (a gravacao ocorreria);
      14. acervo com SDT legado GeneXus 9 (guid="") nao bloqueia SDT moderno novo;
      15. pacote legado com StructureDataType (SDT) sincroniza duas vezes sem bloquear pelo
          guid="" do envelope legado;
      16. baseline SDT truncado depois da raiz legivel -> bloqueia como ilegivel (leitura
          integral do XML), mesmo sem ser o SDT do pacote;
      17. SDT moderno no pacote com guid de objeto vazio ou atributo guid ausente -> bloqueia
          com issue de identidade, sem gravar nem alterar o acervo;
      18. baseline SDT danificado com o mesmo nome do SDT do pacote -> bloqueio preserva JSON
          no stdout, relatorio com issues, marcador de stderr e erro BLOCK:; contadores da
          verificacao nao executada saem null, nao zero (tambem com -VerifyOnly -FullSnapshot);
      19. rename de SDT sob -VerifyOnly -FullSnapshot: sem troca conta o residuo; com troca,
          RenameResidualsDetected e Renames saem null (busca nao executada);
      20. mensagem BLOCK conforme o motivo: troca aponta Items e autorizacao; problema de leitura
          aponta Issues e nao sugere o parametro, mesmo com a troca autorizada.
      21. caminho relativo de autorizacao resolve pela localizacao do PowerShell quando o CWD
          do processo diverge.

    Token de sucesso no stdout + exit 0: GENEXUS_XPZ_SYNC_SDT_ITEM_GUID_CHURN_SELFTEST_OK
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptsRoot = Split-Path -Parent $PSCommandPath
$syncScript = Join-Path $scriptsRoot 'Sync-GeneXusXpzToXml.ps1'
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-sync-sdt-guid-churn-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
[void](New-Item -ItemType Directory -Path $tempRoot -Force)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Utf8 {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function New-SdtObjectXml {
    param(
        [AllowEmptyString()][Parameter(Mandatory = $true)][string]$ObjectGuid,
        [Parameter(Mandatory = $true)][string]$ObjectName,
        [Parameter(Mandatory = $true)][string]$LastUpdate,
        [Parameter(Mandatory = $true)][string]$RootInfoGuid,
        [Parameter(Mandatory = $true)][string]$CampoAGuid,
        [Parameter(Mandatory = $true)][string]$GrupoInfoGuid,
        [Parameter(Mandatory = $true)][string]$SubCampoGuid,
        [string]$CampoAntigoGuid = '',
        [string]$CampoNovoGuid = ''
    )

    $extra = ''
    if (-not [string]::IsNullOrWhiteSpace($CampoAntigoGuid)) {
        $extra += "<Item guid=`"$CampoAntigoGuid`" name=`"CampoAntigo`" type=`"f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3`"><Properties /></Item>"
    }
    if (-not [string]::IsNullOrWhiteSpace($CampoNovoGuid)) {
        $extra += "<Item guid=`"$CampoNovoGuid`" name=`"CampoNovo`" type=`"f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3`"><Properties /></Item>"
    }

    return @"
<?xml version="1.0" encoding="utf-8"?>
<Object lastUpdate="$LastUpdate" guid="$ObjectGuid" name="$ObjectName" type="447527b5-9210-4523-898b-5dccb17be60a" description="$ObjectName">
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="$ObjectName">
      <LevelInfo guid="$RootInfoGuid" name="$ObjectName" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3">
        <Properties />
      </LevelInfo>
      <Item guid="$CampoAGuid" name="CampoA" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3">
        <Properties />
      </Item>
      <Level Name="Grupo">
        <LevelInfo guid="$GrupoInfoGuid" name="Grupo" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3">
          <Properties />
        </LevelInfo>
        <Item guid="$SubCampoGuid" name="SubCampo" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3">
          <Properties />
        </Item>
      </Level>
      $extra
    </Level>
  </Part>
</Object>
"@
}

function New-PackageFile {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$ObjectXml)
    $innerXml = $ObjectXml -replace '(?s)^\s*<\?xml[^>]*\?>\s*', ''
    $content = @"
<?xml version="1.0" encoding="utf-8"?>
<ExportFile>
  <Objects>
$innerXml
  </Objects>
</ExportFile>
"@
    Write-Utf8 -Path $Path -Content $content
}

function Write-BaselineSdt {
    param([Parameter(Mandatory = $true)][string]$DestinationRoot, [Parameter(Mandatory = $true)][string]$FileName, [Parameter(Mandatory = $true)][string]$ObjectXml)
    $sdtDir = Join-Path $DestinationRoot 'SDT'
    [void](New-Item -ItemType Directory -Path $sdtDir -Force)
    $path = Join-Path $sdtDir ($FileName + '.xml')
    Write-Utf8 -Path $path -Content $ObjectXml
    return $path
}

function New-CaseRoot {
    param([Parameter(Mandatory = $true)][string]$Name)
    $root = Join-Path $tempRoot $Name
    [void](New-Item -ItemType Directory -Path $root -Force)
    return $root
}

function Invoke-Sync {
    param([Parameter(Mandatory = $true)][string[]]$SyncArgs)
    $errFile = [System.IO.Path]::GetTempFileName()
    try {
        $allArgs = @('-NoProfile', '-File', $syncScript) + $SyncArgs
        $stdout = & pwsh @allArgs 2>$errFile
        $exitCode = $LASTEXITCODE
        $stderr = Get-Content -LiteralPath $errFile -Raw -ErrorAction SilentlyContinue
    } finally {
        Remove-Item -LiteralPath $errFile -Force -ErrorAction SilentlyContinue
    }
    $stdoutText = [string]($stdout | Out-String)
    $summary = $null
    $lines = @($stdoutText -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($lines.Count -gt 0) {
        try { $summary = $lines[-1] | ConvertFrom-Json } catch { $summary = $null }
    }
    return [pscustomobject]@{
        ExitCode = $exitCode
        StdOut = $stdoutText
        StdErr = [string]$stderr
        Summary = $summary
    }
}

function New-ApprovalFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [AllowEmptyCollection()][object[]]$Changes = @(),
        [string]$Kind = 'sdt-item-guid-churn-approvals'
    )
    $payload = [pscustomobject]@{
        kind = $Kind
        schemaVersion = 1
        changes = @($Changes)
    }
    Write-Utf8 -Path $Path -Content ($payload | ConvertTo-Json -Depth 8)
}

function New-Change {
    param(
        [Parameter(Mandatory = $true)][string]$ObjectGuid,
        [Parameter(Mandatory = $true)][string]$ElementKind,
        [AllowEmptyString()][string]$GroupPath,
        [Parameter(Mandatory = $true)][string]$ElementName,
        [Parameter(Mandatory = $true)][string]$OldGuid,
        [Parameter(Mandatory = $true)][string]$NewGuid
    )
    return [pscustomobject]@{
        objectGuid = $ObjectGuid
        elementKind = $ElementKind
        groupPath = $GroupPath
        elementName = $ElementName
        oldGuid = $OldGuid
        newGuid = $NewGuid
    }
}

$failures = New-Object System.Collections.Generic.List[string]
function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { $script:failures.Add($Message) | Out-Null }
}

$objGuid = 'aaaaaaaa-1111-4111-8111-111111111111'
$objGuidNovo = 'bbbbbbbb-2222-4222-8222-222222222222'
$rootInfoOld = '10000000-0000-4000-8000-000000000001'
$rootInfoNew = '10000000-0000-4000-8000-000000000011'
$campoAOld = '20000000-0000-4000-8000-000000000002'
$campoANew = '20000000-0000-4000-8000-000000000012'
$grupoInfo = '30000000-0000-4000-8000-000000000003'
$subCampoOld = '40000000-0000-4000-8000-000000000004'
$subCampoNew = '40000000-0000-4000-8000-000000000014'
$campoAntigo = '50000000-0000-4000-8000-000000000005'
$campoNovo = '60000000-0000-4000-8000-000000000006'
$fantasmaOld = '70000000-0000-4000-8000-000000000007'
$fantasmaNew = '70000000-0000-4000-8000-000000000017'

try {
    # --- Caso 1: SDT existente, mesmos GUIDs internos -> atualiza sem bloqueio ---
    $w = New-CaseRoot -Name 'clean'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -eq 0) "Caso1: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary) 'Caso1: Summary ausente no stdout.'
    Assert ($null -ne $r.Summary -and $r.Summary.Updated -eq 1) 'Caso1: Updated deveria ser 1.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso1: status deveria ser clean.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $false) 'Caso1: nao deveria bloquear.'
    Assert ((Get-Content -LiteralPath $baselinePath -Raw) -match '2026-02-01') 'Caso1: acervo deveria ter sido atualizado.'

    # --- Caso 2: troca de GUIDs em SDT existente -> bloqueia antes de metadata/XML ---
    $w = New-CaseRoot -Name 'blocked'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld -CampoAntigoGuid $campoAntigo
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew -CampoNovoGuid $campoNovo
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $meta = Join-Path $w 'kb-source-metadata.md'
    $rep = Join-Path $w 'report.json'
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-KbMetadataPath', $meta, '-ReportPath', $rep, '-KeepReport')
    Assert ($r.ExitCode -ne 0) 'Caso2: deveria terminar com exit diferente de zero.'
    Assert ($null -ne $r.Summary) 'Caso2: Summary deveria sair no stdout mesmo bloqueado.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'blocked') 'Caso2: status deveria ser blocked.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso2: Blocked deveria ser true.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnElementsChanged -eq 3) "Caso2: deveria haver 3 trocas; obtido $($r.Summary.SdtItemGuidChurnElementsChanged)."
    Assert ($null -ne $r.Summary -and $r.Summary.Created -eq 0 -and $r.Summary.Updated -eq 0) 'Caso2: nao deveria gravar itens.'
    Assert ($null -ne $r.Summary -and @($r.Summary.SdtItemGuidChurnItems).Count -eq 3) 'Caso2: SdtItemGuidChurnItems deveria listar 3 itens.'
    $nestedFinding = @($r.Summary.SdtItemGuidChurnItems | Where-Object { $_.ElementPath -eq 'Grupo/SubCampo' })
    Assert ($nestedFinding.Count -eq 1 -and $nestedFinding[0].OldGuid -eq $subCampoOld -and $nestedFinding[0].NewGuid -eq $subCampoNew) 'Caso2: finding aninhado Grupo/SubCampo incorreto.'
    Assert ($r.StdErr -match 'SDT_GUID_CHURN:') 'Caso2: stderr deveria conter SDT_GUID_CHURN:.'
    Assert ($r.StdErr -match 'SDT_GUID_CHURN_BLOCKED_ERRORID: SdtItemGuidChurnBlocked') 'Caso2: stderr deveria conter marcador de bloqueio.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso2: arquivo do acervo nao deveria ser alterado.'
    Assert (-not (Test-Path -LiteralPath $meta)) 'Caso2: metadata nao deveria ser criada.'
    Assert (Test-Path -LiteralPath $rep) 'Caso2: relatorio deveria ser gravado.'
    $repObj = Get-Content -LiteralPath $rep -Raw | ConvertFrom-Json
    Assert (@($repObj.SdtItemGuidChurn.Findings).Count -eq 3) 'Caso2: relatorio deveria listar 3 findings.'
    Assert (@($repObj.Writes).Count -eq 0) 'Caso2: relatorio nao deveria ter writes.'

    # --- Caso 3: autorizacao explicita exata cobre todos os pares -> aplica ---
    $w = New-CaseRoot -Name 'approved'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $approval = Join-Path $w 'approval.json'
    New-ApprovalFile -Path $approval -Changes @(
        (New-Change -ObjectGuid $objGuid -ElementKind 'LevelInfo' -GroupPath '' -ElementName 'SdtTeste' -OldGuid $rootInfoOld -NewGuid $rootInfoNew),
        (New-Change -ObjectGuid $objGuid -ElementKind 'Item' -GroupPath '' -ElementName 'CampoA' -OldGuid $campoAOld -NewGuid $campoANew),
        (New-Change -ObjectGuid $objGuid -ElementKind 'Item' -GroupPath 'Grupo' -ElementName 'SubCampo' -OldGuid $subCampoOld -NewGuid $subCampoNew)
    )
    $rep = Join-Path $w 'report.json'
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-ApprovedSdtItemGuidChurnPath', $approval, '-ReportPath', $rep, '-KeepReport')
    Assert ($r.ExitCode -eq 0) "Caso3: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'approved') "Caso3: status deveria ser approved; obtido $($r.Summary.SdtItemGuidChurnStatus)."
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnElementsApproved -eq 3) 'Caso3: 3 elementos deveriam estar aprovados.'
    Assert ($null -ne $r.Summary -and $r.Summary.Updated -eq 1) 'Caso3: Updated deveria ser 1.'
    Assert ((Get-Content -LiteralPath $baselinePath -Raw) -match $campoANew) 'Caso3: acervo deveria conter o GUID novo.'
    $repObj = Get-Content -LiteralPath $rep -Raw | ConvertFrom-Json
    Assert ($repObj.SdtItemGuidChurn.ApprovalStatus -eq 'valid-applied') 'Caso3: ApprovalStatus deveria ser valid-applied.'

    # --- Caso 4: autorizacao incompleta -> bloqueia ---
    $w = New-CaseRoot -Name 'incomplete'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $approval = Join-Path $w 'approval.json'
    New-ApprovalFile -Path $approval -Changes @(
        (New-Change -ObjectGuid $objGuid -ElementKind 'LevelInfo' -GroupPath '' -ElementName 'SdtTeste' -OldGuid $rootInfoOld -NewGuid $rootInfoNew)
    )
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-ApprovedSdtItemGuidChurnPath', $approval)
    Assert ($r.ExitCode -ne 0) 'Caso4: autorizacao incompleta deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnApprovalStatus -eq 'incomplete') 'Caso4: ApprovalStatus deveria ser incomplete.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso4: acervo nao deveria mudar.'

    # --- Caso 5: autorizacao com entrada sobrando -> bloqueia ---
    $w = New-CaseRoot -Name 'unmatched'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml | Out-Null
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $approval = Join-Path $w 'approval.json'
    New-ApprovalFile -Path $approval -Changes @(
        (New-Change -ObjectGuid $objGuid -ElementKind 'LevelInfo' -GroupPath '' -ElementName 'SdtTeste' -OldGuid $rootInfoOld -NewGuid $rootInfoNew),
        (New-Change -ObjectGuid $objGuid -ElementKind 'Item' -GroupPath '' -ElementName 'CampoA' -OldGuid $campoAOld -NewGuid $campoANew),
        (New-Change -ObjectGuid $objGuid -ElementKind 'Item' -GroupPath 'Grupo' -ElementName 'SubCampo' -OldGuid $subCampoOld -NewGuid $subCampoNew),
        (New-Change -ObjectGuid $objGuid -ElementKind 'Item' -GroupPath '' -ElementName 'Fantasma' -OldGuid $fantasmaOld -NewGuid $fantasmaNew)
    )
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-ApprovedSdtItemGuidChurnPath', $approval)
    Assert ($r.ExitCode -ne 0) 'Caso5: autorizacao com sobra deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnApprovalStatus -eq 'unmatched') 'Caso5: ApprovalStatus deveria ser unmatched.'

    # --- Caso 6: autorizacao invalida -> bloqueia ---
    $w = New-CaseRoot -Name 'invalidapproval'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml | Out-Null
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $approval = Join-Path $w 'approval.json'
    New-ApprovalFile -Path $approval -Changes @() -Kind 'kind-errado'
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-ApprovedSdtItemGuidChurnPath', $approval)
    Assert ($r.ExitCode -ne 0) 'Caso6: autorizacao invalida deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnApprovalStatus -eq 'invalid') 'Caso6: ApprovalStatus deveria ser invalid.'

    # --- Caso 7: VerifyOnly com troca -> bloqueia sem tocar acervo/metadata ---
    $w = New-CaseRoot -Name 'verifyonly'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
    $meta = Join-Path $w 'kb-source-metadata.md'
    Write-Utf8 -Path $meta -Content "metadata-preservada`n"
    $metaHashBefore = (Get-FileHash -LiteralPath $meta -Algorithm SHA256).Hash
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $rep = Join-Path $w 'report.json'
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-VerifyOnly', '-KbMetadataPath', $meta, '-ReportPath', $rep, '-KeepReport')
    Assert ($r.ExitCode -ne 0) 'Caso7: VerifyOnly com troca deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.VerifyOnly -eq $true) 'Caso7: VerifyOnly deveria ser true.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso7: Blocked deveria ser true.'
    Assert ($null -ne $r.Summary -and $r.Summary.Created -eq 0 -and $r.Summary.Updated -eq 0) 'Caso7: nao deveria registrar escrita.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso7: acervo nao deveria mudar.'
    Assert ((Get-FileHash -LiteralPath $meta -Algorithm SHA256).Hash -eq $metaHashBefore) 'Caso7: metadata nao deveria mudar.'
    Assert (Test-Path -LiteralPath $rep) 'Caso7: relatorio deveria existir.'
    $repObj = Get-Content -LiteralPath $rep -Raw | ConvertFrom-Json
    Assert (@($repObj.Writes).Count -eq 0) 'Caso7: relatorio nao deveria ter writes.'
    Assert ($repObj.KbMetadataStatus -eq 'not-requested') 'Caso7: VerifyOnly deveria manter KbMetadataStatus not-requested.'

    # --- Caso 8: SDT novo sem baseline -> cria normalmente ---
    $w = New-CaseRoot -Name 'new'
    $dest = Join-Path $w 'acervo'
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuidNovo -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -eq 0) "Caso8: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary -and $r.Summary.Created -eq 1) 'Caso8: Created deveria ser 1.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso8: status deveria ser clean.'
    Assert (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtNovo.xml')) 'Caso8: arquivo novo deveria existir.'

    # --- Caso 9: adicao e remocao sem troca de GUIDs existentes -> atualiza sem bloquear ---
    $w = New-CaseRoot -Name 'addremove'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld -CampoAntigoGuid $campoAntigo
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml | Out-Null
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld -CampoNovoGuid $campoNovo
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -eq 0) "Caso9: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary -and $r.Summary.Updated -eq 1) 'Caso9: Updated deveria ser 1.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso9: status deveria ser clean.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnElementsChanged -eq 0) 'Caso9: nao deveria haver troca.'

    # --- Caso 10: rename por GUID com itens preservados (-FullSnapshot) -> renomeia ---
    $w = New-CaseRoot -Name 'rename'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtAntigo' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtAntigo' -ObjectXml $baselineXml | Out-Null
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-FullSnapshot')
    Assert ($r.ExitCode -eq 0) "Caso10: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary -and $r.Summary.RenamedByGuid -eq 1) 'Caso10: RenamedByGuid deveria ser 1.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso10: status deveria ser clean.'
    Assert (-not (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtAntigo.xml'))) 'Caso10: arquivo antigo deveria ter sido renomeado.'
    Assert (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtNovo.xml')) 'Caso10: arquivo novo deveria existir.'

    # --- Caso 11: baseline SDT ilegivel -> bloqueia ---
    $w = New-CaseRoot -Name 'badbaseline'
    $dest = Join-Path $w 'acervo'
    Write-BaselineSdt -DestinationRoot $dest -FileName 'Corrupto' -ObjectXml 'isto nao e XML' | Out-Null
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuidNovo -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -ne 0) 'Caso11: baseline ilegivel deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso11: Blocked deveria ser true.'
    Assert ($null -ne $r.Summary -and @($r.Summary.SdtItemGuidChurnIssues).Count -eq 1) 'Caso11: deveria haver 1 issue de baseline.'
    Assert (-not (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtNovo.xml'))) 'Caso11: nao deveria criar arquivo algum.'

    # --- Caso 12 ---
    $w = New-CaseRoot -Name 'olderpackage'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2025-06-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -eq 0) "Caso12: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary -and $r.Summary.SkippedOlderLastUpdate -eq 1) 'Caso12: SkippedOlderLastUpdate deveria ser 1.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso12: status deveria ser clean.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnObjectsSkippedOlder -eq 1) 'Caso12: ObjectsSkippedOlder deveria ser 1.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso12: acervo nao deveria mudar.'

    # --- Caso 13 ---
    $w = New-CaseRoot -Name 'samelastupdate'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -ne 0) 'Caso13: lastUpdate igual com troca deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'blocked') 'Caso13: status deveria ser blocked.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso13: acervo nao deveria mudar.'

    # --- Caso 14: acervo com SDT legado (guid="") nao bloqueia SDT moderno novo ---
    $w = New-CaseRoot -Name 'legacybaseline'
    $dest = Join-Path $w 'acervo'
    $legacySdtXml = @"
<?xml version="1.0" encoding="utf-8"?>
<Object type="447527b5-9210-4523-898b-5dccb17be60a" name="SdtLegado" guid="" lastUpdate="2026-01-01T00:00:00.0000000Z" dataSource="gx-legacy-export">
  <GxLegacyPayload><StructureDataType><Info><Name>SdtLegado</Name></Info></StructureDataType></GxLegacyPayload>
</Object>
"@
    $legacyBaselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtLegado' -ObjectXml $legacySdtXml
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuidNovo -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -eq 0) "Caso14: exit=$($r.ExitCode), esperado 0. Stderr: $($r.StdErr)"
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso14: status deveria ser clean.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $false) 'Caso14: nao deveria bloquear.'
    Assert ($null -ne $r.Summary -and @($r.Summary.SdtItemGuidChurnIssues).Count -eq 0) 'Caso14: legado valido nao deveria gerar issue.'
    Assert ($null -ne $r.Summary -and $r.Summary.Created -eq 1) 'Caso14: Created deveria ser 1.'
    Assert (Test-Path -LiteralPath $legacyBaselinePath) 'Caso14: baseline legado deveria permanecer.'
    Assert (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtNovo.xml')) 'Caso14: SDT moderno novo deveria existir.'

    # --- Caso 15: pacote legado com SDT (guid="") sincroniza duas vezes sem bloquear ---
    $w = New-CaseRoot -Name 'legacypackage'
    $dest = Join-Path $w 'acervo'
    $legacyPkg = Join-Path $w 'legado.xml'
    $legacyPkgXml = @"
<?xml version="1.0" encoding="utf-8"?>
<ExportFile>
  <GXObject>
    <StructureDataType>
      <Info><Name>SdtLegado</Name></Info>
      <LastUpdate>2024-01-01 10:00:00GMT</LastUpdate>
    </StructureDataType>
  </GXObject>
</ExportFile>
"@
    Write-Utf8 -Path $legacyPkg -Content $legacyPkgXml
    $r1 = Invoke-Sync -SyncArgs @('-InputPath', $legacyPkg, '-DestinationRoot', $dest)
    Assert ($r1.ExitCode -eq 0) "Caso15a: exit=$($r1.ExitCode), esperado 0. Stderr: $($r1.StdErr)"
    Assert ($null -ne $r1.Summary -and $r1.Summary.LegacyFormatDetected -eq $true) 'Caso15a: LegacyFormatDetected deveria ser true.'
    Assert ($null -ne $r1.Summary -and $r1.Summary.Created -eq 1) 'Caso15a: Created deveria ser 1.'
    Assert (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtLegado.xml')) 'Caso15a: SDT legado deveria existir.'
    $r2 = Invoke-Sync -SyncArgs @('-InputPath', $legacyPkg, '-DestinationRoot', $dest)
    Assert ($r2.ExitCode -eq 0) "Caso15b: exit=$($r2.ExitCode), esperado 0. Stderr: $($r2.StdErr)"
    Assert ($null -ne $r2.Summary -and $r2.Summary.SdtItemGuidChurnBlocked -eq $false) 'Caso15b: segunda sincronizacao legada nao deveria bloquear.'
    Assert ($null -ne $r2.Summary -and $r2.Summary.SdtItemGuidChurnStatus -eq 'clean') 'Caso15b: status deveria ser clean.'

    # --- Caso 16: baseline SDT truncado depois da raiz legivel -> bloqueia ---
    $w = New-CaseRoot -Name 'truncatedbaseline'
    $dest = Join-Path $w 'acervo'
    $truncatedXml = '<?xml version="1.0" encoding="utf-8"?><Object guid="99999999-9999-4999-8999-999999999999" name="SdtTruncado" type="447527b5-9210-4523-898b-5dccb17be60a" lastUpdate="2026-01-01T00:00:00.0000000Z"><Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a"><Level Name="SdtTruncado"><LevelInfo'
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTruncado' -ObjectXml $truncatedXml | Out-Null
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuidNovo -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest)
    Assert ($r.ExitCode -ne 0) 'Caso16: baseline truncado deveria bloquear.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso16: Blocked deveria ser true.'
    Assert ($null -ne $r.Summary -and @($r.Summary.SdtItemGuidChurnIssues).Count -eq 1) 'Caso16: deveria haver 1 issue de baseline.'
    Assert ($null -ne $r.Summary -and @($r.Summary.SdtItemGuidChurnIssues)[0].code -eq 'sdt-item-guid-churn-baseline-unreadable') 'Caso16: issue deveria ser baseline-unreadable.'
    Assert (-not (Test-Path -LiteralPath (Join-Path (Join-Path $dest 'SDT') 'SdtNovo.xml'))) 'Caso16: nao deveria criar arquivo algum.'

    # --- Caso 17: SDT moderno sem GUID de objeto valido no pacote -> bloqueia com issue ---
    $w = New-CaseRoot -Name 'modernmissingguid'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $baselineXml
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash

    $emptyGuidPackageXml = New-SdtObjectXml -ObjectGuid '' -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkgEmpty = Join-Path $w 'pacote-guid-vazio.xml'
    New-PackageFile -Path $pkgEmpty -ObjectXml $emptyGuidPackageXml
    $rEmpty = Invoke-Sync -SyncArgs @('-InputPath', $pkgEmpty, '-DestinationRoot', $dest)
    Assert ($rEmpty.ExitCode -ne 0) 'Caso17a: SDT moderno com guid vazio deveria bloquear.'
    Assert ($null -ne $rEmpty.Summary -and $rEmpty.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso17a: Blocked deveria ser true.'
    Assert ($null -ne $rEmpty.Summary -and $rEmpty.Summary.SdtItemGuidChurnStatus -eq 'blocked') 'Caso17a: status deveria ser blocked.'
    Assert ($null -ne $rEmpty.Summary -and $rEmpty.Summary.Created -eq 0 -and $rEmpty.Summary.Updated -eq 0) 'Caso17a: nao deveria gravar itens.'
    $issuesEmpty = @($rEmpty.Summary.SdtItemGuidChurnIssues)
    Assert ($issuesEmpty.Count -eq 1 -and $issuesEmpty[0].code -eq 'sdt-item-guid-churn-incoming-identity-invalid') 'Caso17a: issue deveria ser incoming-identity-invalid.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso17a: acervo nao deveria mudar.'

    $packageWithGuidAttr = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $noGuidAttrPackageXml = $packageWithGuidAttr -replace ' guid="aaaaaaaa-1111-4111-8111-111111111111"', ''
    $pkgMissing = Join-Path $w 'pacote-guid-ausente.xml'
    New-PackageFile -Path $pkgMissing -ObjectXml $noGuidAttrPackageXml
    $rMissing = Invoke-Sync -SyncArgs @('-InputPath', $pkgMissing, '-DestinationRoot', $dest)
    Assert ($rMissing.ExitCode -ne 0) 'Caso17b: SDT moderno sem atributo guid deveria bloquear.'
    Assert ($null -ne $rMissing.Summary -and $rMissing.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso17b: Blocked deveria ser true.'
    Assert ($null -ne $rMissing.Summary -and $rMissing.Summary.SdtItemGuidChurnStatus -eq 'blocked') 'Caso17b: status deveria ser blocked.'
    Assert ($null -ne $rMissing.Summary -and @($rMissing.Summary.SdtItemGuidChurnIssues).Count -eq 1) 'Caso17b: deveria haver 1 issue.'
    Assert ($null -ne $rMissing.Summary -and @($rMissing.Summary.SdtItemGuidChurnIssues)[0].code -eq 'sdt-item-guid-churn-incoming-identity-invalid') 'Caso17b: issue deveria ser incoming-identity-invalid.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso17b: acervo nao deveria mudar.'

    # --- Caso 18: baseline danificado com o mesmo nome do SDT do pacote -> JSON/relatorio/BLOCK preservados ---
    $w = New-CaseRoot -Name 'corruptsamename'
    $dest = Join-Path $w 'acervo'
    $validBaselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $cutIndex = $validBaselineXml.IndexOf('<Item')
    $truncatedSameName = $validBaselineXml.Substring(0, $cutIndex)
    $baselinePath = Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtTeste' -ObjectXml $truncatedSameName
    $hashBefore = (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
    $packageXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtTeste' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoNew -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoNew
    $pkg = Join-Path $w 'pacote.xml'
    New-PackageFile -Path $pkg -ObjectXml $packageXml
    $rep = Join-Path $w 'report.json'
    $r = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-ReportPath', $rep, '-KeepReport')
    Assert ($r.ExitCode -ne 0) 'Caso18: baseline danificado com o mesmo nome do pacote deveria bloquear.'
    Assert ($null -ne $r.Summary) 'Caso18: stdout deveria conter JSON parseavel no bloqueio.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso18: Blocked deveria ser true.'
    Assert ($null -ne $r.Summary -and $r.Summary.SdtItemGuidChurnStatus -eq 'blocked') 'Caso18: status deveria ser blocked.'
    Assert ($null -ne $r.Summary -and $r.Summary.Created -eq 0 -and $r.Summary.Updated -eq 0) 'Caso18: nao deveria gravar itens.'
    $issues18 = @($r.Summary.SdtItemGuidChurnIssues)
    Assert ($issues18.Count -eq 1 -and $issues18[0].code -eq 'sdt-item-guid-churn-baseline-unreadable') 'Caso18: issue deveria ser baseline-unreadable.'
    Assert ($r.StdErr -match 'SDT_GUID_CHURN_BLOCKED_ERRORID: SdtItemGuidChurnBlocked') 'Caso18: stderr deveria conter marcador de bloqueio.'
    Assert ($r.StdErr -match 'BLOCK:') 'Caso18: stderr deveria conter erro BLOCK:.'
    Assert (Test-Path -LiteralPath $rep) 'Caso18: relatorio deveria ser gravado mesmo no bloqueio.'
    $repObj = Get-Content -LiteralPath $rep -Raw | ConvertFrom-Json
    Assert ($null -ne $repObj.SdtItemGuidChurn -and @($repObj.SdtItemGuidChurn.Issues).Count -eq 1) 'Caso18: relatorio deveria conter 1 issue.'
    Assert (@($repObj.Writes).Count -eq 0) 'Caso18: relatorio nao deveria ter writes.'
    Assert ((Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash -eq $hashBefore) 'Caso18: acervo nao deveria mudar.'
    Assert ($null -eq $repObj.Missing -and $null -eq $repObj.Mismatch) 'Caso18: Missing/Mismatch do relatorio deveriam ser null sem verificacao.'
    $r18b = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', $dest, '-VerifyOnly', '-FullSnapshot')
    Assert ($r18b.ExitCode -ne 0 -and $null -ne $r18b.Summary) 'Caso18b: conferencia full deveria bloquear com JSON.'
    # Controle sem bloqueio: verificacao executada -> contadores 0 e listas vazias ([]), nao null.
    $repOk = Join-Path $w 'report-ok.json'
    $rOk = Invoke-Sync -SyncArgs @('-InputPath', $pkg, '-DestinationRoot', (Join-Path $w 'acervo-ok'), '-ReportPath', $repOk, '-KeepReport')
    Assert ($rOk.ExitCode -eq 0 -and $rOk.Summary.MissingAfterVerification -eq 0 -and $rOk.Summary.MismatchesAfterVerification -eq 0) 'Caso18c: verificacao executada deveria devolver contadores 0.'
    $repOkObj = Get-Content -LiteralPath $repOk -Raw | ConvertFrom-Json
    Assert ($repOkObj.Missing -is [array] -and $repOkObj.Missing.Count -eq 0 -and $repOkObj.Mismatch -is [array] -and $repOkObj.Mismatch.Count -eq 0) 'Caso18c: Missing/Mismatch do relatorio deveriam ser [].'
    foreach ($s18 in @($r.Summary, $r18b.Summary)) {
        foreach ($counterName in 'MissingAfterVerification', 'MismatchesAfterVerification', 'FullSnapshotMissing', 'FullSnapshotExtra') {
            Assert ($null -ne $s18.PSObject.Properties[$counterName] -and $null -eq $s18.$counterName) "Caso18: $counterName deveria existir e ser null sem verificacao."
        }
    }

    # --- Caso 19: rename sob conferencia full -> contador real sem bloqueio, null com bloqueio ---
    $w = New-CaseRoot -Name 'renameblocked'
    $dest = Join-Path $w 'acervo'
    $baselineXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtVelho' -LastUpdate '2026-01-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtVelho' -ObjectXml $baselineXml | Out-Null
    $sameXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoAOld -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $pkgSame = Join-Path $w 'pacote-sem-troca.xml'
    New-PackageFile -Path $pkgSame -ObjectXml $sameXml
    $r19a = Invoke-Sync -SyncArgs @('-InputPath', $pkgSame, '-DestinationRoot', $dest, '-VerifyOnly', '-FullSnapshot')
    Assert ($null -ne $r19a.Summary -and $r19a.Summary.SdtItemGuidChurnBlocked -eq $false -and $r19a.Summary.RenameResidualsDetected -eq 1) 'Caso19a: rename sem troca deveria contar 1 residuo.'
    $changedXml = New-SdtObjectXml -ObjectGuid $objGuid -ObjectName 'SdtNovo' -LastUpdate '2026-02-01T00:00:00.0000000Z' -RootInfoGuid $rootInfoOld -CampoAGuid $campoANew -GrupoInfoGuid $grupoInfo -SubCampoGuid $subCampoOld
    $pkgChanged = Join-Path $w 'pacote-com-troca.xml'
    New-PackageFile -Path $pkgChanged -ObjectXml $changedXml
    $rep19 = Join-Path $w 'report.json'
    $r19b = Invoke-Sync -SyncArgs @('-InputPath', $pkgChanged, '-DestinationRoot', $dest, '-VerifyOnly', '-FullSnapshot', '-ReportPath', $rep19, '-KeepReport')
    Assert ($null -ne $r19b.Summary -and $r19b.Summary.SdtItemGuidChurnBlocked -eq $true) 'Caso19b: rename com troca deveria bloquear.'
    Assert ($null -ne $r19b.Summary.PSObject.Properties['RenameResidualsDetected'] -and $null -eq $r19b.Summary.RenameResidualsDetected) 'Caso19b: RenameResidualsDetected deveria ser null.'
    $rep19Obj = Get-Content -LiteralPath $rep19 -Raw | ConvertFrom-Json
    Assert ($null -ne $rep19Obj.PSObject.Properties['Renames'] -and $null -eq $rep19Obj.Renames) 'Caso19b: Renames do relatorio deveria ser null.'

    # --- Caso 20: mensagem BLOCK conforme o motivo ---
    Assert ($r19b.StdErr -match 'SdtItemGuidChurnItems' -and $r19b.StdErr -match '-ApprovedSdtItemGuidChurnPath') 'Caso20a: troca deveria apontar Items e a autorizacao.'
    Assert ($r19b.StdErr -notmatch 'SdtItemGuidChurnIssues') 'Caso20a: troca sem problema de leitura nao deveria apontar Issues.'
    Assert ($r.StdErr -match 'SdtItemGuidChurnIssues') 'Caso20b: problema de leitura deveria apontar Issues.'
    Assert ($r.StdErr -notmatch 'SdtItemGuidChurnItems' -and $r.StdErr -notmatch '-ApprovedSdtItemGuidChurnPath') 'Caso20b: problema de leitura nao deveria apontar Items nem sugerir autorizacao.'
    Write-BaselineSdt -DestinationRoot $dest -FileName 'SdtRuim' -ObjectXml 'nao xml' | Out-Null
    $approval20 = Join-Path $w 'autorizacao.json'
    Write-Utf8 -Path $approval20 -Content (@{
        kind = 'sdt-item-guid-churn-approvals'
        schemaVersion = 1
        changes = @(@($r19b.Summary.SdtItemGuidChurnItems) | ForEach-Object {
            @{ objectGuid = $_.ObjectGuid; elementKind = $_.ElementKind; groupPath = $_.GroupPath; elementName = $_.ElementName; oldGuid = $_.OldGuid; newGuid = $_.NewGuid }
        })
    } | ConvertTo-Json -Depth 5)
    $r20 = Invoke-Sync -SyncArgs @('-InputPath', $pkgChanged, '-DestinationRoot', $dest, '-ApprovedSdtItemGuidChurnPath', $approval20)
    Assert ($r20.ExitCode -ne 0 -and $null -ne $r20.Summary -and $r20.Summary.SdtItemGuidChurnApprovalStatus -eq 'valid-applied') 'Caso20c: autorizacao exata nao deveria dispensar o problema de leitura.'
    Assert ($r20.StdErr -match 'SdtItemGuidChurnIssues' -and $r20.StdErr -notmatch '-ApprovedSdtItemGuidChurnPath') 'Caso20c: mensagem deveria apontar Issues sem sugerir autorizacao.'

    # --- Caso 21: caminho relativo resolve pela localizacao do PowerShell, nao pelo CWD do processo ---
    $w = New-CaseRoot -Name 'relative-approval-path'
    $approvalDir = Join-Path $w 'sub'
    [void](New-Item -ItemType Directory -Path $approvalDir -Force)
    $approvalName = 'approval.json'
    New-ApprovalFile -Path (Join-Path $approvalDir $approvalName) -Changes @(
        (New-Change -ObjectGuid $objGuid -ElementKind 'Item' -GroupPath '' -ElementName 'CampoA' -OldGuid $campoAOld -NewGuid $campoANew)
    )
    $supportScript = Join-Path $scriptsRoot 'GeneXusSdtItemGuidChurnSupport.ps1'
    . $supportScript
    $originalPsLocation = (Get-Location).Path
    $originalProcessCwd = [System.IO.Directory]::GetCurrentDirectory()
    try {
        Push-Location -LiteralPath $approvalDir
        [System.IO.Directory]::SetCurrentDirectory($tempRoot)
        Assert (-not [System.IO.File]::Exists($approvalName)) 'Caso21: pre-condicao falhou; arquivo nao deveria existir no CWD do processo.'
        $resolved = Read-GeneXusSdtItemGuidChurnApprovals -Path $approvalName -WasSupplied $true
        Assert ($resolved.valid -eq $true) "Caso21: leitura deveria ser valida com caminho relativo; reason=$($resolved.reason)"
        Assert (@($resolved.approvals).Count -eq 1) 'Caso21: deveria retornar 1 autorizacao.'
        Assert (@($resolved.approvals)[0].oldGuid -eq $campoAOld) 'Caso21: oldGuid lido nao confere.'
    } finally {
        [System.IO.Directory]::SetCurrentDirectory($originalProcessCwd)
        Pop-Location
        Set-Location -LiteralPath $originalPsLocation
    }
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($failures.Count -gt 0) {
    Write-Host "FALHAS ($($failures.Count)):"
    $failures | ForEach-Object { Write-Host " - $_" }
    exit 1
}
Write-Output 'GENEXUS_XPZ_SYNC_SDT_ITEM_GUID_CHURN_SELFTEST_OK'
exit 0
