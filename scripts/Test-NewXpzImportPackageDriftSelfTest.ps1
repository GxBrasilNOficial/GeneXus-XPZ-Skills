#requires -Version 7.4

<#
.SYNOPSIS
    Self-test do contrato fail-closed de drift frente-vs-acervo em New-XpzImportPackage.ps1.

.DESCRIPTION
    Cobre os caminhos da resolucao de acervo e confirma que divergencias de
    assinatura funcional de tipo de Attribute bloqueiam o pacote no gate PowerShell,
    antes do motor Python, sem dependencia de Python para esse caminho.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$utf8NoBomEncodingSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'Utf8NoBomEncodingSupport.ps1'
if (-not (Test-Path -LiteralPath $utf8NoBomEncodingSupportPath -PathType Leaf)) {
    throw "UTF-8 no-BOM encoding support script not found: $utf8NoBomEncodingSupportPath"
}
. $utf8NoBomEncodingSupportPath

function New-FixtureObjectXml {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$LastUpdate,
        [string]$TypeGuid = '84a12160-f59b-4ad7-a683-ea4481ac23e9'
    )
    return @"
<Object type="$TypeGuid" name="$Name" guid="$Guid" fullyQualifiedName="$Name" lastUpdate="$LastUpdate">
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>$Name</Value>
    </Property>
  </Properties>
  <Source><![CDATA[]]></Source>
</Object>
"@
}

function New-FixtureDomainXml {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$Description,
        [Parameter(Mandatory = $true)][string]$LastUpdate
    )
    return @"
<Object type="00972a17-9975-449e-aab1-d26165d51393" name="$Name" fullyQualifiedName="$Name" guid="$Guid" lastUpdate="$LastUpdate">
  <Properties>
    <Property><Name>Name</Name><Value>$Name</Value></Property>
    <Property><Name>Description</Name><Value>$Description</Value></Property>
  </Properties>
</Object>
"@
}

function Write-FixtureDomain {
    param(
        [Parameter(Mandatory = $true)][string]$AcervoRoot,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Xml
    )
    $domainDir = Join-Path $AcervoRoot 'Domain'
    [void](New-Item -ItemType Directory -Path $domainDir -Force)
    [System.IO.File]::WriteAllText((Join-Path $domainDir "$Name.xml"), $Xml, (Get-Utf8NoBomEncoding))
}

function New-TextualFidelityFixtureObjectXml {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$LastUpdate,
        [string]$TypeGuid = '84a12160-f59b-4ad7-a683-ea4481ac23e9',
        [switch]$TrimTrailingWhitespace,
        [int]$FunctionalChanges = 0
    )
    $lines = [System.Collections.Generic.List[string]]::new()
    $rootLine = "<Object type=""$TypeGuid"" name=""$Name"" guid=""$Guid"" fullyQualifiedName=""$Name"" lastUpdate=""$LastUpdate"">"
    if (-not $TrimTrailingWhitespace) { $rootLine += '  ' }
    $lines.Add($rootLine) | Out-Null
    $lines.Add('  <Properties>') | Out-Null
    $lines.Add('    <Property>') | Out-Null
    $lines.Add('      <Name>Name</Name>') | Out-Null
    $lines.Add("      <Value>$Name</Value>") | Out-Null
    $lines.Add('    </Property>') | Out-Null
    for ($i = 1; $i -le 40; $i++) {
        $line = "      <Property><Name>P$i</Name><Value>V$i</Value></Property>"
        if (-not $TrimTrailingWhitespace) { $line += '  ' }
        $lines.Add($line) | Out-Null
    }
    for ($i = 1; $i -le $FunctionalChanges; $i++) {
        $lines.Add("      <Property><Name>Func$i</Name><Value>$Name-$i</Value></Property>") | Out-Null
    }
    $lines.Add('  </Properties>') | Out-Null
    $lines.Add('  <Source><![CDATA[]]></Source>') | Out-Null
    $lines.Add('</Object>') | Out-Null
    return ($lines -join "`n") + "`n"
}

function New-FrontWithObject {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][string]$FrontName,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$LastUpdate,
        [string]$TypeGuid = '84a12160-f59b-4ad7-a683-ea4481ac23e9'
    )
    $frontDir = Join-Path $RepoRoot 'ObjetosGeradosParaImportacaoNaKbNoGenexus' $FrontName
    [void](New-Item -ItemType Directory -Path $frontDir -Force)
    $xml = New-FixtureObjectXml -Name $Name -Guid $Guid -LastUpdate $LastUpdate -TypeGuid $TypeGuid
    [System.IO.File]::WriteAllText((Join-Path $frontDir "$Name.xml"), $xml, (Get-Utf8NoBomEncoding))
    return $frontDir
}

function New-AcervoWithObject {
    param(
        [Parameter(Mandatory = $true)][string]$AcervoRoot,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$LastUpdate,
        [string]$TypeGuid = '84a12160-f59b-4ad7-a683-ea4481ac23e9'
    )
    $procedureDir = Join-Path $AcervoRoot 'Procedure'
    [void](New-Item -ItemType Directory -Path $procedureDir -Force)
    $xml = New-FixtureObjectXml -Name $Name -Guid $Guid -LastUpdate $LastUpdate -TypeGuid $TypeGuid
    [System.IO.File]::WriteAllText((Join-Path $procedureDir "$Name.xml"), $xml, (Get-Utf8NoBomEncoding))
}

function New-FixtureAttributeXml {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$TypeValue,
        [string]$Length = '10',
        [string]$MaxLength = '10'
    )
    return @"
<Attribute name="$Name" fullyQualifiedName="$Name" guid="$Guid">
  <Properties>
    <Property><Name>Name</Name><Value>$Name</Value></Property>
    <Property><Name>ATTCUSTOMTYPE</Name><Value>$TypeValue</Value></Property>
    <Property><Name>Length</Name><Value>$Length</Value></Property>
    <Property><Name>AttMaxLen</Name><Value>$MaxLength</Value></Property>
  </Properties>
</Attribute>
"@
}

function Write-FixtureAttribute {
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Guid,
        [Parameter(Mandatory = $true)][string]$TypeValue,
        [string]$Length = '10',
        [string]$MaxLength = '10'
    )
    [void](New-Item -ItemType Directory -Path $Folder -Force)
    [System.IO.File]::WriteAllText((Join-Path $Folder "$Name.xml"), (New-FixtureAttributeXml -Name $Name -Guid $Guid -TypeValue $TypeValue -Length $Length -MaxLength $MaxLength), (Get-Utf8NoBomEncoding))
}

$scriptPath = Join-Path $PSScriptRoot 'New-XpzImportPackage.ps1'
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('new-xpz-import-drift-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
[void](New-Item -ItemType Directory -Path $tempRoot -Force)

$objName = 'procDriftTeste'
$objGuid = '11111111-1111-1111-1111-111111111111'
$frontName = 'DriftTeste_11111111_20260101'
$oldStamp = '2026-01-01T00:00:00.0000000Z'
$newStamp = '2026-02-01T00:00:00.0000000Z'
$procedureTypeGuid = '84a12160-f59b-4ad7-a683-ea4481ac23e9'
$webPanelTypeGuid = '7a7686a8-90de-4598-9406-014bcbcf3d82'

# Caso 1: sem -AcervoPath e sem acervo canonico -> bloqueio fail-closed
$repo1 = Join-Path $tempRoot 'repo1'
[void](New-FrontWithObject -RepoRoot $repo1 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $oldStamp)
$r1 = & $scriptPath -RepoRoot $repo1 -FrontName $frontName | ConvertFrom-Json
$code1 = $LASTEXITCODE
if ($r1.status -ne 'bloqueado') {
    throw "Caso 1: status deveria ser 'bloqueado'; obtido '$($r1.status)'."
}
if ($code1 -ne 20) {
    throw "Caso 1: exitCode deveria ser 20; obtido '$code1'."
}
if ($null -ne $r1.acervoResolvedBy) {
    throw "Caso 1: acervoResolvedBy deveria ser null; obtido '$($r1.acervoResolvedBy)'."
}
if ((@($r1.blockingReasons) -join ' ') -notmatch 'Footgun') {
    throw "Caso 1: blockingReasons deveria nomear o footgun; obtido '$(@($r1.blockingReasons) -join ' ')'."
}

# Caso 2: sem -AcervoPath, acervo canonico presente com objeto mais novo -> bloqueio por drift
$repo2 = Join-Path $tempRoot 'repo2'
[void](New-FrontWithObject -RepoRoot $repo2 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $oldStamp)
New-AcervoWithObject -AcervoRoot (Join-Path $repo2 'ObjetosDaKbEmXml') -Name $objName -Guid $objGuid -LastUpdate $newStamp
$r2 = & $scriptPath -RepoRoot $repo2 -FrontName $frontName | ConvertFrom-Json
$code2 = $LASTEXITCODE
if ($r2.status -ne 'bloqueado') {
    throw "Caso 2: status deveria ser 'bloqueado'; obtido '$($r2.status)'."
}
if ($code2 -ne 20) {
    throw "Caso 2: exitCode deveria ser 20; obtido '$code2'."
}
if ($r2.acervoResolvedBy -ne 'convention') {
    throw "Caso 2: acervoResolvedBy deveria ser 'convention'; obtido '$($r2.acervoResolvedBy)'."
}
if ($r2.driftStatus -ne 'fail') {
    throw "Caso 2: driftStatus deveria ser 'fail'; obtido '$($r2.driftStatus)'."
}

# Caso 3: -AcervoPath explicito com objeto mais novo -> bloqueio por drift, resolvido por explicit
$repo3 = Join-Path $tempRoot 'repo3'
[void](New-FrontWithObject -RepoRoot $repo3 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $oldStamp)
$acervo3 = Join-Path $tempRoot 'acervo3'
New-AcervoWithObject -AcervoRoot $acervo3 -Name $objName -Guid $objGuid -LastUpdate $newStamp
$r3 = & $scriptPath -RepoRoot $repo3 -FrontName $frontName -AcervoPath $acervo3 | ConvertFrom-Json
$code3 = $LASTEXITCODE
if ($r3.status -ne 'bloqueado') {
    throw "Caso 3: status deveria ser 'bloqueado'; obtido '$($r3.status)'."
}
if ($code3 -ne 20) {
    throw "Caso 3: exitCode deveria ser 20; obtido '$code3'."
}
if ($r3.acervoResolvedBy -ne 'explicit') {
    throw "Caso 3: acervoResolvedBy deveria ser 'explicit'; obtido '$($r3.acervoResolvedBy)'."
}
if ($r3.driftStatus -ne 'fail') {
    throw "Caso 3: driftStatus deveria ser 'fail'; obtido '$($r3.driftStatus)'."
}

# Caso 4: -AcervoPath explicito com mesmo guid e Object/@type divergente -> bloqueio por drift de tipo
$repo4 = Join-Path $tempRoot 'repo4'
[void](New-FrontWithObject -RepoRoot $repo4 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp -TypeGuid $webPanelTypeGuid)
$acervo4 = Join-Path $tempRoot 'acervo4'
New-AcervoWithObject -AcervoRoot $acervo4 -Name $objName -Guid $objGuid -LastUpdate $oldStamp -TypeGuid $procedureTypeGuid
$r4 = & $scriptPath -RepoRoot $repo4 -FrontName $frontName -AcervoPath $acervo4 | ConvertFrom-Json
$code4 = $LASTEXITCODE
if ($r4.status -ne 'bloqueado') {
    throw "Caso 4: status deveria ser 'bloqueado'; obtido '$($r4.status)'."
}
if ($code4 -ne 20) {
    throw "Caso 4: exitCode deveria ser 20; obtido '$code4'."
}
if ($r4.driftStatus -ne 'fail') {
    throw "Caso 4: driftStatus deveria ser 'fail'; obtido '$($r4.driftStatus)'."
}
$typeFinding4 = @($r4.driftFindings | Where-Object { $_.code -eq 'front-object-type-drift' } | Select-Object -First 1)
if ($typeFinding4.Count -ne 1) {
    throw "Caso 4: driftFindings deveria preservar front-object-type-drift."
}
if ($typeFinding4[0].matchBasis -ne 'guid') {
    throw "Caso 4: matchBasis deveria ser guid; obtido '$($typeFinding4[0].matchBasis)'."
}
if ($typeFinding4[0].objectGuid -ne $objGuid) {
    throw "Caso 4: objectGuid normalizado inesperado: '$($typeFinding4[0].objectGuid)'."
}
if ([string]::IsNullOrWhiteSpace([string]$typeFinding4[0].message)) {
    throw 'Caso 4: driftFindings deveria preservar message.'
}
if ($typeFinding4[0].acervoPath -ne 'Procedure/procDriftTeste.xml') {
    throw "Caso 4: acervoPath relativo inesperado: '$($typeFinding4[0].acervoPath)'."
}
foreach ($legacyName in @('frontGuid', 'baselinePath', 'candidateBaselinePaths', 'baselineObjectType', 'baselineObjectTypeNormalized', 'acervoFile')) {
    if ($null -ne $typeFinding4[0].PSObject.Properties[$legacyName]) {
        throw "Caso 4: driftFindings nao deveria emitir campo legado '$legacyName'."
    }
}
if ($typeFinding4[0].frontObjectTypeNormalized -ne $webPanelTypeGuid) {
    throw "Caso 4: frontObjectTypeNormalized inesperado: '$($typeFinding4[0].frontObjectTypeNormalized)'."
}
if ($typeFinding4[0].acervoObjectTypeNormalized -ne $procedureTypeGuid) {
    throw "Caso 4: acervoObjectTypeNormalized inesperado: '$($typeFinding4[0].acervoObjectTypeNormalized)'."
}

# Caso 5: trim global forte bloqueia pacote e propaga finding textual
$repo5 = Join-Path $tempRoot 'repo5'
$front5Dir = Join-Path $repo5 'ObjetosGeradosParaImportacaoNaKbNoGenexus' $frontName
$acervo5Dir = Join-Path $tempRoot 'acervo5' 'Procedure'
[void](New-Item -ItemType Directory -Path $front5Dir -Force)
[void](New-Item -ItemType Directory -Path $acervo5Dir -Force)
[System.IO.File]::WriteAllText((Join-Path $front5Dir "$objName.xml"), (New-TextualFidelityFixtureObjectXml -Name $objName -Guid $objGuid -LastUpdate $newStamp -TrimTrailingWhitespace -FunctionalChanges 2), (Get-Utf8NoBomEncoding))
[System.IO.File]::WriteAllText((Join-Path $acervo5Dir "$objName.xml"), (New-TextualFidelityFixtureObjectXml -Name $objName -Guid $objGuid -LastUpdate $oldStamp), (Get-Utf8NoBomEncoding))
$r5 = & $scriptPath -RepoRoot $repo5 -FrontName $frontName -AcervoPath (Split-Path -Parent $acervo5Dir) | ConvertFrom-Json
$code5 = $LASTEXITCODE
if ($r5.status -ne 'bloqueado') {
    throw "Caso 5: status deveria ser 'bloqueado'; obtido '$($r5.status)'."
}
if ($code5 -ne 20) {
    throw "Caso 5: exitCode deveria ser 20; obtido '$code5'."
}
$textFinding5 = @($r5.driftFindings | Where-Object { $_.code -eq 'front-textual-fidelity-trim-removal-churn' } | Select-Object -First 1)
if ($textFinding5.Count -ne 1) {
    throw 'Caso 5: driftFindings deveria preservar front-textual-fidelity-trim-removal-churn.'
}
if ((@($r5.blockingReasons) -join ' ') -notmatch 'trailing whitespace') {
    throw "Caso 5: blockingReasons deveria citar trailing whitespace; obtido '$(@($r5.blockingReasons) -join ' ')'."
}

# Caso 6: Attribute com assinatura Numeric/VarChar divergente bloqueia antes do motor Python
$repo6 = Join-Path $tempRoot 'repo6'
$front6Dir = New-FrontWithObject -RepoRoot $repo6 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$attributeName6 = 'attrTipoTeste'
$attributeGuid6 = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
Write-FixtureAttribute -Folder $front6Dir -Name $attributeName6 -Guid $attributeGuid6 -TypeValue 'bas:VarChar'
$acervo6 = Join-Path $tempRoot 'acervo6'
New-AcervoWithObject -AcervoRoot $acervo6 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureAttribute -Folder (Join-Path $acervo6 'Attribute') -Name $attributeName6 -Guid $attributeGuid6 -TypeValue 'bas:Numeric'
$r6 = & $scriptPath -RepoRoot $repo6 -FrontName $frontName -AcervoPath $acervo6 | ConvertFrom-Json
$code6 = $LASTEXITCODE
if ($r6.status -ne 'bloqueado') {
    throw "Caso 6: status deveria ser 'bloqueado'; obtido '$($r6.status)'."
}
if ($code6 -ne 20) {
    throw "Caso 6: exitCode deveria ser 20; obtido '$code6'."
}
if ($r6.stage -ne 'front-acervo-drift' -or $r6.driftStatus -ne 'fail') {
    throw "Caso 6: pacote deveria parar no gate front-acervo-drift; stage='$($r6.stage)', driftStatus='$($r6.driftStatus)'."
}
if ($r6.driftAttributesScanned -ne 1) {
    throw "Caso 6: driftAttributesScanned deveria ser 1; obtido '$($r6.driftAttributesScanned)'."
}
$attributeFinding6 = @($r6.driftFindings | Where-Object { $_.code -eq 'front-attribute-type-signature-drift' } | Select-Object -First 1)
if ($attributeFinding6.Count -ne 1) {
    throw 'Caso 6: driftFindings deveria preservar front-attribute-type-signature-drift.'
}
if ($attributeFinding6[0].signatureDifferences[0].fieldName -ne 'ATTCUSTOMTYPE') {
    throw "Caso 6: campo divergente inesperado: '$($attributeFinding6[0].signatureDifferences[0].fieldName)'."
}
if ($null -ne $r6.PSObject.Properties['packageInventory']) {
    throw 'Caso 6: gate deveria bloquear antes de produzir inventario do pacote.'
}

# Caso 7: crescimento de tamanho sem solicitação explícita bloqueia o wrapper
$repo7 = Join-Path $tempRoot 'repo7'
$front7Dir = New-FrontWithObject -RepoRoot $repo7 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
Write-FixtureAttribute -Folder $front7Dir -Name 'attrCrescimento' -Guid $attributeGuid6 -TypeValue 'bas:Numeric' -Length '12' -MaxLength '10'
$acervo7 = Join-Path $tempRoot 'acervo7'
New-AcervoWithObject -AcervoRoot $acervo7 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureAttribute -Folder (Join-Path $acervo7 'Attribute') -Name 'attrCrescimento' -Guid $attributeGuid6 -TypeValue 'bas:Numeric' -Length '10' -MaxLength '10'
$r7 = & $scriptPath -RepoRoot $repo7 -FrontName $frontName -AcervoPath $acervo7 | ConvertFrom-Json
$code7 = $LASTEXITCODE
if ($r7.status -ne 'bloqueado' -or $code7 -ne 20 -or $r7.stage -ne 'front-acervo-drift') {
    throw "Caso 7: crescimento sem solicitação explícita deveria bloquear no gate; status='$($r7.status)' exit='$code7' stage='$($r7.stage)'."
}
$growthFinding7 = @($r7.driftFindings | Where-Object { $_.code -eq 'front-attribute-size-growth-requires-user-request' } | Select-Object -First 1)
if ($growthFinding7.Count -ne 1 -or $growthFinding7[0].requiredApproval -ne "$attributeGuid6|Length|10|12") {
    throw 'Caso 7: gate deveria reportar a autorização exata necessária para o crescimento.'
}

# Caso 8: o wrapper repassa a entrada de autorização e continua bloqueando entrada malformada
$repo8 = Join-Path $tempRoot 'repo8'
$front8Dir = New-FrontWithObject -RepoRoot $repo8 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
Write-FixtureAttribute -Folder $front8Dir -Name 'attrCrescimento' -Guid $attributeGuid6 -TypeValue 'bas:Numeric' -Length '12' -MaxLength '10'
$acervo8 = Join-Path $tempRoot 'acervo8'
New-AcervoWithObject -AcervoRoot $acervo8 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureAttribute -Folder (Join-Path $acervo8 'Attribute') -Name 'attrCrescimento' -Guid $attributeGuid6 -TypeValue 'bas:Numeric' -Length '10' -MaxLength '10'
$r8 = & $scriptPath -RepoRoot $repo8 -FrontName $frontName -AcervoPath $acervo8 -ApprovedAttributeSizeGrowth 'invalid' | ConvertFrom-Json
$code8 = $LASTEXITCODE
if ($r8.status -ne 'bloqueado' -or $code8 -ne 20 -or $r8.stage -ne 'front-acervo-drift') {
    throw "Caso 8: autorização malformada deveria bloquear no gate; status='$($r8.status)' exit='$code8' stage='$($r8.stage)'."
}
if (@($r8.driftFindings | Where-Object { $_.code -eq 'front-attribute-size-approval-invalid' }).Count -ne 1) {
    throw 'Caso 8: wrapper não repassou ou gate não identificou a autorização malformada.'
}

# Caso 9: mudança condicional Domain bloqueia no gate PowerShell e expõe contagem/findings
$repo9 = Join-Path $tempRoot 'repo9'
$front9Dir = New-FrontWithObject -RepoRoot $repo9 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$domainGuid9 = 'bbbbbbbb-1111-2222-3333-444444444444'
$domainName9 = 'DomainWrapperTeste'
$domainFront9 = New-FixtureDomainXml -Name $domainName9 -Guid $domainGuid9 -Description 'descrição nova' -LastUpdate $newStamp
$domainBase9 = New-FixtureDomainXml -Name $domainName9 -Guid $domainGuid9 -Description 'descrição antiga' -LastUpdate $oldStamp
[System.IO.File]::WriteAllText((Join-Path $front9Dir "$domainName9.xml"), $domainFront9, (Get-Utf8NoBomEncoding))
$acervo9 = Join-Path $tempRoot 'acervo9'
New-AcervoWithObject -AcervoRoot $acervo9 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureDomain -AcervoRoot $acervo9 -Name $domainName9 -Xml $domainBase9
$r9 = & $scriptPath -RepoRoot $repo9 -FrontName $frontName -AcervoPath $acervo9 | ConvertFrom-Json
$code9 = $LASTEXITCODE
if ($r9.status -ne 'bloqueado' -or $code9 -ne 20 -or $r9.stage -ne 'front-acervo-drift') {
    throw "Caso 9: mudança Domain sem aprovação deveria bloquear no gate; status='$($r9.status)' exit='$code9' stage='$($r9.stage)'."
}
if ($r9.driftDomainsScanned -ne 1) {
    throw "Caso 9: driftDomainsScanned deveria ser 1; obtido '$($r9.driftDomainsScanned)'."
}
if (@($r9.driftFindings | Where-Object { $_.code -eq 'domain-change-requires-confirmation' }).Count -ne 1) {
    throw "Caso 9: driftFindings deveria expor a confirmação condicional de Domain; codes='$(@($r9.driftFindings | ForEach-Object { $_.code }) -join ',')'."
}
if ($null -ne $r9.PSObject.Properties['packageInventory']) {
    throw 'Caso 9: gate Domain deveria bloquear antes de executar o motor Python.'
}

# Caso 10: aprovação exata é repassada; o gate passa e o resultado preserva contagem/evidência
$repo10 = Join-Path $tempRoot 'repo10'
$front10Dir = New-FrontWithObject -RepoRoot $repo10 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$domainGuid10 = 'cccccccc-1111-2222-3333-444444444444'
$domainName10 = 'DomainWrapperAprovado'
$domainFront10 = New-FixtureDomainXml -Name $domainName10 -Guid $domainGuid10 -Description 'descrição nova' -LastUpdate $newStamp
$domainBase10 = New-FixtureDomainXml -Name $domainName10 -Guid $domainGuid10 -Description 'descrição antiga' -LastUpdate $oldStamp
[System.IO.File]::WriteAllText((Join-Path $front10Dir "$domainName10.xml"), $domainFront10, (Get-Utf8NoBomEncoding))
$acervo10 = Join-Path $tempRoot 'acervo10'
New-AcervoWithObject -AcervoRoot $acervo10 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureDomain -AcervoRoot $acervo10 -Name $domainName10 -Xml $domainBase10
$approval10 = [ordered]@{
    kind = 'domain-drift-approvals'
    schemaVersion = 1
    approvals = @([ordered]@{
        objectGuid = $domainGuid10
        field = 'Description'
        locationKind = 'property'
        container = 'Object/Properties'
        partType = ''
        component = 'value'
        enumStoredValue = ''
        oldState = 'value'
        oldValue = 'descrição antiga'
        newState = 'value'
        newValue = 'descrição nova'
    })
}
$approvalPath10 = Join-Path $tempRoot 'domain-approval-exact.json'
[System.IO.File]::WriteAllText($approvalPath10, (ConvertTo-Json -InputObject $approval10 -Depth 8), (Get-Utf8NoBomEncoding))
$r10 = & $scriptPath -RepoRoot $repo10 -FrontName $frontName -AcervoPath $acervo10 -ApprovedDomainChangesPath $approvalPath10 | ConvertFrom-Json
$code10 = $LASTEXITCODE
if ($r10.driftStatus -ne 'pass' -or $r10.driftDomainsScanned -ne 1) {
    throw "Caso 10: aprovação exata deveria liberar o gate e preservar a contagem Domain; driftStatus='$($r10.driftStatus)' domains='$($r10.driftDomainsScanned)'."
}
if (@($r10.driftFindings | Where-Object { $_.code -eq 'domain-change-approved' }).Count -ne 1) {
    throw 'Caso 10: driftFindings deveria preservar a aprovação exata reconhecida pelo gate.'
}
if ($code10 -eq 20 -and $r10.stage -eq 'front-acervo-drift') {
    throw 'Caso 10: gate do wrapper não pode bloquear uma mudança Domain coberta pela aprovação exata.'
}

# Caso 11: duas aprovações exatas de tamanho atravessam o wrapper pelo payload escalar.
$repo11 = Join-Path $tempRoot 'repo11'
$front11Dir = New-FrontWithObject -RepoRoot $repo11 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$attributeName11A = 'attrCrescimentoA'
$attributeGuid11A = 'dddddddd-bbbb-cccc-dddd-eeeeeeeeeeee'
$attributeName11B = 'attrCrescimentoB'
$attributeGuid11B = 'eeeeeeee-bbbb-cccc-dddd-ffffffffffff'
Write-FixtureAttribute -Folder $front11Dir -Name $attributeName11A -Guid $attributeGuid11A -TypeValue 'bas:Numeric' -Length '12' -MaxLength '10'
Write-FixtureAttribute -Folder $front11Dir -Name $attributeName11B -Guid $attributeGuid11B -TypeValue 'bas:Numeric' -Length '10' -MaxLength '24'
$acervo11 = Join-Path $tempRoot 'acervo11'
New-AcervoWithObject -AcervoRoot $acervo11 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureAttribute -Folder (Join-Path $acervo11 'Attribute') -Name $attributeName11A -Guid $attributeGuid11A -TypeValue 'bas:Numeric' -Length '10' -MaxLength '10'
Write-FixtureAttribute -Folder (Join-Path $acervo11 'Attribute') -Name $attributeName11B -Guid $attributeGuid11B -TypeValue 'bas:Numeric' -Length '10' -MaxLength '20'
$approval11A = "$attributeGuid11A|Length|10|12"
$approval11B = "$attributeGuid11B|AttMaxLen|20|24"
$r11 = & $scriptPath -RepoRoot $repo11 -FrontName $frontName -AcervoPath $acervo11 -ApprovedAttributeSizeGrowth @($approval11A, $approval11B) | ConvertFrom-Json
$code11 = $LASTEXITCODE
$authorizedFindings11 = @($r11.driftFindings | Where-Object { $_.code -eq 'front-attribute-size-growth-authorized' })
if ($r11.driftStatus -ne 'pass' -or $r11.stage -eq 'front-acervo-drift' -or $authorizedFindings11.Count -ne 2) {
    throw "Caso 11: duas aprovações exatas deveriam passar pelo wrapper; status='$($r11.status)' driftStatus='$($r11.driftStatus)' exit='$code11' aprovações aceitas='$($authorizedFindings11.Count)'."
}
if (@($authorizedFindings11 | ForEach-Object { $_.objectGuid } | Sort-Object -Unique).Count -ne 2) {
    throw 'Caso 11: o gate não preservou as duas identidades Attribute aprovadas.'
}

# Caso 12: GUID de Domain no PackagedModule com estrutura real bloqueia antes do motor Python.
$repo12 = Join-Path $tempRoot 'repo12'
$front12Dir = New-FrontWithObject -RepoRoot $repo12 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$domainGuid12 = 'f0123456-1111-2222-3333-444444444444'
$domainName12 = 'DomainWrapperEmbutido'
$domainFront12 = New-FixtureDomainXml -Name $domainName12 -Guid $domainGuid12 -Description 'Domain autônomo' -LastUpdate $newStamp
[System.IO.File]::WriteAllText((Join-Path $front12Dir "$domainName12.xml"), $domainFront12, (Get-Utf8NoBomEncoding))
$acervo12 = Join-Path $tempRoot 'acervo12'
New-AcervoWithObject -AcervoRoot $acervo12 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
[void](New-Item -ItemType Directory -Path (Join-Path $acervo12 'Domain') -Force)
$packagedModuleXml12 = '<Object type="c88fffcd-b6f8-0000-8fec-00b5497e2117" name="Package" guid="e0123456-aaaa-bbbb-cccc-123456789abc"><Part type="ed1b7b1c-2aaf-46eb-9ec5-db348f6fa3fc"><ExportFile><Objects>' +
    $domainFront12 +
    '</Objects></ExportFile></Part></Object>'
$packagedModuleDir12 = Join-Path $acervo12 'PackagedModule'
[void](New-Item -ItemType Directory -Path $packagedModuleDir12 -Force)
[System.IO.File]::WriteAllText((Join-Path $packagedModuleDir12 'Package.xml'), $packagedModuleXml12, (Get-Utf8NoBomEncoding))
$r12 = & $scriptPath -RepoRoot $repo12 -FrontName $frontName -AcervoPath $acervo12 | ConvertFrom-Json
$code12 = $LASTEXITCODE
if ($r12.status -ne 'bloqueado' -or $code12 -ne 20 -or $r12.stage -ne 'front-acervo-drift' -or $r12.driftStatus -ne 'fail') {
    throw "Caso 12: GUID Domain embutido deveria bloquear no gate; status='$($r12.status)' exit='$code12' stage='$($r12.stage)' driftStatus='$($r12.driftStatus)'."
}
if ($r12.driftDomainsScanned -ne 1 -or @($r12.driftFindings | Where-Object { $_.code -eq 'front-domain-packagedmodule-identity-collision' }).Count -ne 1) {
    throw 'Caso 12: wrapper deveria expor a contagem Domain e a colisão encontrada no PackagedModule.'
}
if ($null -ne $r12.PSObject.Properties['packageInventory']) {
    throw 'Caso 12: colisão Domain embutida deveria bloquear antes de executar o motor Python.'
}

# Caso 13: caminho vazio explicito de aprovacao SDT bloqueia no wrapper antes do gate.
$repo13 = Join-Path $tempRoot 'repo13'
[void](New-FrontWithObject -RepoRoot $repo13 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp)
$acervo13 = Join-Path $tempRoot 'acervo13'
New-AcervoWithObject -AcervoRoot $acervo13 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
$r13 = & $scriptPath -RepoRoot $repo13 -FrontName $frontName -AcervoPath $acervo13 -ApprovedSdtItemGuidChurnPath '' | ConvertFrom-Json
$code13 = $LASTEXITCODE
if ($code13 -ne 20 -or $r13.status -ne 'bloqueado' -or $r13.stage -ne 'front-acervo-drift') {
    throw "Caso 13: caminho vazio de aprovacao SDT deveria bloquear com exit 20; status='$($r13.status)' exit='$code13' stage='$($r13.stage)'."
}
if (@($r13.blockingReasons | Where-Object { $_ -like 'autorizacao explicita invalida: caminho de autorizacoes vazio*' }).Count -ne 1) {
    throw "Caso 13: motivo de bloqueio inesperado: $(@($r13.blockingReasons) -join '; ')."
}

# Caso 14: autorizacao SDT invalida com troca de GUID expoe approvalStatus/Reason no wrapper.
$repo14 = Join-Path $tempRoot 'repo14'
$frontDir14 = New-FrontWithObject -RepoRoot $repo14 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
Remove-Item -LiteralPath (Join-Path $frontDir14 "$objName.xml")
$sdtGuid14 = '61111111-1111-1111-1111-111111111111'
$sdtOldItem14 = '63333333-3333-3333-3333-333333333333'
$sdtNewItem14 = '64444444-4444-4444-4444-444444444444'
$sdtFrontXml14 = @"
<Object type="447527b5-9210-4523-898b-5dccb17be60a" name="SdtTeste" fullyQualifiedName="SdtTeste" guid="$sdtGuid14" lastUpdate="$newStamp">
  <Properties>
    <Property><Name>Name</Name><Value>SdtTeste</Value></Property>
  </Properties>
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="Nivel1">
      <LevelInfo name="Nivel1" guid="22222222-2222-2222-2222-222222222222" />
      <Item name="Campo1" guid="$sdtNewItem14" />
    </Level>
  </Part>
</Object>
"@
[System.IO.File]::WriteAllText((Join-Path $frontDir14 'SdtTeste.xml'), $sdtFrontXml14, (Get-Utf8NoBomEncoding))
$acervo14 = Join-Path $tempRoot 'acervo14'
[void](New-Item -ItemType Directory -Path (Join-Path $acervo14 'SDT') -Force)
$sdtAcervoXml14 = @"
<Object type="447527b5-9210-4523-898b-5dccb17be60a" name="SdtTeste" fullyQualifiedName="SdtTeste" guid="$sdtGuid14" lastUpdate="$oldStamp">
  <Properties>
    <Property><Name>Name</Name><Value>SdtTeste</Value></Property>
  </Properties>
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="Nivel1">
      <LevelInfo name="Nivel1" guid="22222222-2222-2222-2222-222222222222" />
      <Item name="Campo1" guid="$sdtOldItem14" />
    </Level>
  </Part>
</Object>
"@
[System.IO.File]::WriteAllText((Join-Path $acervo14 'SDT\SdtTeste.xml'), $sdtAcervoXml14, (Get-Utf8NoBomEncoding))
$invalidApproval14 = Join-Path $tempRoot 'approval-invalida14.json'
[System.IO.File]::WriteAllText($invalidApproval14, 'isto nao e json {', (Get-Utf8NoBomEncoding))
$r14 = & $scriptPath -RepoRoot $repo14 -FrontName $frontName -AcervoPath $acervo14 -ApprovedSdtItemGuidChurnPath $invalidApproval14 | ConvertFrom-Json
$code14 = $LASTEXITCODE
if ($code14 -ne 20 -or $r14.status -ne 'bloqueado' -or $r14.stage -ne 'front-acervo-drift') {
    throw "Caso 14: autorizacao invalida com troca SDT deveria bloquear com exit 20; status='$($r14.status)' exit='$code14' stage='$($r14.stage)'."
}
if ($null -eq $r14.PSObject.Properties['driftSdtItemGuidChurn'] -or $r14.driftSdtItemGuidChurn.approvalStatus -ne 'invalid') {
    throw "Caso 14: wrapper deveria projetar driftSdtItemGuidChurn.approvalStatus='invalid'."
}
if ([string]::IsNullOrWhiteSpace([string]$r14.driftSdtItemGuidChurn.approvalReason)) {
    throw 'Caso 14: wrapper deveria projetar approvalReason da autorizacao invalida.'
}
$reasons14 = (@($r14.blockingReasons) -join ' ')
if ($reasons14 -notmatch 'autorizacao explicita invalida' -or $reasons14 -notmatch 'JSON de autorizacoes') {
    throw "Caso 14: blockingReasons deveria expor o motivo real da autorizacao SDT invalida; obtido '$reasons14'."
}
$wrapperParameterNames = @((Get-Command $scriptPath).ScriptBlock.Ast.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })
$expectedWrapperOrder = @(
    'RepoRoot', 'FrontName', 'NN', 'TemplatePackagePath', 'AcervoPath',
    'ApprovedAttributeSizeGrowth', 'ApprovedDomainChangesPath', 'ReportPath',
    'ApprovedSdtItemGuidChurnPath', 'ApprovedAttributeChangesPath'
)
if (($wrapperParameterNames -join ',') -ne ($expectedWrapperOrder -join ',')) {
    throw "Caso 14: ordem dos parametros do wrapper alterada; obtido '$($wrapperParameterNames -join ',')'."
}

# Caso 15: autorizacao SDT com caminho relativo resolve pela localizacao do PowerShell no wrapper.
$repo15 = Join-Path $tempRoot 'repo15'
$frontDir15 = New-FrontWithObject -RepoRoot $repo15 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
Remove-Item -LiteralPath (Join-Path $frontDir15 "$objName.xml")
$sdtGuid15 = '62111111-1111-1111-1111-111111111111'
$sdtOldItem15 = '65333333-3333-3333-3333-333333333333'
$sdtNewItem15 = '66444444-4444-4444-4444-444444444444'
$sdtFrontXml15 = @"
<Object type="447527b5-9210-4523-898b-5dccb17be60a" name="SdtTeste15" fullyQualifiedName="SdtTeste15" guid="$sdtGuid15" lastUpdate="$newStamp">
  <Properties>
    <Property><Name>Name</Name><Value>SdtTeste15</Value></Property>
  </Properties>
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="Nivel1">
      <LevelInfo name="Nivel1" guid="22222222-2222-2222-2222-222222222222" />
      <Item name="Campo1" guid="$sdtNewItem15" />
    </Level>
  </Part>
</Object>
"@
[System.IO.File]::WriteAllText((Join-Path $frontDir15 'SdtTeste15.xml'), $sdtFrontXml15, (Get-Utf8NoBomEncoding))
$acervo15 = Join-Path $tempRoot 'acervo15'
[void](New-Item -ItemType Directory -Path (Join-Path $acervo15 'SDT') -Force)
$sdtAcervoXml15 = @"
<Object type="447527b5-9210-4523-898b-5dccb17be60a" name="SdtTeste15" fullyQualifiedName="SdtTeste15" guid="$sdtGuid15" lastUpdate="$oldStamp">
  <Properties>
    <Property><Name>Name</Name><Value>SdtTeste15</Value></Property>
  </Properties>
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="Nivel1">
      <LevelInfo name="Nivel1" guid="22222222-2222-2222-2222-222222222222" />
      <Item name="Campo1" guid="$sdtOldItem15" />
    </Level>
  </Part>
</Object>
"@
[System.IO.File]::WriteAllText((Join-Path $acervo15 'SDT\SdtTeste15.xml'), $sdtAcervoXml15, (Get-Utf8NoBomEncoding))
$approvalDir15 = Join-Path $tempRoot 'approvals15'
[void](New-Item -ItemType Directory -Path $approvalDir15 -Force)
$approvalName15 = 'sdt-relative-approval15.json'
$approval15 = [ordered]@{
    kind = 'sdt-item-guid-churn-approvals'
    schemaVersion = 1
    changes = @([ordered]@{ objectGuid = $sdtGuid15; elementKind = 'Item'; groupPath = ''; elementName = 'Campo1'; oldGuid = $sdtOldItem15; newGuid = $sdtNewItem15 })
}
[System.IO.File]::WriteAllText((Join-Path $approvalDir15 $approvalName15), (ConvertTo-Json -InputObject $approval15 -Depth 6), (Get-Utf8NoBomEncoding))
$originalPsLocation15 = (Get-Location).Path
$originalProcessCwd15 = [System.IO.Directory]::GetCurrentDirectory()
try {
    Push-Location -LiteralPath $approvalDir15
    [System.IO.Directory]::SetCurrentDirectory($tempRoot)
    if ([System.IO.File]::Exists($approvalName15)) { throw 'Caso 15: pre-condicao falhou; autorizacao nao deveria existir no CWD do processo.' }
    $r15 = & $scriptPath -RepoRoot $repo15 -FrontName $frontName -AcervoPath $acervo15 -ApprovedSdtItemGuidChurnPath $approvalName15 | ConvertFrom-Json
    if ($r15.driftStatus -ne 'pass') {
        throw "Caso 15: autorizacao SDT relativa deveria resolver pela localizacao do PowerShell; status='$($r15.status)' driftStatus='$($r15.driftStatus)' stage='$($r15.stage)'."
    }
    $sdtProjected15 = $null
    if ($null -ne $r15.PSObject.Properties['driftSdtItemGuidChurn']) { $sdtProjected15 = $r15.driftSdtItemGuidChurn }
    if ($null -eq $sdtProjected15 -or $sdtProjected15.approvalStatus -ne 'valid-applied') {
        throw 'Caso 15: wrapper deveria projetar approvalStatus=valid-applied para a autorizacao SDT relativa.'
    }
} finally {
    [System.IO.Directory]::SetCurrentDirectory($originalProcessCwd15)
    Pop-Location
    Set-Location -LiteralPath $originalPsLocation15
}

# Caso 16: autorizacao Domain com caminho relativo resolve pela localizacao do PowerShell no wrapper.
$repo16 = Join-Path $tempRoot 'repo16'
$frontDir16 = New-FrontWithObject -RepoRoot $repo16 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$domainGuid16 = 'cdcdcdcd-1111-2222-3333-444444444444'
$domainName16 = 'DomainWrapperRelativo'
$domainFront16 = New-FixtureDomainXml -Name $domainName16 -Guid $domainGuid16 -Description 'descricao nova' -LastUpdate $newStamp
$domainBase16 = New-FixtureDomainXml -Name $domainName16 -Guid $domainGuid16 -Description 'descricao antiga' -LastUpdate $oldStamp
[System.IO.File]::WriteAllText((Join-Path $frontDir16 "$domainName16.xml"), $domainFront16, (Get-Utf8NoBomEncoding))
$acervo16 = Join-Path $tempRoot 'acervo16'
New-AcervoWithObject -AcervoRoot $acervo16 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
Write-FixtureDomain -AcervoRoot $acervo16 -Name $domainName16 -Xml $domainBase16
$approvalDir16 = Join-Path $tempRoot 'approvals16'
[void](New-Item -ItemType Directory -Path $approvalDir16 -Force)
$approvalName16 = 'domain-relative-approval16.json'
$approval16 = [ordered]@{
    kind = 'domain-drift-approvals'
    schemaVersion = 1
    approvals = @([ordered]@{
        objectGuid = $domainGuid16
        field = 'Description'
        locationKind = 'property'
        container = 'Object/Properties'
        partType = ''
        component = 'value'
        enumStoredValue = ''
        oldState = 'value'
        oldValue = 'descricao antiga'
        newState = 'value'
        newValue = 'descricao nova'
    })
}
[System.IO.File]::WriteAllText((Join-Path $approvalDir16 $approvalName16), (ConvertTo-Json -InputObject $approval16 -Depth 8), (Get-Utf8NoBomEncoding))
$originalPsLocation16 = (Get-Location).Path
$originalProcessCwd16 = [System.IO.Directory]::GetCurrentDirectory()
try {
    Push-Location -LiteralPath $approvalDir16
    [System.IO.Directory]::SetCurrentDirectory($tempRoot)
    if ([System.IO.File]::Exists($approvalName16)) { throw 'Caso 16: pre-condicao falhou; autorizacao nao deveria existir no CWD do processo.' }
    $r16 = & $scriptPath -RepoRoot $repo16 -FrontName $frontName -AcervoPath $acervo16 -ApprovedDomainChangesPath $approvalName16 | ConvertFrom-Json
    if ($r16.driftStatus -ne 'pass' -or $r16.driftDomainsScanned -ne 1) {
        throw "Caso 16: autorizacao Domain relativa deveria resolver pela localizacao do PowerShell; status='$($r16.status)' driftStatus='$($r16.driftStatus)' stage='$($r16.stage)' domains='$($r16.driftDomainsScanned)'."
    }
    if (@($r16.driftFindings | Where-Object { $_.code -eq 'domain-change-approved' }).Count -ne 1) {
        throw 'Caso 16: driftFindings deveria preservar a aprovacao Domain aplicada.'
    }
} finally {
    [System.IO.Directory]::SetCurrentDirectory($originalProcessCwd16)
    Pop-Location
    Set-Location -LiteralPath $originalPsLocation16
}

# Caso 17: caminho vazio explicito em -ApprovedAttributeChangesPath bloqueia com exit 20.
$repo17 = Join-Path $tempRoot 'repo17'
[void](New-FrontWithObject -RepoRoot $repo17 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp)
$acervo17 = Join-Path $tempRoot 'acervo17'
New-AcervoWithObject -AcervoRoot $acervo17 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
$r17 = & $scriptPath -RepoRoot $repo17 -FrontName $frontName -AcervoPath $acervo17 -ApprovedAttributeChangesPath '' | ConvertFrom-Json
$code17 = $LASTEXITCODE
if ($code17 -ne 20 -or $r17.status -ne 'bloqueado' -or $r17.stage -ne 'front-acervo-drift' -or (@($r17.blockingReasons) -join ' ') -notmatch 'vazio') {
    throw "Caso 17: caminho vazio explicito em ApprovedAttributeChangesPath deveria bloquear com exit 20; status='$($r17.status)' exit='$code17' stage='$($r17.stage)'."
}

# Caso 18: JSON invalido em -ApprovedAttributeChangesPath bloqueia com exit 20.
$badAttrApproval18 = Join-Path $tempRoot 'bad-attr-approval18.json'
[System.IO.File]::WriteAllText($badAttrApproval18, '{bad', (Get-Utf8NoBomEncoding))
$r18 = & $scriptPath -RepoRoot $repo17 -FrontName $frontName -AcervoPath $acervo17 -ApprovedAttributeChangesPath $badAttrApproval18 | ConvertFrom-Json
$code18 = $LASTEXITCODE
if ($code18 -ne 20 -or $r18.status -ne 'bloqueado' -or $r18.stage -ne 'front-acervo-drift') {
    throw "Caso 18: JSON invalido em ApprovedAttributeChangesPath deveria bloquear com exit 20; status='$($r18.status)' exit='$code18' stage='$($r18.stage)'."
}

# Caso 19: aprovacao valida de Attribute (com <Object> na frente) e caminho relativo pela localizacao do PowerShell.
$repo19 = Join-Path $tempRoot 'repo19'
$frontDir19 = New-FrontWithObject -RepoRoot $repo19 -FrontName $frontName -Name $objName -Guid $objGuid -LastUpdate $newStamp
$acervo19 = Join-Path $tempRoot 'acervo19'
New-AcervoWithObject -AcervoRoot $acervo19 -Name $objName -Guid $objGuid -LastUpdate $oldStamp
[void](New-Item -ItemType Directory -Path (Join-Path $acervo19 'Attribute') -Force)
$attrGuid19 = 'dddddddd-4444-4444-4444-444444444444'
$attrFrontXml19 = @"
<Attribute name="AttrRelativo19" fullyQualifiedName="AttrRelativo19" guid="$attrGuid19">
  <Properties>
    <Property><Name>idBasedOn</Name><Value>Domain:DomB</Value></Property>
  </Properties>
</Attribute>
"@
$attrBaseXml19 = @"
<Attribute name="AttrRelativo19" fullyQualifiedName="AttrRelativo19" guid="$attrGuid19">
  <Properties>
    <Property><Name>idBasedOn</Name><Value>Domain:DomA</Value></Property>
  </Properties>
</Attribute>
"@
[System.IO.File]::WriteAllText((Join-Path $frontDir19 'AttrRelativo19.xml'), $attrFrontXml19, (Get-Utf8NoBomEncoding))
[System.IO.File]::WriteAllText((Join-Path (Join-Path $acervo19 'Attribute') 'AttrRelativo19.xml'), $attrBaseXml19, (Get-Utf8NoBomEncoding))
$approvalDir19 = Join-Path $tempRoot 'approvals19'
[void](New-Item -ItemType Directory -Path $approvalDir19 -Force)
$approvalName19 = 'attr-relative-approval19.json'
$approval19 = [ordered]@{
    kind = 'attribute-drift-approvals'
    schemaVersion = 1
    approvals = @([ordered]@{
        objectGuid = $attrGuid19
        field = 'idBasedOn'
        oldValue = 'Domain:DomA'
        newValue = 'Domain:DomB'
    })
}
[System.IO.File]::WriteAllText((Join-Path $approvalDir19 $approvalName19), (ConvertTo-Json -InputObject $approval19 -Depth 6), (Get-Utf8NoBomEncoding))
$origPsLoc19 = (Get-Location).Path
$origCwd19 = [System.IO.Directory]::GetCurrentDirectory()
try {
    Push-Location -LiteralPath $approvalDir19
    [System.IO.Directory]::SetCurrentDirectory($tempRoot)
    if ([System.IO.File]::Exists($approvalName19)) { throw 'Caso 19: pre-condicao falhou; autorizacao nao deveria existir no CWD do processo.' }
    $r19 = & $scriptPath -RepoRoot $repo19 -FrontName $frontName -AcervoPath $acervo19 -ApprovedAttributeChangesPath $approvalName19 | ConvertFrom-Json
    if ($r19.driftStatus -ne 'pass') {
        throw "Caso 19: aprovacao Attribute relativa deveria liberar o gate; status='$($r19.status)' driftStatus='$($r19.driftStatus)' stage='$($r19.stage)' reasons='$((@($r19.blockingReasons)) -join '; ')'."
    }
    if (@($r19.driftFindings | Where-Object { $_.code -eq 'front-attribute-change-approved' }).Count -ne 1) {
        throw 'Caso 19: driftFindings deveria conter front-attribute-change-approved.'
    }
} finally {
    [System.IO.Directory]::SetCurrentDirectory($origCwd19)
    Pop-Location
    Set-Location -LiteralPath $origPsLoc19
}

# Caso 20: pacote cirurgico somente com <Attribute> top-level (0 <Object> + 2 <Attribute>).
$metadataText20 = @'
## KMW
| Campo | Valor |
|---|---|
| MajorVersion | 18 |
| MinorVersion | 0 |
| Build | 1 |

## Source
| Campo | Valor |
|---|---|
| kb (GUID) | aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa |
| username | tester |
| UNCPath | c:\kb\test |

## Source/Version
| Campo | Valor |
|---|---|
| guid | bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb |
| name | Trunk |
'@
$repo20 = Join-Path $tempRoot 'repo20'
$frontDir20 = Join-Path $repo20 'ObjetosGeradosParaImportacaoNaKbNoGenexus' $frontName
$acervo20 = Join-Path $tempRoot 'acervo20'
[void](New-Item -ItemType Directory -Path $frontDir20 -Force)
[void](New-Item -ItemType Directory -Path (Join-Path $acervo20 'Attribute') -Force)
[System.IO.File]::WriteAllText((Join-Path $repo20 'kb-source-metadata.md'), $metadataText20, (Get-Utf8NoBomEncoding))
$attrGuid20A = '11111111-2222-3333-4444-555555555501'
$attrGuid20B = '11111111-2222-3333-4444-555555555502'
foreach ($entry20 in @(
    @{ name = 'AttrOnly20A'; guid = $attrGuid20A },
    @{ name = 'AttrOnly20B'; guid = $attrGuid20B }
)) {
    $frontAttr20 = @"
<Attribute name="$($entry20.name)" fullyQualifiedName="$($entry20.name)" guid="$($entry20.guid)">
  <Properties>
    <Property><Name>idBasedOn</Name><Value>Domain:DomB</Value></Property>
  </Properties>
</Attribute>
"@
    $baseAttr20 = @"
<Attribute name="$($entry20.name)" fullyQualifiedName="$($entry20.name)" guid="$($entry20.guid)">
  <Properties>
    <Property><Name>idBasedOn</Name><Value>Domain:DomA</Value></Property>
  </Properties>
</Attribute>
"@
    [System.IO.File]::WriteAllText((Join-Path $frontDir20 "$($entry20.name).xml"), $frontAttr20, (Get-Utf8NoBomEncoding))
    [System.IO.File]::WriteAllText((Join-Path (Join-Path $acervo20 'Attribute') "$($entry20.name).xml"), $baseAttr20, (Get-Utf8NoBomEncoding))
}
$approvalPath20 = Join-Path $tempRoot 'approval20.json'
$approval20 = [ordered]@{
    kind = 'attribute-drift-approvals'
    schemaVersion = 1
    approvals = @(
        [ordered]@{ objectGuid = $attrGuid20A; field = 'idBasedOn'; oldValue = 'Domain:DomA'; newValue = 'Domain:DomB' },
        [ordered]@{ objectGuid = $attrGuid20B; field = 'idBasedOn'; oldValue = 'Domain:DomA'; newValue = 'Domain:DomB' }
    )
}
[System.IO.File]::WriteAllText($approvalPath20, (ConvertTo-Json -InputObject $approval20 -Depth 6), (Get-Utf8NoBomEncoding))
$r20 = & $scriptPath -RepoRoot $repo20 -FrontName $frontName -AcervoPath $acervo20 -ApprovedAttributeChangesPath $approvalPath20 | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or $r20.objectCount -ne 0 -or $r20.topLevelAttrCount -ne 2 -or $r20.topLevelAttrSource -ne 'front') {
    throw "Caso 20: pacote somente de Attribute deveria passar; exit='$LASTEXITCODE' status='$($r20.status)' objectCount='$($r20.objectCount)' topLevelAttrCount='$($r20.topLevelAttrCount)' reasons='$((@($r20.blockingReasons)) -join '; ')'."
}
if ($r20.packageInventory.totalObjects -ne 0 -or $r20.packageInventory.totalAttributes -ne 2 -or $r20.packageInventory.selectiveExport -or $r20.packageInventory.attributesTopLevelUnreconciled) {
    throw "Caso 20: packageInventory inesperado para 0 Object + 2 Attribute: $($r20.packageInventory | ConvertTo-Json -Compress)"
}
if (@($r20.information | Where-Object { $_ -match '^attributes-only-package:' }).Count -ne 1) {
    throw 'Caso 20: information deveria conter attributes-only-package.'
}
$envGatePath = Join-Path $PSScriptRoot 'Test-GeneXusImportFileEnvelope.ps1'
$env20 = & $envGatePath -InputPath $r20.outputPath | ConvertFrom-Json
if ($env20.status -ne 'apto para prosseguir' -or $env20.objectCount -ne 0 -or $env20.attributeCount -ne 2 -or $env20.checks.objectsNotEmpty -or -not $env20.checks.attributesNotEmpty -or -not $env20.checks.attributesValid) {
    throw "Caso 20: gate de envelope deveria aprovar pacote somente de Attribute; obtido $($env20 | ConvertTo-Json -Depth 6 -Compress)"
}

# Caso 21: frente vazia (0 <Object> + 0 <Attribute>) continua bloqueada.
$repo21 = Join-Path $tempRoot 'repo21'
$frontDir21 = Join-Path $repo21 'ObjetosGeradosParaImportacaoNaKbNoGenexus' $frontName
$acervo21 = Join-Path $tempRoot 'acervo21'
[void](New-Item -ItemType Directory -Path $frontDir21 -Force)
[void](New-Item -ItemType Directory -Path $acervo21 -Force)
[System.IO.File]::WriteAllText((Join-Path $repo21 'kb-source-metadata.md'), $metadataText20, (Get-Utf8NoBomEncoding))
$r21 = & $scriptPath -RepoRoot $repo21 -FrontName $frontName -AcervoPath $acervo21 | ConvertFrom-Json
if ($LASTEXITCODE -eq 0 -or $r21.status -ne 'bloqueado') {
    throw "Caso 21: frente vazia deveria continuar bloqueada; exit='$LASTEXITCODE' status='$($r21.status)'."
}

# Caso 22: validacao fail-closed de Test-GeneXusImportFileEnvelope.ps1 para <Objects> vazio.
$envBaseHeader = '<ExportFile><KMW><MajorVersion>18</MajorVersion><MinorVersion>0</MinorVersion><Build>1</Build></KMW><Source kb="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" username="u" UNCPath="c:\kb"><Version guid="bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb" name="v" /></Source>'
$envBaseFooter = '<Dependencies /><ObjectsIdentityMapping /></ExportFile>'
$envCases22 = @(
    @{ label = 'self-closing-ok'; xml = "$envBaseHeader<Objects /><Attributes><Attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes>$envBaseFooter"; expectOk = $true; expectCode = 'attributes-only-package' },
    @{ label = 'no-attributes'; xml = "$envBaseHeader<Objects />$envBaseFooter"; expectOk = $false; expectCode = 'objects-empty' },
    @{ label = 'empty-attributes'; xml = "$envBaseHeader<Objects /><Attributes />$envBaseFooter"; expectOk = $false; expectCode = 'objects-empty' },
    @{ label = 'dup-attributes'; xml = "$envBaseHeader<Objects /><Attributes><Attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes><Attributes><Attribute name=""A2"" guid=""$attrGuid20B"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attributes-duplicate-block' },
    @{ label = 'text-in-attributes'; xml = "$envBaseHeader<Objects /><Attributes>solto<Attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attributes-text-content' },
    @{ label = 'cdata-in-attributes'; xml = "$envBaseHeader<Objects /><Attributes><![CDATA[solto]]><Attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attributes-text-content' },
    @{ label = 'lowercase-attribute'; xml = "$envBaseHeader<Objects /><Attributes><attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attributes-invalid-child-element' },
    @{ label = 'pi-in-attributes'; xml = "$envBaseHeader<Objects /><Attributes><?target foo?><Attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attributes-xml-declaration' },
    @{ label = 'invalid-child'; xml = "$envBaseHeader<Objects /><Attributes><Object name=""O1"" guid=""$attrGuid20A"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attributes-invalid-child-element' },
    @{ label = 'missing-guid'; xml = "$envBaseHeader<Objects /><Attributes><Attribute name=""A1"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attribute-guid-missing' },
    @{ label = 'placeholder-guid'; xml = "$envBaseHeader<Objects /><Attributes><Attribute name=""A1"" guid=""PLACEHOLDER-GUID"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attribute-guid-placeholder' },
    @{ label = 'invalid-guid'; xml = "$envBaseHeader<Objects /><Attributes><Attribute name=""A1"" guid=""not-a-guid"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attribute-guid-invalid' },
    @{ label = 'zero-guid'; xml = "$envBaseHeader<Objects /><Attributes><Attribute name=""A1"" guid=""00000000-0000-0000-0000-000000000000"" /></Attributes>$envBaseFooter"; expectOk = $false; expectCode = 'attribute-guid-zero' }
)
foreach ($ec22 in $envCases22) {
    $ecPath22 = Join-Path $tempRoot "env22-$($ec22.label).import_file.xml"
    [System.IO.File]::WriteAllText($ecPath22, $ec22.xml, (Get-Utf8NoBomEncoding))
    $er22 = & $envGatePath -InputPath $ecPath22 | ConvertFrom-Json
    if ($ec22.expectOk) {
        if ($er22.status -ne 'apto para prosseguir' -or @($er22.information | Where-Object { $_ -match "^$($ec22.expectCode):" }).Count -ne 1) {
            throw "Caso 22 ($($ec22.label)): esperado apto para prosseguir com $($ec22.expectCode); obtido $($er22 | ConvertTo-Json -Depth 6 -Compress)"
        }
    } else {
        $reasonsJoined22 = (@($er22.blockingReasons)) -join '; '
        if ($er22.status -ne 'não apto para prosseguir' -or $reasonsJoined22 -notmatch $ec22.expectCode -or $reasonsJoined22 -notmatch 'objects-empty') {
            throw "Caso 22 ($($ec22.label)): esperado bloqueio com $($ec22.expectCode) e objects-empty; obtido status='$($er22.status)' reasons='$reasonsJoined22'"
        }
        if ($ec22.label -eq 'placeholder-guid' -and $er22.checks.noPlaceholderContent) {
            throw 'Caso 22 (placeholder-guid): noPlaceholderContent deve ser false.'
        }
    }
}

# Caso 22b: <Objects> preenchido tambem recusa CDATA solto e nome de elemento em outra caixa.
$objXml22b = "name=""O1"" guid=""$attrGuid20A"" type=""84a12160-f59b-4ad7-a683-ea4481ac23e9"""
$envCases22b = @(
    @{ label = 'object-ok'; objects = "<Object $objXml22b />"; expectCode = $null },
    @{ label = 'object-cdata'; objects = "<![CDATA[solto]]><Object $objXml22b />"; expectCode = 'objects-text-content' },
    @{ label = 'object-lowercase'; objects = "<object $objXml22b />"; expectCode = 'objects-invalid-child-element' }
)
foreach ($ec22b in $envCases22b) {
    $ecPath22b = Join-Path $tempRoot "env22b-$($ec22b.label).import_file.xml"
    [System.IO.File]::WriteAllText($ecPath22b, "$envBaseHeader<Objects>$($ec22b.objects)</Objects>$envBaseFooter", (Get-Utf8NoBomEncoding))
    $er22b = & $envGatePath -InputPath $ecPath22b | ConvertFrom-Json
    $reasons22b = @($er22b.blockingReasons) -join '; '
    if ($null -eq $ec22b.expectCode) {
        if ($er22b.status -ne 'apto para prosseguir') { throw "Caso 22b ($($ec22b.label)): esperado apto; obtido '$($er22b.status)' '$reasons22b'" }
    } elseif ($er22b.status -ne 'não apto para prosseguir' -or $reasons22b -notmatch $ec22b.expectCode) {
        throw "Caso 22b ($($ec22b.label)): esperado $($ec22b.expectCode); obtido '$($er22b.status)' '$reasons22b'"
    }
}

# Caso 23: controle de paridade do validador Python validate_envelope para <Objects> vazio.
$pyEnginePath23 = Join-Path $PSScriptRoot 'New-XpzImportPackage.py'
$pyCheck23 = @'
import importlib.util, sys, xml.etree.ElementTree as ET
spec = importlib.util.spec_from_file_location("pkg_engine", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
hdr = '<ExportFile><KMW><MajorVersion>18</MajorVersion><MinorVersion>0</MinorVersion><Build>1</Build></KMW><Source kb="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" username="u" UNCPath="c:\\kb"><Version guid="bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb" name="v" /></Source>'
ftr = '<Dependencies /><ObjectsIdentityMapping /></ExportFile>'
cases = [
    ("ok", hdr + '<Objects /><Attributes><Attribute name="A1" guid="11111111-2222-3333-4444-555555555501" /></Attributes>' + ftr, True, None),
    ("no-attrs", hdr + '<Objects />' + ftr, False, "objects-empty"),
    ("empty-attrs", hdr + '<Objects /><Attributes />' + ftr, False, "objects-empty"),
    ("dup-attrs", hdr + '<Objects /><Attributes><Attribute name="A1" guid="11111111-2222-3333-4444-555555555501" /></Attributes><Attributes><Attribute name="A2" guid="11111111-2222-3333-4444-555555555502" /></Attributes>' + ftr, False, "attributes-duplicate-block"),
    ("text-before", hdr + '<Objects /><Attributes>solto<Attribute name="A1" guid="11111111-2222-3333-4444-555555555501" /></Attributes>' + ftr, False, "attributes-text-content"),
    ("text-tail", hdr + '<Objects /><Attributes><Attribute name="A1" guid="11111111-2222-3333-4444-555555555501" />solto</Attributes>' + ftr, False, "attributes-text-content"),
    ("cdata", hdr + '<Objects /><Attributes><![CDATA[solto]]><Attribute name="A1" guid="11111111-2222-3333-4444-555555555501" /></Attributes>' + ftr, False, "attributes-text-content"),
    ("lowercase-attribute", hdr + '<Objects /><Attributes><attribute name="A1" guid="11111111-2222-3333-4444-555555555501" /></Attributes>' + ftr, False, "attributes-invalid-child-element"),
    ("pi", hdr + '<Objects /><Attributes><?target foo?><Attribute name="A1" guid="11111111-2222-3333-4444-555555555501" /></Attributes>' + ftr, False, "attributes-xml-declaration"),
    ("invalid-child", hdr + '<Objects /><Attributes><Object name="O1" guid="11111111-2222-3333-4444-555555555501" /></Attributes>' + ftr, False, "attributes-invalid-child-element"),
    ("missing-guid", hdr + '<Objects /><Attributes><Attribute name="A1" /></Attributes>' + ftr, False, "attribute-guid-missing"),
    ("placeholder-guid", hdr + '<Objects /><Attributes><Attribute name="A1" guid="PLACEHOLDER-GUID" /></Attributes>' + ftr, False, "attribute-guid-placeholder"),
    ("invalid-guid", hdr + '<Objects /><Attributes><Attribute name="A1" guid="not-a-guid" /></Attributes>' + ftr, False, "attribute-guid-invalid"),
    ("zero-guid", hdr + '<Objects /><Attributes><Attribute name="A1" guid="00000000-0000-0000-0000-000000000000" /></Attributes>' + ftr, False, "attribute-guid-zero"),
]
for label, raw, expect_ok, expect_code in cases:
    root = ET.fromstring(raw, parser=ET.XMLParser(target=ET.TreeBuilder(insert_pis=True)))
    status, blocking, _ = mod.validate_envelope(root)
    if expect_ok:
        if blocking or status != "apto para prosseguir":
            raise SystemExit(f"Case 23 ({label}): expected pass, got status={status} blocking={blocking}")
    else:
        joined = "; ".join(blocking)
        if not blocking or expect_code not in joined or "objects-empty" not in joined:
            raise SystemExit(f"Case 23 ({label}): expected {expect_code} + objects-empty, got blocking={blocking}")
print("PY_VALIDATE_ATTRIBUTES_ONLY_OK")
'@
$pyCheckOut23 = $pyCheck23 | python - $pyEnginePath23
if ($LASTEXITCODE -ne 0 -or ($pyCheckOut23 -join "`n") -notmatch 'PY_VALIDATE_ATTRIBUTES_ONLY_OK') {
    throw "Caso 23: validate_envelope Python falhou: $($pyCheckOut23 -join '; ')"
}

# Caso 24: os dois validadores recebem os mesmos arquivos e devem dar os mesmos codigos bloqueantes.
$okObject24 = "<Object $objXml22b />"
$okAttributes24 = "<Attributes><Attribute name=""A1"" guid=""$attrGuid20A"" /></Attributes>"
$extraCases24 = [ordered]@{
    'objects-cdata-attributes' = "<Objects><![CDATA[solto]]></Objects>$okAttributes24"
    'objects-text-attributes'  = "<Objects>solto</Objects>$okAttributes24"
    'objects-pi-attributes'    = "<Objects><?alvo x?></Objects>$okAttributes24"
    'objects-text-tail'        = "<Objects>$($okObject24)solto</Objects>"
    'objects-pi'               = "<Objects><?alvo x?>$okObject24</Objects>"
    'objects-comment'          = "<Objects><!--c-->$okObject24</Objects>"
}
foreach ($label24 in $extraCases24.Keys) {
    [System.IO.File]::WriteAllText((Join-Path $tempRoot "env24-$label24.import_file.xml"), "$envBaseHeader$($extraCases24[$label24])$envBaseFooter", (Get-Utf8NoBomEncoding))
}
$files24 = @(Get-ChildItem -LiteralPath $tempRoot -Filter 'env2*.import_file.xml' -File | Sort-Object Name)
$pyCheck24 = @'
import importlib.util, json, sys, xml.etree.ElementTree as ET
spec = importlib.util.spec_from_file_location("pkg_engine", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
out = {}
for path in sys.argv[2:]:
    root = ET.parse(path, parser=ET.XMLParser(target=ET.TreeBuilder(insert_pis=True))).getroot()
    out[path] = sorted({item.split(":")[0] for item in mod.validate_envelope(root)[1]})
print(json.dumps(out))
'@
$pyCodes24 = $pyCheck24 | python - $pyEnginePath23 @($files24.FullName) | ConvertFrom-Json -AsHashtable
if ($LASTEXITCODE -ne 0 -or $files24.Count -lt 20) { throw "Caso 24: validador Python falhou ou faltam arquivos ($($files24.Count))." }
foreach ($file24 in $files24) {
    $ps24 = & $envGatePath -InputPath $file24.FullName | ConvertFrom-Json
    $psCodes24 = @($ps24.blockingReasons | ForEach-Object { ([string]$_).Split(':')[0] } | Sort-Object -Unique) -join ','
    $py24 = @($pyCodes24[$file24.FullName] | Sort-Object -Unique) -join ','
    if ($psCodes24 -cne $py24) { throw "Caso 24 ($($file24.Name)): PowerShell='$psCodes24' Python='$py24'" }
    if ($file24.Name -match '^env24-objects-(cdata|text|pi)' -and $psCodes24 -notmatch 'objects-(text-content|xml-declaration)') { throw "Caso 24 ($($file24.Name)): deveria bloquear; obtido '$psCodes24'" }
}

# Caso 25: PI antes da raiz do XML da frente nao pode chegar ao pacote aprovado.
$pyCheck25 = @'
import importlib.util, pathlib, sys, xml.etree.ElementTree as ET
spec = importlib.util.spec_from_file_location("pkg_engine", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
front = pathlib.Path(sys.argv[2])
objects, attributes = mod.classify_front_xmls(front)
template = ET.fromstring('<ExportFile><KMW><Build>1</Build></KMW><Source kb="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"><Version guid="bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb" name="v"/></Source><ObjectsIdentityMapping/></ExportFile>')
root = ET.fromstring(mod.build_package_text(template, objects, attributes), parser=ET.XMLParser(target=ET.TreeBuilder(insert_pis=True)))
print(";".join(mod.validate_envelope(root)[1]))
'@
$front25 = Join-Path $tempRoot 'front25'
[void](New-Item -ItemType Directory -Path $front25 -Force)
[System.IO.File]::WriteAllText((Join-Path $front25 'O1.xml'), "<?xml version=""1.0"" encoding=""utf-8""?>`n<?xml-stylesheet href=""x""?>`n$okObject24", (Get-Utf8NoBomEncoding))
$out25 = $pyCheck25 | python - $pyEnginePath23 $front25
if ($LASTEXITCODE -ne 0 -or ($out25 -join '') -notmatch 'objects-xml-declaration') { throw "Caso 25: PI vinda da frente deveria bloquear; obtido '$out25'" }

Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue

Write-Output 'OK: Test-NewXpzImportPackageDriftSelfTest.ps1'
exit 0
