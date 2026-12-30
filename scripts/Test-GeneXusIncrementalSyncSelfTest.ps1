#requires -Version 7.4

<#
.SYNOPSIS
Self-test sintetico da Rodada 3:
1. Sync-GeneXusXpzToXml.ps1 -CaseSensitiveContentCompare (-ceq) detecta mudanca so de caixa.
2. Sync-GeneXusXpzToXml.ps1 -ApprovedOlderOverwritePath permite sobrescrita restrita ao par (guid, lastUpdate).
3. Invoke-GeneXusIncrementalSync.ps1 respeita a trava persistente pendingRenames[] com N>=2 objetos (exit 47).
4. Invoke-GeneXusIncrementalSync.ps1 recusa sync-state.json ausente sem bootstrap explicito (exit 45).
5. Get-IndexObjectsByGuid retorna file_path e Get-XmlObjectNameByGuid resolve o @name real do XML (ex.: ':' sanitizado para '_' no nome do arquivo), evitando falso-positivo de rename em ThemeClass.
6. Invoke-GeneXusIncrementalSync.ps1 recusa -BootstrapExportAll sem -BootstrapFromTimestampUtc com exit 45 (bootstrap-export-all-not-implemented), sem crash de referencia nula.
7. Sync-GeneXusXpzToXml.ps1 via pwsh -NoProfile -File recebe ExpectedItems com 2+ itens unidos por ',' (incluindo ':' no nome) sem erro de parametro duplicado.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $PSCommandPath
$syncScript = Join-Path $scriptDir 'Sync-GeneXusXpzToXml.ps1'
$incScript = Join-Path $scriptDir 'Invoke-GeneXusIncrementalSync.ps1'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("gx-round3-selftest-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

try {
    # 1. Case-sensitive compare (-ceq)
    $dest1 = Join-Path $tmpRoot 'acervo1'
    New-Item -ItemType Directory -Path (Join-Path $dest1 'Domain') -Force | Out-Null
    $guid1 = '11111111-1111-4111-8111-111111111111'
    $xmlLower = @"
<ExportFile>
  <KMW>
    <MajorVersion>4</MajorVersion>
    <MinorVersion>0</MinorVersion>
    <Build>188745</Build>
  </KMW>
  <Objects>
    <Object guid="$guid1" name="DomCase" type="00972a17-9975-449e-aab1-d26165d51393" lastUpdate="2026-12-29T10:00:00.0000000Z" user="test">
      <Properties><Property><Name>Description</Name><Value>hello</Value></Property></Properties>
    </Object>
  </Objects>
</ExportFile>
"@
    $xmlUpper = $xmlLower.Replace('<Value>hello</Value>', '<Value>HELLO</Value>')
    $pkg1a = Join-Path $tmpRoot 'pkg1a.xml'
    $pkg1b = Join-Path $tmpRoot 'pkg1b.xml'
    [System.IO.File]::WriteAllText($pkg1a, $xmlLower, $utf8NoBom)
    [System.IO.File]::WriteAllText($pkg1b, $xmlUpper, $utf8NoBom)

    $rep1a = Join-Path $tmpRoot 'rep1a.json'
    & pwsh -NoProfile -File $syncScript -InputPath $pkg1a -DestinationRoot $dest1 -ReportPath $rep1a -KeepReport | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Case 1a failed: exit=$LASTEXITCODE" }

    # Default (-eq case-insensitive) treats HELLO as unchanged
    $rep1eq = Join-Path $tmpRoot 'rep1eq.json'
    & pwsh -NoProfile -File $syncScript -InputPath $pkg1b -DestinationRoot $dest1 -ReportPath $rep1eq -KeepReport | Out-Null
    $r1eq = Get-Content -LiteralPath $rep1eq -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([int]$r1eq.Summary.Unchanged -ne 1) { throw "Case 1b (default -eq) expected Unchanged=1, got $($r1eq.Summary.Unchanged)" }

    # With -CaseSensitiveContentCompare (-ceq) detects HELLO as updated!
    $rep1ceq = Join-Path $tmpRoot 'rep1ceq.json'
    & pwsh -NoProfile -File $syncScript -InputPath $pkg1b -DestinationRoot $dest1 -ReportPath $rep1ceq -KeepReport -CaseSensitiveContentCompare | Out-Null
    $r1ceq = Get-Content -LiteralPath $rep1ceq -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([int]$r1ceq.Summary.Updated -ne 1) { throw "Case 1c (-ceq) expected Updated=1, got $($r1ceq.Summary.Updated)" }

    # 2. ApprovedOlderOverwritePath
    $xmlOlder = $xmlUpper.Replace('2026-12-29T10:00:00.0000000Z', '2026-12-28T10:00:00.0000000Z').Replace('<Value>HELLO</Value>', '<Value>OLDER</Value>')
    $pkgOld = Join-Path $tmpRoot 'pkgOld.xml'
    [System.IO.File]::WriteAllText($pkgOld, $xmlOlder, $utf8NoBom)

    # Without approval -> skipped-older-lastUpdate
    $rep2a = Join-Path $tmpRoot 'rep2a.json'
    & pwsh -NoProfile -File $syncScript -InputPath $pkgOld -DestinationRoot $dest1 -ReportPath $rep2a -KeepReport -CaseSensitiveContentCompare | Out-Null
    $r2a = Get-Content -LiteralPath $rep2a -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([int]$r2a.Summary.SkippedOlderLastUpdate -ne 1) { throw "Case 2a expected SkippedOlderLastUpdate=1, got $($r2a.Summary.SkippedOlderLastUpdate)" }

    # With exact approval -> updated!
    $apprPath = Join-Path $tmpRoot 'older-approval.json'
    @{ entries = @(@{ guid = $guid1; lastUpdate = '2026-12-28T10:00:00.0000000Z' }) } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $apprPath -Encoding UTF8 -NoNewline
    $rep2b = Join-Path $tmpRoot 'rep2b.json'
    & pwsh -NoProfile -File $syncScript -InputPath $pkgOld -DestinationRoot $dest1 -ReportPath $rep2b -KeepReport -CaseSensitiveContentCompare -ApprovedOlderOverwritePath $apprPath | Out-Null
    $r2b = Get-Content -LiteralPath $rep2b -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([int]$r2b.Summary.Updated -ne 1 -or [int]$r2b.Summary.SkippedOlderLastUpdate -ne 0) {
        throw "Case 2b expected Updated=1/Skipped=0, got Updated=$($r2b.Summary.Updated)/Skipped=$($r2b.Summary.SkippedOlderLastUpdate)"
    }

    # 3. Missing sync-state.json without bootstrap -> exit 45
    $kbRoot = Join-Path $tmpRoot 'parallel-kb'
    $fakeKb = Join-Path $tmpRoot 'fake-kb'
    New-Item -ItemType Directory -Path (Join-Path $kbRoot 'XpzExportadosParaSincronizacao'), (Join-Path $kbRoot 'XpzJaSincronizados'), (Join-Path $kbRoot 'Temp'), $fakeKb -Force | Out-Null
    $log3 = Join-Path $tmpRoot 'log3.json'
    & pwsh -NoProfile -File $incScript -KbPath $fakeKb -ParallelKbRoot $kbRoot -WorkingDirectory (Join-Path $tmpRoot 'wd3') -LogPath $log3 | Out-Null
    $exit3 = $LASTEXITCODE
    if ($exit3 -ne 45) { throw "Case 3 expected exit 45 for missing sync-state.json, got $exit3" }

    # 3b. -BootstrapExportAll without -BootstrapFromTimestampUtc -> exit 45 (not implemented)
    $log3b = Join-Path $tmpRoot 'log3b.json'
    & pwsh -NoProfile -File $incScript -KbPath $fakeKb -ParallelKbRoot $kbRoot -WorkingDirectory (Join-Path $tmpRoot 'wd3b') -LogPath $log3b -BootstrapExportAll | Out-Null
    $exit3b = $LASTEXITCODE
    $r3b = Get-Content -LiteralPath $log3b -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($exit3b -ne 45 -or $r3b.stage -ne 'bootstrap-export-all-not-implemented') {
        throw "Case 3b expected exit=45 stage=bootstrap-export-all-not-implemented, got exit=$exit3b stage=$($r3b.stage)"
    }

    # 4. Persistent pendingRenames[] lock with N=2 objects -> immediate exit 47
    $stateObj = [ordered]@{
        schemaVersion = 1
        kind = 'gx-incremental-sync-state'
        kbGuid = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'
        versionGuid = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'
        physicalKbId = 'TEST|FAKE'
        lastConfirmedTimestampUtc = '2026-12-29T00:00:00.0000000Z'
        maxTimestampSeenUtc = '2026-12-29T00:00:00.0000000Z'
        resolutions = @{}
        pendingRenames = @(
            @{ guid = '11111111-1111-4111-8111-111111111111'; type = 'Domain'; oldName = 'DomA'; newName = 'DomARen'; status = 'pending-consumers-export' },
            @{ guid = '22222222-2222-4222-8222-222222222222'; type = 'Procedure'; oldName = 'ProcB'; newName = 'ProcBRen'; status = 'pending-consumers-export' }
        )
        pendingAttempt = $null
    }
    [System.IO.File]::WriteAllText((Join-Path $kbRoot 'sync-state.json'), ($stateObj | ConvertTo-Json -Depth 8), $utf8NoBom)

    $log4 = Join-Path $tmpRoot 'log4.json'
    & pwsh -NoProfile -File $incScript -KbPath $fakeKb -ParallelKbRoot $kbRoot -WorkingDirectory (Join-Path $tmpRoot 'wd4') -LogPath $log4 | Out-Null
    $exit4 = $LASTEXITCODE
    $r4 = Get-Content -LiteralPath $log4 -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($exit4 -ne 47 -or $r4.stage -ne 'pending-renames-lock' -or [int]$r4.pendingRenamesCount -ne 2) {
        throw "Case 4 expected exit=47 stage=pending-renames-lock count=2, got exit=$exit4 stage=$($r4.stage) count=$($r4.pendingRenamesCount)"
    }

    # 5. Sanitized filename stem (':' -> '_') must NOT look like a rename when XML @name matches live KB
    . (Join-Path $scriptDir 'GeneXusPythonPrerequisite.ps1')
    $incAst = [System.Management.Automation.Language.Parser]::ParseFile($incScript, [ref]$null, [ref]$null)
    $fnNames = @('Get-IndexObjectsByGuid', 'Get-XmlObjectNameByGuid')
    foreach ($fnName in $fnNames) {
        $fnAst = $incAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $fnName }, $false) | Select-Object -First 1
        if ($null -eq $fnAst) { throw "Case 5 failed: function $fnName not found in Invoke-GeneXusIncrementalSync.ps1" }
        Invoke-Expression $fnAst.Extent.Text
    }

    $tcGuid = 'b8894597-d2cf-59a8-b6d8-9acf5ae685b2'
    $tcDir = Join-Path $kbRoot 'ObjetosDaKbEmXml\ThemeClass'
    New-Item -ItemType Directory -Path $tcDir -Force | Out-Null
    $tcXmlPath = Join-Path $tcDir 'ImageHandCenter_hover.xml'
    $tcXml = @"
<ExportFile>
  <Objects>
    <Object guid="$tcGuid" name="ImageHandCenter:hover" type="c9584656-94b6-4ccd-890f-332d11fc2c25" />
  </Objects>
</ExportFile>
"@
    [System.IO.File]::WriteAllText($tcXmlPath, $tcXml, $utf8NoBom)

    $sqlitePath = Join-Path $tmpRoot 'test-index.sqlite'
    $pySeed = @"
import sqlite3, sys
conn = sqlite3.connect(sys.argv[1])
conn.execute("CREATE TABLE objects (guid TEXT, type TEXT, name TEXT, origin TEXT, file_path TEXT)")
conn.execute("INSERT INTO objects VALUES (?, ?, ?, ?, ?)", (sys.argv[2], "ThemeClass", "ImageHandCenter_hover", "local", "ThemeClass/ImageHandCenter_hover.xml"))
conn.commit()
conn.close()
"@
    & python -c $pySeed $sqlitePath $tcGuid
    if ($LASTEXITCODE -ne 0) { throw "Case 5 failed: could not seed sqlite index" }

    $idxMap = Get-IndexObjectsByGuid -SqlitePath $sqlitePath
    if (-not $idxMap.ContainsKey($tcGuid)) { throw "Case 5 failed: guid missing from Get-IndexObjectsByGuid" }
    $idxRow = @($idxMap[$tcGuid])[0]
    if ([string]$idxRow.file_path -ne 'ThemeClass/ImageHandCenter_hover.xml') {
        throw "Case 5 failed: expected file_path ThemeClass/ImageHandCenter_hover.xml, got '$($idxRow.file_path)'"
    }
    $resolvedTcXml = Join-Path (Join-Path $kbRoot 'ObjetosDaKbEmXml') (([string]$idxRow.file_path).Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    $realName = Get-XmlObjectNameByGuid -XmlPath $resolvedTcXml -ExpectedGuid $tcGuid
    if ($realName -cne 'ImageHandCenter:hover') {
        throw "Case 5 failed: expected XML @name 'ImageHandCenter:hover', got '$realName'"
    }
    if ($realName -ceq 'ImageHandCenter:Hover') {
        throw "Case 5 failed: ordinal comparison must still distinguish case-only rename"
    }

    # 7. ExpectedItems with 2+ items joined by ',' via pwsh -NoProfile -File splat (no duplicate parameter error)
    $dest7 = Join-Path $tmpRoot 'acervo7'
    New-Item -ItemType Directory -Path $dest7 -Force | Out-Null
    $guid7a = '33333333-3333-4333-8333-333333333333'
    $guid7b = '44444444-4444-4444-8444-444444444444'
    $pkg7 = Join-Path $tmpRoot 'pkg7.xml'
    $xml7 = @"
<ExportFile>
  <KMW>
    <MajorVersion>4</MajorVersion>
    <MinorVersion>0</MinorVersion>
    <Build>188745</Build>
  </KMW>
  <Objects>
    <Object guid="$guid7a" name="DomMultiA" type="00972a17-9975-449e-aab1-d26165d51393" lastUpdate="2026-12-29T10:00:00.0000000Z" user="test">
      <Properties><Property><Name>Description</Name><Value>a</Value></Property></Properties>
    </Object>
    <Object guid="$guid7b" name="DomMultiB" type="00972a17-9975-449e-aab1-d26165d51393" lastUpdate="2026-12-29T10:00:00.0000000Z" user="test">
      <Properties><Property><Name>Description</Name><Value>b</Value></Property></Properties>
    </Object>
  </Objects>
</ExportFile>
"@
    [System.IO.File]::WriteAllText($pkg7, $xml7, $utf8NoBom)
    $rep7 = Join-Path $tmpRoot 'rep7.json'
    $expected7 = @('Domain:DomMultiA', 'Domain:DomMultiB') -join ','
    $syncArgs7 = @{
        InputPath                   = $pkg7
        DestinationRoot             = $dest7
        ReportPath                  = $rep7
        KeepReport                  = $true
        ExpectedItems               = $expected7
        CaseSensitiveContentCompare = $true
    }
    & pwsh -NoProfile -File $syncScript @syncArgs7 | Out-Null
    $exit7 = $LASTEXITCODE
    if ($exit7 -ne 0) { throw "Case 7 failed: Sync-GeneXusXpzToXml.ps1 exit=$exit7" }
    $r7 = Get-Content -LiteralPath $rep7 -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([int]$r7.Summary.ExpectedItemsCount -ne 2 -or [int]$r7.Summary.ExpectedReturnedCount -ne 2 -or [int]$r7.Summary.ExpectedMissingCount -ne 0) {
        throw "Case 7 failed: expected 2/2/0, got $($r7.Summary.ExpectedItemsCount)/$($r7.Summary.ExpectedReturnedCount)/$($r7.Summary.ExpectedMissingCount)"
    }

    Write-Output 'GENEXUS_INCREMENTAL_SYNC_SELFTEST_OK'
    exit 0
}
finally {
    if (Test-Path -LiteralPath $tmpRoot) {
        Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
