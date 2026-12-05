#requires -Version 7.4

<#
.SYNOPSIS
    Bateria offline da skill xpz-mcp-integrations-setup.

.DESCRIPTION
    Executa os self-tests dos adaptadores e do launcher e um ponta-a-ponta
    instalar/auditar/remover com vendor falso (sem npm ci). O gate do dist real
    fica em Test-McpDistEvidenceSelfTest.ps1 e exige -DistManagedRoot.
#>

[CmdletBinding()]
param(
    [string]$DistManagedRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = $PSScriptRoot
. (Join-Path $scriptDir 'McpIntegrationSupport.ps1')
. (Join-Path $scriptDir 'McpVaultSupport.ps1')
. (Join-Path $scriptDir 'McpLauncherSupport.ps1')

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-mcp-int-selftest-' + [Guid]::NewGuid().ToString('N'))
[System.IO.Directory]::CreateDirectory($tempRoot) | Out-Null
$originalProfile = $env:USERPROFILE
$originalLocalAppData = $env:LOCALAPPDATA
$env:USERPROFILE = $tempRoot
$env:LOCALAPPDATA = $tempRoot
$failures = [System.Collections.Generic.List[string]]::new()
$assertCount = 0

function Assert-True {
    param([bool]$Condition, [string]$Message)
    $script:assertCount++
    if (-not $Condition) {
        $script:failures.Add($Message) | Out-Null
    }
}

function Invoke-SelfTest {
    param([string]$Name, [string]$ExpectedToken)
    $path = Join-Path $scriptDir $Name
    $output = & (Get-Command pwsh).Source -NoProfile -File $path 2>&1
    $exitCode = $LASTEXITCODE
    Assert-True ($exitCode -eq 0) "($Name) exit 0; obtido $exitCode :: $(($output | Select-Object -Last 3) -join ' | ')"
    Assert-True (($output -join "`n").Contains($ExpectedToken)) "($Name) token $ExpectedToken"
    return $output
}

try {
    $oc = Join-Path $tempRoot '.config\opencode'
    [System.IO.Directory]::CreateDirectory($oc) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $oc 'opencode.jsonc'), "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    $cx = Join-Path $tempRoot '.codex'
    [System.IO.Directory]::CreateDirectory($cx) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $cx 'config.toml'), "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))

    $managedRoot = Ensure-McpManagedRoot
    $null = Set-McpAcl -Path $managedRoot -Directory
    $null = Write-McpVault -SecureSecret (ConvertTo-SecureString 'test-secret-selftest' -AsPlainText -Force)

    # Vendor falso: satisfaz o contrato de Test-McpVendor sem npm ci.
    $vendorDir = Get-McpVendorDir -Version '0.13.0'
    $packageDir = Join-Path $vendorDir 'node_modules\@jkudish\jev-mcp'
    [System.IO.Directory]::CreateDirectory((Join-Path $packageDir 'dist')) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $packageDir 'package.json'),
        '{ "name": "@jkudish/jev-mcp", "version": "0.13.0", "license": "MIT" }',
        [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText((Join-Path $packageDir 'dist\index.js'),
        'process.stderr.write("[jev-mcp] fake\n"); process.exit(0);',
        [System.Text.UTF8Encoding]::new($false))

    # 1. Self-tests de componente.
    $null = Invoke-SelfTest -Name 'Test-McpOpenCodeAdapterSelfTest.ps1' -ExpectedToken 'XPZ_MCP_OPENCODE_ADAPTER_SELFTEST_OK'
    $null = Invoke-SelfTest -Name 'Test-McpCodexAdapterSelfTest.ps1' -ExpectedToken 'XPZ_MCP_CODEX_ADAPTER_SELFTEST_OK'
    $null = Invoke-SelfTest -Name 'Test-McpLauncherSelfTest.ps1' -ExpectedToken 'XPZ_MCP_LAUNCHER_SELFTEST_OK'
    $null = Invoke-SelfTest -Name 'Test-McpCredentialSelfTest.ps1' -ExpectedToken 'XPZ_MCP_CREDENTIAL_SELFTEST_OK'
    $null = Invoke-SelfTest -Name 'Test-McpExitCodesSelfTest.ps1' -ExpectedToken 'XPZ_MCP_EXIT_CODES_SELFTEST_OK'

    # 2. Instalar nos dois clientes.
    $installOutput = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1
    $installExit = $LASTEXITCODE
    Assert-True ($installExit -eq 0) "(install) exit 0; obtido $installExit :: $(($installOutput | Select-Object -Last 3) -join ' | ')"
    $install = ($installOutput | ConvertFrom-Json -AsHashtable)
    Assert-True ([string]$install.overall -eq 'INTEGRATIONS_OK') "(install) overall OK; obtido $($install.overall)"
    Assert-True ([string]$install.clients.opencode.state -eq 'escrito') '(install) opencode escrito'
    Assert-True ([string]$install.clients.codex.state -eq 'escrito') '(install) codex escrito'
    $configPath = Get-McpConfigPath
    Assert-True (Test-Path -LiteralPath $configPath) '(install) config.json'
    $configText = [System.IO.File]::ReadAllText($configPath)
    Assert-True ($configText -notmatch 'JEV_API_KEY|test-secret-selftest') '(install) config sem chave'
    $launcherPath = Get-McpLauncherPath -Version '0.13.0'
    Assert-True (Test-Path -LiteralPath $launcherPath) '(install) launcher'
    $launcherText = [System.IO.File]::ReadAllText($launcherPath)
    Assert-True ($launcherText.Contains('# xpz-mcp-integrations-setup:launcher v1')) '(install) sentinela do launcher'
    $manifest = Get-McpManifest
    Assert-True ($manifest.Exists -and -not $manifest.Corrupt) '(install) manifesto'
    Assert-True ([string]$manifest.Value.packageVersion -eq '0.13.0') '(install) versao no manifesto'
    $opencodeRecord = Get-McpManifestClient -Manifest $manifest.Value -Client 'opencode'
    $codexRecord = Get-McpManifestClient -Manifest $manifest.Value -Client 'codex'
    Assert-True (@($opencodeRecord.hashes).Count -ge 1) '(install) hash opencode no manifesto'
    Assert-True (@($codexRecord.hashes).Count -ge 1) '(install) hash codex no manifesto'
    $opencodeText = [System.IO.File]::ReadAllText((Join-Path $oc 'opencode.jsonc'))
    Assert-True ($opencodeText -match 'mcp\.servers|"servers"') '(install) entrada opencode'
    $codexText = [System.IO.File]::ReadAllText((Join-Path $cx 'config.toml'))
    Assert-True ($codexText -match '\[mcp_servers\.jev\]') '(install) entrada codex'

    # 3. Auditoria.
    $auditOutput = & (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1
    $auditExit = $LASTEXITCODE
    Assert-True ($auditExit -eq 0) "(audit) exit 0; obtido $auditExit"
    $audit = ($auditOutput | ConvertFrom-Json -AsHashtable)
    Assert-True ([string]$audit.overall -eq 'INTEGRATIONS_OK') "(audit) overall OK; obtido $($audit.overall)"
    Assert-True ([string]$audit.clients.opencode.state -in @('escrito', 'recarga_pendente')) '(audit) opencode escrito'
    Assert-True ([string]$audit.clients.codex.state -in @('escrito', 'recarga_pendente')) '(audit) codex escrito'
    Assert-True ([string]$audit.vendor.state -eq 'ok') '(audit) vendor ok'
    Assert-True ([string]$audit.launcher.state -eq 'ok') '(audit) launcher ok'
    Assert-True ($audit.credential.exists -eq $true) '(audit) credencial presente'
    Assert-True (@($audit.findings | Where-Object { $_.code -eq 'acl_nao_aplicavel' }).Count -eq 0) '(audit) sem warn ACL apos install com ACL so-dono'

    # 4. Reinstalar: idempotente; repair reaplica ACL do manifesto em unchanged.
    $manifestPath = Get-McpManifestPath
    Assert-True (Test-McpAcl -Path $manifestPath) '(pre-repair) manifesto com ACL so-dono'
    # Recriar o ficheiro herda ACL do diretorio (sem so-dono protegido); evita Set-Acl/SeSecurityPrivilege.
    $manifestBytes = [System.IO.File]::ReadAllBytes($manifestPath)
    Remove-Item -LiteralPath $manifestPath -Force
    [System.IO.File]::WriteAllBytes($manifestPath, $manifestBytes)
    Assert-True (-not (Test-McpAcl -Path $manifestPath)) '(pre-repair) ACL do manifesto quebrada de proposito'
    $manifestBeforeRepair = [System.IO.File]::ReadAllText($manifestPath)
    $againOutput = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1
    $againExit = $LASTEXITCODE
    $manifestAfterRepair = [System.IO.File]::ReadAllText($manifestPath)
    Assert-True ($againExit -eq 0) "(repair) exit 0; obtido $againExit"
    $again = ($againOutput | ConvertFrom-Json -AsHashtable)
    $manifestDiff = @(Compare-Object -ReferenceObject @($manifestBeforeRepair -split "`n") -DifferenceObject @($manifestAfterRepair -split "`n") |
        Select-Object -First 8 | ForEach-Object { "$($_.SideIndicator)$($_.InputObject)" }) -join ' | '
    Assert-True ($again.changed -eq $false) "(repair) sem mudanca; obtido changed=$($again.changed); manifestSame=$($manifestBeforeRepair -ceq $manifestAfterRepair); diff=$manifestDiff"
    Assert-True ($manifestBeforeRepair -ceq $manifestAfterRepair) "(repair) manifesto intacto; diff=$manifestDiff"
    Assert-True (Test-McpAcl -Path $manifestPath) '(repair) ACL do manifesto reaplicada em unchanged'

    # 4a. repair preserva baseUrl/model do config.json quando omitidos.
    $customBase = 'https://custom.example/provider/v1'
    $customModel = 'custom/jev-model'
    $null = Set-McpConfig -BaseUrl $customBase -Model $customModel -EndpointConfirmed $true
    $repairPreserveOutput = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1)
    $repairPreserveExit = $LASTEXITCODE
    $configAfterPreserve = Get-McpConfig
    Assert-True ($repairPreserveExit -eq 0) "(repair-preserve) exit 0; obtido $repairPreserveExit"
    Assert-True ($null -ne $configAfterPreserve.Value -and [string]$configAfterPreserve.Value.baseUrl -eq $customBase) '(repair-preserve) baseUrl preservada'
    Assert-True ($null -ne $configAfterPreserve.Value -and [string]$configAfterPreserve.Value.model -eq $customModel) '(repair-preserve) model preservado'
    # Restaura preset para o restante do self-test.
    $null = Set-McpConfig -BaseUrl 'https://api.commandcode.ai/provider/v1/systemone' -Model 'typesafe/jev' -EndpointConfirmed $true
    $null = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1

    # 4b. Uninstall -WhatIf: planned conta como tratado (INTEGRATIONS_OK / exit 0).
    $whatIfRemoveOutput = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -WhatIf 2>&1)
    $whatIfRemoveExit = $LASTEXITCODE
    $whatIfRemoveText = (($whatIfRemoveOutput | ForEach-Object { [string]$_ }) -join "`n")
    $whatIfRemove = $null
    try { $whatIfRemove = $whatIfRemoveText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($whatIfRemoveExit -eq 0) "(uninstall-whatif) exit 0; obtido $whatIfRemoveExit"
    Assert-True ($null -ne $whatIfRemove -and [string]$whatIfRemove.overall -eq 'INTEGRATIONS_OK') "(uninstall-whatif) overall OK; obtido $($whatIfRemove.overall)"
    Assert-True ($null -ne $whatIfRemove -and [bool]$whatIfRemove.planned -eq $true) '(uninstall-whatif) planned=true'
    Assert-True ([System.IO.File]::ReadAllText((Join-Path $oc 'opencode.jsonc')) -match '"jev"') '(uninstall-whatif) opencode intacto'
    Assert-True ([System.IO.File]::ReadAllText((Join-Path $cx 'config.toml')) -match '\[mcp_servers\.jev\]') '(uninstall-whatif) codex intacto'

    # 4c. Uninstall OpenCode com chave duplicada: finding entrada_quebrada (exit 66).
    $ocPath = Join-Path $oc 'opencode.jsonc'
    $ocBeforeDup = [System.IO.File]::ReadAllText($ocPath)
    $dupFixture = Join-Path (Get-McpRepoRoot) 'xpz-mcp-integrations-setup\fixtures\opencode\duplicated-key.jsonc'
    [System.IO.File]::Copy($dupFixture, $ocPath, $true)
    $dupUninstallOutput = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client opencode 2>&1)
    $dupUninstallExit = $LASTEXITCODE
    $dupUninstallText = (($dupUninstallOutput | ForEach-Object { [string]$_ }) -join "`n")
    $dupUninstall = $null
    try { $dupUninstall = $dupUninstallText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($dupUninstallExit -eq 66) "(dup-uninstall) exit 66; obtido $dupUninstallExit"
    Assert-True ($null -ne $dupUninstall -and @($dupUninstall.findings | Where-Object { $_.code -eq 'entrada_quebrada' -and $_.client -eq 'opencode' }).Count -eq 1) '(dup-uninstall) achado entrada_quebrada com client'
    [System.IO.File]::WriteAllText($ocPath, $ocBeforeDup, [System.Text.UTF8Encoding]::new($false))

    # 4d. Manifesto perdido: reinstall reancora hashes de entradas unchanged.
    $manifestPathForAnchor = Get-McpManifestPath
    Remove-Item -LiteralPath $manifestPathForAnchor -Force
    Assert-True (-not (Test-Path -LiteralPath $manifestPathForAnchor)) '(reanchor) manifesto ausente'
    $reanchorOutput = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1
    $reanchorExit = $LASTEXITCODE
    Assert-True ($reanchorExit -eq 0) "(reanchor) exit 0; obtido $reanchorExit"
    $reanchorManifest = Get-McpManifest
    Assert-True ($reanchorManifest.Exists -and -not $reanchorManifest.Corrupt) '(reanchor) manifesto recriado'
    $reanchorOc = Get-McpManifestClient -Manifest $reanchorManifest.Value -Client 'opencode'
    $reanchorCx = Get-McpManifestClient -Manifest $reanchorManifest.Value -Client 'codex'
    Assert-True ($null -ne $reanchorOc -and @($reanchorOc.hashes).Count -ge 1) '(reanchor) hash opencode'
    Assert-True ($null -ne $reanchorCx -and @($reanchorCx.hashes).Count -ge 1) '(reanchor) hash codex'

    # 4e. -RemoveSkillData recusa apagar shared se outro cliente ainda tem jev live.
    $manifestAfterAnchor = Get-McpManifest
    $manifestAfterAnchor.Value = Remove-McpManifestClient -Manifest $manifestAfterAnchor.Value -Client 'codex'
    $null = Set-McpManifest -Value $manifestAfterAnchor.Value
    $sharedHoldOutput = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client opencode -RemoveSkillData 2>&1)
    $sharedHoldExit = $LASTEXITCODE
    $sharedHoldText = (($sharedHoldOutput | ForEach-Object { [string]$_ }) -join "`n")
    $sharedHold = $null
    try { $sharedHold = $sharedHoldText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($sharedHoldExit -ne 0) "(shared-hold) exit != 0; obtido $sharedHoldExit"
    Assert-True ($null -ne $sharedHold -and @($sharedHold.findings | Where-Object { $_.code -eq 'dados_compartilhados_em_uso' }).Count -eq 1) '(shared-hold) achado dados_compartilhados_em_uso'
    Assert-True (Test-Path -LiteralPath $launcherPath) '(shared-hold) launcher preservado'
    Assert-True (Test-Path -LiteralPath $vendorDir) '(shared-hold) vendor preservado'
    Assert-True (Test-Path -LiteralPath $configPath) '(shared-hold) config preservado'
    # 4f. Conflito opencode.json+jsonc: -RemoveSkillData fail-closed (nao prova ausencia).
    $null = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1
    [System.IO.File]::WriteAllText((Join-Path $oc 'opencode.json'), "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    $manifestConflict = Get-McpManifest
    $manifestConflict.Value = Remove-McpManifestClient -Manifest $manifestConflict.Value -Client 'opencode'
    $manifestConflict.Value = Remove-McpManifestClient -Manifest $manifestConflict.Value -Client 'codex'
    $null = Set-McpManifest -Value $manifestConflict.Value
    $conflictHoldOutput = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client codex -RemoveSkillData 2>&1)
    $conflictHoldExit = $LASTEXITCODE
    $conflictHoldText = (($conflictHoldOutput | ForEach-Object { [string]$_ }) -join "`n")
    $conflictHold = $null
    try { $conflictHold = $conflictHoldText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($conflictHoldExit -ne 0) "(conflict-hold) exit != 0; obtido $conflictHoldExit"
    Assert-True ($null -ne $conflictHold -and @($conflictHold.findings | Where-Object { $_.code -eq 'dados_compartilhados_em_uso' }).Count -eq 1) '(conflict-hold) dados_compartilhados_em_uso'
    Assert-True (Test-Path -LiteralPath $launcherPath) '(conflict-hold) launcher preservado'
    Remove-Item -LiteralPath (Join-Path $oc 'opencode.json') -Force
    # Reancora para o restante do fluxo (remove all / remove-data).
    $null = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1

    # 4g. Vendor bloqueado por prereq: shape completo e exit 63 (nao 69).
    . (Join-Path $scriptDir 'McpVendorSupport.ps1')
    $savedPathForVendor = $env:PATH
    try {
        $env:PATH = ''
        $blockedVendor = Invoke-McpVendorInstall -WhatIf
        Assert-True ([string]$blockedVendor.status -eq 'blocked') "(vendor-blocked) status blocked; obtido $($blockedVendor.status)"
        Assert-True ($blockedVendor.PSObject.Properties['vendorDir'] -and $null -ne $blockedVendor.vendorDir) '(vendor-blocked) vendorDir presente'
        Assert-True ($blockedVendor.PSObject.Properties['entryPath'] -and $null -ne $blockedVendor.entryPath) '(vendor-blocked) entryPath presente'
        Assert-True ([int]$blockedVendor.exitCode -eq 63) "(vendor-blocked) exit 63; obtido $($blockedVendor.exitCode)"
        $vendorScriptOut = @(& (Join-Path $scriptDir 'Invoke-McpVendor.ps1') -WhatIf 2>&1)
        $vendorScriptExit = $LASTEXITCODE
        $vendorScriptText = (($vendorScriptOut | ForEach-Object { [string]$_ }) -join "`n")
        $vendorScriptJson = $null
        try { $vendorScriptJson = $vendorScriptText | ConvertFrom-Json -AsHashtable } catch { }
        Assert-True ($vendorScriptExit -eq 63) "(vendor-script) exit 63; obtido $vendorScriptExit"
        Assert-True ($null -ne $vendorScriptJson -and [int]$vendorScriptJson.exitCode -eq 63) '(vendor-script) JSON exitCode 63'
        Assert-True ($null -ne $vendorScriptJson -and [string]$vendorScriptJson.status -eq 'blocked') '(vendor-script) status blocked'
    } finally {
        $env:PATH = $savedPathForVendor
    }

    # 4h. -Client all -RemoveSkillData -WhatIf: plano completo sem apagar shared/entradas.
    $whatIfDataOutput = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -RemoveSkillData -WhatIf 2>&1)
    $whatIfDataExit = $LASTEXITCODE
    $whatIfDataText = (($whatIfDataOutput | ForEach-Object { [string]$_ }) -join "`n")
    $whatIfData = $null
    try { $whatIfData = $whatIfDataText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($whatIfDataExit -eq 0) "(uninstall-whatif-data) exit 0; obtido $whatIfDataExit"
    Assert-True ($null -ne $whatIfData -and [string]$whatIfData.overall -eq 'INTEGRATIONS_OK') "(uninstall-whatif-data) overall OK; obtido $($whatIfData.overall)"
    Assert-True ($null -ne $whatIfData -and [bool]$whatIfData.planned -eq $true) '(uninstall-whatif-data) planned=true'
    Assert-True ($null -ne $whatIfData -and @($whatIfData.findings | Where-Object { $_.code -eq 'dados_compartilhados_em_uso' }).Count -eq 0) '(uninstall-whatif-data) sem dados_compartilhados_em_uso'
    Assert-True ($null -ne $whatIfData -and [bool]$whatIfData.launcherRemoved -eq $true) '(uninstall-whatif-data) launcherRemoved planejado'
    Assert-True ($null -ne $whatIfData -and [bool]$whatIfData.vendorRemoved -eq $true) '(uninstall-whatif-data) vendorRemoved planejado'
    Assert-True ($null -ne $whatIfData -and [bool]$whatIfData.dataRemoved -eq $true) '(uninstall-whatif-data) dataRemoved planejado'
    Assert-True (Test-Path -LiteralPath $launcherPath) '(uninstall-whatif-data) launcher intacto'
    Assert-True (Test-Path -LiteralPath $vendorDir) '(uninstall-whatif-data) vendor intacto'
    Assert-True (Test-Path -LiteralPath $configPath) '(uninstall-whatif-data) config intacto'
    Assert-True ([System.IO.File]::ReadAllText((Join-Path $oc 'opencode.jsonc')) -match '"jev"') '(uninstall-whatif-data) opencode intacto'
    Assert-True ([System.IO.File]::ReadAllText((Join-Path $cx 'config.toml')) -match '\[mcp_servers\.jev\]') '(uninstall-whatif-data) codex intacto'

    # 4i. Uninstall reconhece emissao atual via config.json customizado (sem hashes no manifesto).
    $customRemoveBase = 'https://custom-remove.example/provider/v1'
    $customRemoveModel = 'custom/remove-model'
    $null = Set-McpConfig -BaseUrl $customRemoveBase -Model $customRemoveModel -EndpointConfirmed $true
    $null = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1
    $manifestNoHashes = Get-McpManifest
    foreach ($clientName in @('opencode', 'codex')) {
        $rec = Get-McpManifestClient -Manifest $manifestNoHashes.Value -Client $clientName
        Assert-True ($null -ne $rec) "(custom-remove) cliente $clientName no manifesto"
        if ($null -ne $rec) {
            $manifestNoHashes.Value.clients[$clientName] = [ordered]@{
                path               = [string]$rec.path
                hashes             = @()
                lastWriteUtcTicks  = $rec.lastWriteUtcTicks
            }
        }
    }
    $null = Set-McpManifest -Value $manifestNoHashes.Value
    $customRemoveOutput = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all 2>&1)
    $customRemoveExit = $LASTEXITCODE
    Assert-True ($customRemoveExit -eq 0) "(custom-remove) exit 0; obtido $customRemoveExit"
    Assert-True ([System.IO.File]::ReadAllText((Join-Path $oc 'opencode.jsonc')) -notmatch '"jev"') '(custom-remove) entrada opencode removida'
    Assert-True ([System.IO.File]::ReadAllText((Join-Path $cx 'config.toml')) -notmatch '\[mcp_servers\.jev\]') '(custom-remove) entrada codex removida'
    # Restaura preset e reancora para o passo 5 (remove real).
    $null = Set-McpConfig -BaseUrl 'https://api.commandcode.ai/provider/v1/systemone' -Model 'typesafe/jev' -EndpointConfirmed $true
    $null = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1

    # 5. Remover entradas: preserva cofre/config.
    $removeOutput = & (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all 2>&1
    $removeExit = $LASTEXITCODE
    Assert-True ($removeExit -eq 0) "(remove) exit 0; obtido $removeExit"
    $opencodeText = [System.IO.File]::ReadAllText((Join-Path $oc 'opencode.jsonc'))
    $codexText = [System.IO.File]::ReadAllText((Join-Path $cx 'config.toml'))
    Assert-True ($opencodeText -notmatch '"jev"') '(remove) entrada opencode removida'
    Assert-True ($codexText -notmatch '\[mcp_servers\.jev\]') '(remove) entrada codex removida'
    Assert-True (Test-Path -LiteralPath $configPath) '(remove) config preservado'
    Assert-True (Test-McpVaultExists) '(remove) cofre preservado'
    $manifestAfterRemove = Get-McpManifest
    Assert-True ($manifestAfterRemove.Exists -and -not $manifestAfterRemove.Corrupt) '(remove) manifesto permanece'
    Assert-True (@($manifestAfterRemove.Value.clients.Keys).Count -eq 0) '(remove) manifesto clients vazio persistido'

    # 6. Remover dados da skill: cofre preservado.
    $removeDataOutput = & (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -RemoveSkillData 2>&1
    $removeDataExit = $LASTEXITCODE
    Assert-True ($removeDataExit -eq 0) "(remove-data) exit 0; obtido $removeDataExit"
    Assert-True (-not (Test-Path -LiteralPath $configPath)) '(remove-data) config removido'
    Assert-True (-not (Test-Path -LiteralPath (Get-McpManifestPath))) '(remove-data) manifesto removido'
    Assert-True (-not (Test-Path -LiteralPath $launcherPath)) '(remove-data) launcher removido'
    Assert-True (-not (Test-Path -LiteralPath $vendorDir)) '(remove-data) vendor removido'
    Assert-True (Test-McpVaultExists) '(remove-data) cofre preservado'

    # 6b. Install sem cofre: blocking antes de qualquer escrita (G1).
    Remove-Item -LiteralPath (Get-McpVaultBlobPath) -Force
    $noCredOutput = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1
    $noCredExit = $LASTEXITCODE
    $noCredText = (($noCredOutput | ForEach-Object { [string]$_ }) -join "`n")
    $noCred = $null
    try { $noCred = $noCredText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($noCredExit -eq 61) "(no-cred) exit 61; obtido $noCredExit"
    Assert-True ($null -ne $noCred -and [string]$noCred.overall -eq 'INTEGRATIONS_GAPS') '(no-cred) overall GAPS'
    Assert-True ($null -ne $noCred -and @($noCred.findings | Where-Object { $_.code -eq 'credencial_ausente' }).Count -eq 1) '(no-cred) achado credencial_ausente'
    Assert-True (-not (Test-Path -LiteralPath $launcherPath)) '(no-cred) launcher nao emitido sem cofre'
    Assert-True (-not (Test-Path -LiteralPath $vendorDir)) '(no-cred) vendor nao instalado sem cofre'

    # 6c. Repair sem cofre: mesmo gate blocking antes de escrita.
    $noCredRepairOutput = & (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1
    $noCredRepairExit = $LASTEXITCODE
    $noCredRepairText = (($noCredRepairOutput | ForEach-Object { [string]$_ }) -join "`n")
    $noCredRepair = $null
    try { $noCredRepair = $noCredRepairText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($noCredRepairExit -eq 61) "(no-cred-repair) exit 61; obtido $noCredRepairExit"
    Assert-True ($null -ne $noCredRepair -and [string]$noCredRepair.overall -eq 'INTEGRATIONS_GAPS') '(no-cred-repair) overall GAPS'
    Assert-True ($null -ne $noCredRepair -and @($noCredRepair.findings | Where-Object { $_.code -eq 'credencial_ausente' }).Count -eq 1) '(no-cred-repair) achado credencial_ausente'
    Assert-True (-not (Test-Path -LiteralPath $launcherPath)) '(no-cred-repair) launcher nao emitido sem cofre'
    Assert-True (-not (Test-Path -LiteralPath $vendorDir)) '(no-cred-repair) vendor nao instalado sem cofre'
    $null = Write-McpVault -SecureSecret (ConvertTo-SecureString 'test-secret-selftest' -AsPlainText -Force)

    # 6d. -RemoveVault: relatorio reflete o estado real do cofre (WhatIf com cofre presente,
    # remocao real, e cofre ausente sem mudanca nem remocao).
    $rvWhatIfOut = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -RemoveVault -WhatIf 2>&1)
    $rvWhatIfExit = $LASTEXITCODE
    $rvWhatIf = (($rvWhatIfOut | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ($rvWhatIfExit -eq 0) "(remove-vault-whatif) exit 0; obtido $rvWhatIfExit"
    Assert-True ([bool]$rvWhatIf.vaultRemoved -and -not [bool]$rvWhatIf.changed -and [bool]$rvWhatIf.planned) '(remove-vault-whatif) planejado: vaultRemoved true, changed false (regra B)'
    Assert-True (Test-McpVaultExists) '(remove-vault-whatif) -WhatIf nao apaga o cofre'

    $rvRealOut = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -RemoveVault 2>&1)
    $rvRealExit = $LASTEXITCODE
    $rvReal = (($rvRealOut | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ($rvRealExit -eq 0) "(remove-vault) exit 0; obtido $rvRealExit"
    Assert-True ([bool]$rvReal.vaultRemoved -and [bool]$rvReal.changed) '(remove-vault) cofre removido: vaultRemoved e changed true'
    Assert-True (-not (Test-McpVaultExists)) '(remove-vault) cofre apagado de fato'

    $rvAbsentOut = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -RemoveVault 2>&1)
    $rvAbsentExit = $LASTEXITCODE
    $rvAbsent = (($rvAbsentOut | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ($rvAbsentExit -eq 0) "(remove-vault-absent) exit 0; obtido $rvAbsentExit"
    Assert-True (-not [bool]$rvAbsent.vaultRemoved -and -not [bool]$rvAbsent.changed) '(remove-vault-absent) cofre ausente: vaultRemoved e changed false'
    $null = Write-McpVault -SecureSecret (ConvertTo-SecureString 'test-secret-selftest' -AsPlainText -Force)

    # 7. Auditoria de entrada manual migravel: edicao_manual_necessaria e
    # nextAction -MigrateLegacy, com exit 67 pela precedencia.
    $legacyRoot = Join-Path $tempRoot 'legacy-profile'
    $legacyOc = Join-Path $legacyRoot '.config\opencode'
    [System.IO.Directory]::CreateDirectory($legacyOc) | Out-Null
    $legacyJsonc = @"
{
  "mcp": {
    "jev": {
      "type": "local",
      "command": ["node", "legacy.js"],
      "enabled": true
    }
  }
}
"@
    [System.IO.File]::WriteAllText((Join-Path $legacyOc 'opencode.jsonc'), $legacyJsonc, [System.Text.UTF8Encoding]::new($false))
    $legacyInput = Join-Path $legacyRoot 'audit-input.json'
    [System.IO.File]::WriteAllText($legacyInput, (@{ userProfile = $legacyRoot; localAppData = $legacyRoot } | ConvertTo-Json), [System.Text.UTF8Encoding]::new($false))
    $legacyOutput = @(& (Get-Command pwsh).Source -NoProfile -File (Join-Path $scriptDir 'Test-McpIntegrations.ps1') -InputPath $legacyInput 2>&1)
    $legacyExit = $LASTEXITCODE
    $legacyText = (($legacyOutput | ForEach-Object { [string]$_ }) -join "`n")
    $legacyAudit = $null
    try { $legacyAudit = $legacyText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($legacyExit -eq 67) "(legacy) exit 67; obtido $legacyExit"
    Assert-True ($null -ne $legacyAudit -and [string]$legacyAudit.clients.opencode.form -eq 'legacy') '(legacy) form legacy'
    Assert-True ($null -ne $legacyAudit -and @($legacyAudit.findings | Where-Object { $_.code -eq 'edicao_manual_necessaria' }).Count -eq 1) '(legacy) achado edicao_manual_necessaria'
    Assert-True ($null -ne $legacyAudit -and [string](@($legacyAudit.nextActions)[0]) -like '*opencode*MigrateLegacy*') '(legacy) nextAction MigrateLegacy'
    Assert-True ($null -ne $legacyAudit -and [string]$legacyAudit.nextActionsMode -eq 'possible-actions') '(legacy) nextActions como menu'

    # 7b. Install OpenCode com chave duplicada: finding entrada_quebrada (exit 66).
    $dupFixture = Join-Path (Get-McpRepoRoot) 'xpz-mcp-integrations-setup\fixtures\opencode\duplicated-key.jsonc'
    [System.IO.File]::Copy($dupFixture, (Join-Path $oc 'opencode.jsonc'), $true)
    $dupInstallOutput = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client opencode 2>&1)
    $dupInstallExit = $LASTEXITCODE
    $dupInstallText = (($dupInstallOutput | ForEach-Object { [string]$_ }) -join "`n")
    $dupInstall = $null
    try { $dupInstall = $dupInstallText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($dupInstallExit -eq 66) "(dup-install) exit 66; obtido $dupInstallExit"
    Assert-True ($null -ne $dupInstall -and @($dupInstall.findings | Where-Object { $_.code -eq 'entrada_quebrada' -and $_.client -eq 'opencode' }).Count -eq 1) '(dup-install) achado entrada_quebrada com client'
    [System.IO.File]::WriteAllText((Join-Path $oc 'opencode.jsonc'), "{`n  `"mcp`": { `"servers`": {} }`n}`n", [System.Text.UTF8Encoding]::new($false))

    # 7c. Install Codex com entrada manual migravel: edicao_manual_necessaria (exit 67).
    $manualCodex = @"
model = `"gpt-5`"

[mcp_servers.jev]
command = `"node`"
args = [`"legacy.js`"]
"@
    [System.IO.File]::WriteAllText((Join-Path $cx 'config.toml'), $manualCodex, [System.Text.UTF8Encoding]::new($false))
    $manualInstallOutput = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client codex 2>&1)
    $manualInstallExit = $LASTEXITCODE
    $manualInstallText = (($manualInstallOutput | ForEach-Object { [string]$_ }) -join "`n")
    $manualInstall = $null
    try { $manualInstall = $manualInstallText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($manualInstallExit -eq 67) "(manual-codex-install) exit 67; obtido $manualInstallExit"
    Assert-True ($null -ne $manualInstall -and @($manualInstall.findings | Where-Object { $_.code -eq 'edicao_manual_necessaria' -and $_.client -eq 'codex' }).Count -eq 1) '(manual-codex-install) achado edicao_manual_necessaria'
    Assert-True ($null -ne $manualInstall -and (@($manualInstall.nextActions) -join "`n") -match 'MigrateLegacy') '(manual-codex-install) nextAction MigrateLegacy'
    Assert-True ($null -ne $manualInstall -and (@($manualInstall.nextActions) -join "`n") -match "-BaseUrl '") '(manual-codex-install) MigrateLegacy leva -BaseUrl do Install'

    # 8. Warn de ACL na auditoria: pasta/blob sem ACL so-dono (heranca default do temp).
    $aclWarnRoot = Join-Path $tempRoot 'acl-warn-profile'
    $aclManaged = Join-Path $aclWarnRoot 'xpz-mcp-integrations'
    $aclVault = Join-Path $aclManaged 'vault'
    [System.IO.Directory]::CreateDirectory($aclVault) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $aclVault 'credential.blob'), "{`"version`":1}`n", [System.Text.UTF8Encoding]::new($false))
    Assert-True (-not (Test-McpAcl -Path $aclManaged)) '(acl-warn) managed-root sem ACL so-dono'
    Assert-True (-not (Test-McpAcl -Path $aclVault)) '(acl-warn) vault-dir sem ACL so-dono'
    $aclWarnInput = Join-Path $aclWarnRoot 'audit-input.json'
    [System.IO.File]::WriteAllText(
        $aclWarnInput,
        (@{ userProfile = $aclWarnRoot; localAppData = $aclWarnRoot } | ConvertTo-Json),
        [System.Text.UTF8Encoding]::new($false)
    )
    $aclWarnOutput = @(& (Get-Command pwsh).Source -NoProfile -File (Join-Path $scriptDir 'Test-McpIntegrations.ps1') -InputPath $aclWarnInput 2>&1)
    $aclWarnText = (($aclWarnOutput | ForEach-Object { [string]$_ }) -join "`n")
    $aclWarnAudit = $null
    try { $aclWarnAudit = $aclWarnText | ConvertFrom-Json -AsHashtable } catch { }
    Assert-True ($null -ne $aclWarnAudit) '(acl-warn) JSON de auditoria parseavel'
    $aclWarnFindings = @($aclWarnAudit.findings | Where-Object { $_.code -eq 'acl_nao_aplicavel' -and $_.class -eq 'warn' })
    Assert-True ($aclWarnFindings.Count -eq 1) "(acl-warn) um achado warn acl_nao_aplicavel; obtido $($aclWarnFindings.Count)"
    Assert-True ([string]$aclWarnFindings[0].message -match 'managed-root|vault') '(acl-warn) mensagem cita path gerenciado'
    Assert-True (@($aclWarnAudit.nextActions | Where-Object { $_ -match 'repair|Set-McpCredential' }).Count -ge 1) '(acl-warn) nextActions de reparo/ACL'

    # 9. Guarda do gate do dist: leaf errado; leaf certo com manifesto.
    $badLeafRoot = Join-Path $tempRoot 'dist-guard'
    [System.IO.Directory]::CreateDirectory($badLeafRoot) | Out-Null
    $badLeafOutput = @(& (Get-Command pwsh).Source -NoProfile -File (Join-Path $scriptDir 'Test-McpDistEvidenceSelfTest.ps1') -ManagedRoot $badLeafRoot 2>&1)
    $badLeafExit = $LASTEXITCODE
    Assert-True ($badLeafExit -ne 0) "(dist leaf) leaf errado recusado; obtido exit $badLeafExit"
    Assert-True (($badLeafOutput -join "`n").Contains('MANAGED_ROOT_LEAF')) '(dist leaf) motivo LEAF explicito'

    $guardParent = Join-Path $tempRoot 'dist-guard-parent'
    $guardRoot = Join-Path $guardParent 'xpz-mcp-integrations'
    [System.IO.Directory]::CreateDirectory($guardRoot) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $guardRoot 'install-manifest.json'), '{}', [System.Text.UTF8Encoding]::new($false))
    $guardOutput = @(& (Get-Command pwsh).Source -NoProfile -File (Join-Path $scriptDir 'Test-McpDistEvidenceSelfTest.ps1') -ManagedRoot $guardRoot 2>&1)
    $guardExit = $LASTEXITCODE
    Assert-True ($guardExit -ne 0) "(dist guard) root com manifesto recusado; obtido exit $guardExit"
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $guardRoot 'vault\credential.blob'))) '(dist guard) nenhum cofre criado'
    Assert-True (($guardOutput -join "`n").Contains('NOT_DISPOSABLE')) '(dist guard) motivo explicito'

    # 9b. Matriz de remocao (linha de base). Afirma flags, arquivos e entradas.
    # changed segue a regra B: so mudanca real em disco ou no manifesto.
    function Invoke-McpRemovalCase {
        param([hashtable]$Params)
        $out = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') @Params 2>&1)
        $code = $LASTEXITCODE
        $json = (($out | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
        return [pscustomobject]@{ Exit = $code; Json = $json }
    }
    function Invoke-McpInstallForRemoval {
        $null = Set-McpConfig -BaseUrl 'https://api.commandcode.ai/provider/v1/systemone' -Model 'typesafe/jev' -EndpointConfirmed $true
        $null = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action install -Client all 2>&1)
        return $LASTEXITCODE
    }
    $ocFile = Join-Path $oc 'opencode.jsonc'
    $cxFile = Join-Path $cx 'config.toml'

    # Reset das configs de cliente ao conteudo minimo inicial (secoes anteriores deixam
    # entradas manuais que nao pertencem a esta matriz).
    [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))

    # Estado de partida: limpa entradas e dados (cofre permanece), depois instala.
    $null = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all 2>&1)
    $null = @(& (Join-Path $scriptDir 'Uninstall-McpIntegration.ps1') -Client all -RemoveSkillData 2>&1)
    if (-not (Test-McpVaultExists)) {
        $null = Write-McpVault -SecureSecret (ConvertTo-SecureString 'test-secret-selftest' -AsPlainText -Force)
    }
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(rm-matrix) install inicial exit 0'

    # R1: remover entradas (sem -RemoveSkillData). Clientes escritos.
    $r1 = Invoke-McpRemovalCase -Params @{ Client = 'all' }
    Assert-True ($r1.Exit -eq 0) "(rm-entries) exit 0; obtido $($r1.Exit)"
    Assert-True ([string]$r1.Json.clients.opencode.status -eq 'written') "(rm-entries) opencode written; obtido $($r1.Json.clients.opencode.status)"
    Assert-True ([string]$r1.Json.clients.codex.status -eq 'written') "(rm-entries) codex written; obtido $($r1.Json.clients.codex.status)"
    Assert-True ([System.IO.File]::ReadAllText($ocFile) -notmatch '"jev"') '(rm-entries) entrada opencode removida'
    Assert-True ([System.IO.File]::ReadAllText($cxFile) -notmatch '\[mcp_servers\.jev\]') '(rm-entries) entrada codex removida'
    Assert-True (Test-Path -LiteralPath (Get-McpConfigPath)) '(rm-entries) config.json preservado'
    Assert-True (Test-McpVaultExists) '(rm-entries) cofre preservado'
    Assert-True (-not [bool]$r1.Json.vaultRemoved -and -not [bool]$r1.Json.dataRemoved -and -not [bool]$r1.Json.launcherRemoved -and -not [bool]$r1.Json.vendorRemoved) '(rm-entries) nenhum flag de dados/cofre sem switches'
    Assert-True ([bool]$r1.Json.changed) '(rm-entries) changed true com clientes escritos'

    # R2: remover dados (-RemoveSkillData). Havia dados instalados.
    $r2 = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true }
    Assert-True ($r2.Exit -eq 0) "(rm-data) exit 0; obtido $($r2.Exit)"
    Assert-True ([bool]$r2.Json.dataRemoved -and [bool]$r2.Json.launcherRemoved -and [bool]$r2.Json.vendorRemoved) '(rm-data) flags de dados, launcher e vendor true'
    Assert-True (-not (Test-Path -LiteralPath (Get-McpConfigPath)) -and -not (Test-Path -LiteralPath (Get-McpManifestPath)) -and -not (Test-Path -LiteralPath $launcherPath) -and -not (Test-Path -LiteralPath $vendorDir)) '(rm-data) config, manifesto, launcher e vendor removidos'
    Assert-True (Test-McpVaultExists) '(rm-data) cofre preservado'
    Assert-True ([bool]$r2.Json.changed) '(rm-data) changed true com dados removidos'

    # R3: remover dados com nada instalado. Nenhum flag de remocao.
    $r3 = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true }
    Assert-True ($r3.Exit -eq 0) "(rm-data-empty) exit 0; obtido $($r3.Exit)"
    Assert-True (-not [bool]$r3.Json.dataRemoved -and -not [bool]$r3.Json.launcherRemoved -and -not [bool]$r3.Json.vendorRemoved) '(rm-data-empty) nenhum flag de remocao com nada instalado'
    Assert-True (Test-McpVaultExists) '(rm-data-empty) cofre preservado'
    Assert-True (-not [bool]$r3.Json.changed) '(rm-data-empty) changed false sem nada removido'

    # R4: -WhatIf de remocao de dados com tudo instalado. Plano sem tocar disco.
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(rm-whatif) reinstall exit 0'
    $ocBeforeWhatIf = [System.IO.File]::ReadAllText($ocFile)
    $r4 = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true; WhatIf = $true }
    Assert-True ($r4.Exit -eq 0) "(rm-whatif) exit 0; obtido $($r4.Exit)"
    Assert-True ([bool]$r4.Json.planned) '(rm-whatif) planned true'
    Assert-True ([bool]$r4.Json.dataRemoved -and [bool]$r4.Json.launcherRemoved -and [bool]$r4.Json.vendorRemoved) '(rm-whatif) plano projeta dados, launcher e vendor'
    Assert-True ((Test-Path -LiteralPath (Get-McpConfigPath)) -and (Test-Path -LiteralPath (Get-McpManifestPath)) -and (Test-Path -LiteralPath $launcherPath) -and (Test-Path -LiteralPath $vendorDir)) '(rm-whatif) nada removido em disco'
    Assert-True ([System.IO.File]::ReadAllText($ocFile) -ceq $ocBeforeWhatIf) '(rm-whatif) config do opencode intacta'
    Assert-True (-not [bool]$r4.Json.changed) '(rm-whatif) changed false em -WhatIf (plano em flags)'

    # R5: cliente sem o Jev. Primeira remocao escreve; segunda ve 'unchanged' e nao altera arquivo.
    $r5a = Invoke-McpRemovalCase -Params @{ Client = 'opencode' }
    Assert-True ($r5a.Exit -eq 0) "(rm-unchanged) primeira remocao exit 0; obtido $($r5a.Exit)"
    Assert-True ([string]$r5a.Json.clients.opencode.status -eq 'written') "(rm-unchanged) primeira remocao written; obtido $($r5a.Json.clients.opencode.status)"
    $ocBeforeSecond = [System.IO.File]::ReadAllText($ocFile)
    $r5b = Invoke-McpRemovalCase -Params @{ Client = 'opencode' }
    Assert-True ($r5b.Exit -eq 0) "(rm-unchanged) segunda remocao exit 0; obtido $($r5b.Exit)"
    Assert-True ([string]$r5b.Json.clients.opencode.status -eq 'unchanged') "(rm-unchanged) segunda remocao unchanged; obtido $($r5b.Json.clients.opencode.status)"
    Assert-True ([System.IO.File]::ReadAllText($ocFile) -ceq $ocBeforeSecond) '(rm-unchanged) arquivo do opencode identico'
    Assert-True (-not [bool]$r5b.Json.changed) '(rm-unchanged) changed false na segunda remocao'

    # 9c. Probe de credencial nao segue redirecionamento: a chave nao pode sair da URL configurada.
    $redirPort = 18700 + (Get-Random -Minimum 0 -Maximum 90)
    $redirListener = [System.Net.HttpListener]::new()
    $redirListener.Prefixes.Add("http://localhost:$redirPort/")
    $redirListener.Start()
    $redirSeen = [hashtable]::Synchronized(@{})
    $redirJob = [powershell]::Create().AddScript({
        param($listener, $seen)
        while ($listener.IsListening) {
            try { $ctx = $listener.GetContext() } catch { break }
            $req = $ctx.Request
            $res = $ctx.Response
            $seen[$req.Url.AbsolutePath] = [string]$req.Headers['Authorization']
            if ($req.Url.AbsolutePath -eq '/start') {
                $res.StatusCode = 302
                $res.RedirectLocation = '/final'
            } else {
                $res.StatusCode = 200
                $bytes = [System.Text.Encoding]::UTF8.GetBytes('{"answers":{}}')
                $res.OutputStream.Write($bytes, 0, $bytes.Length)
            }
            $res.Close()
        }
    }).AddArgument($redirListener).AddArgument($redirSeen)
    $null = $redirJob.BeginInvoke()
    Start-Sleep -Milliseconds 200
    try {
        $probeRedir = New-McpCredentialProbe -BaseUrl "http://localhost:$redirPort/start" -Model 'typesafe/jev' -Secret 'SEGREDO-REDIR-TESTE'
    } finally {
        $redirListener.Stop()
    }
    Assert-True (-not [bool]$probeRedir.credentialVerified) '(probe-redirect) redirecionamento nao verifica credencial'
    Assert-True ((-not [bool]$probeRedir.endpointReachable) -and [string]$probeRedir.reason -eq 'redirect_nao_seguido') "(probe-redirect) 3xx nao conta como endpoint alcancavel; obtido reason=$($probeRedir.reason) reachable=$($probeRedir.endpointReachable)"
    Assert-True ($redirSeen.ContainsKey('/start')) '(probe-redirect) endpoint configurado recebeu a requisicao'
    Assert-True (-not $redirSeen.ContainsKey('/final')) '(probe-redirect) destino do redirecionamento nao recebe requisicao'

    # 9d. Registro orfao (configuracao ausente): sai do manifesto e -RemoveSkillData completa.
    $null = Invoke-McpRemovalCase -Params @{ Client = 'all' }
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(orphan) reinstall exit 0'
    $null = Invoke-McpRemovalCase -Params @{ Client = 'codex' }
    Remove-Item -LiteralPath $ocFile -Force
    $orphanManifestBefore = [System.IO.File]::ReadAllText((Get-McpManifestPath))

    $orWhatIf = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true; WhatIf = $true }
    Assert-True ($orWhatIf.Exit -eq 0) "(orphan-whatif) exit 0; obtido $($orWhatIf.Exit)"
    Assert-True ([bool]$orWhatIf.Json.dataRemoved) '(orphan-whatif) plano mostra dataRemoved com registro orfao'
    Assert-True ([System.IO.File]::ReadAllText((Get-McpManifestPath)) -ceq $orphanManifestBefore) '(orphan-whatif) manifesto intacto em -WhatIf'
    Assert-True (@($orWhatIf.Json.findings | Where-Object { $_.code -eq 'registro_orfao_removido' }).Count -eq 1) '(orphan-whatif) achado registro_orfao_removido'

    $orReal = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true }
    Assert-True ($orReal.Exit -eq 0) "(orphan) exit 0; obtido $($orReal.Exit)"
    Assert-True ([bool]$orReal.Json.dataRemoved -and [bool]$orReal.Json.changed) '(orphan) dados removidos e changed true'
    Assert-True (-not (Test-Path -LiteralPath (Get-McpManifestPath)) -and -not (Test-Path -LiteralPath (Get-McpConfigPath))) '(orphan) manifesto e config removidos'
    Assert-True (Test-McpVaultExists) '(orphan) cofre preservado'
    Assert-True (@($orReal.Json.findings | Where-Object { $_.code -eq 'registro_orfao_removido' }).Count -eq 1) '(orphan) achado registro_orfao_removido'

    # 9e. Manifesto so reformatado (mesmo conteudo logico): nao regrava, nao faz backup, changed false.
    $null = Invoke-McpRemovalCase -Params @{ Client = 'all' }
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(reformat) reinstall exit 0'
    $null = Invoke-McpRemovalCase -Params @{ Client = 'all' }
    $fmtPath = Get-McpManifestPath
    $fmtObj = Get-Content -Raw -LiteralPath $fmtPath | ConvertFrom-Json
    [System.IO.File]::WriteAllText($fmtPath, (($fmtObj | ConvertTo-Json -Depth 30 -Compress) + "`n"), [System.Text.UTF8Encoding]::new($false))
    $fmtBefore = [System.IO.File]::ReadAllText($fmtPath)
    $fmtBackupsBefore = @(Get-ChildItem -LiteralPath (Split-Path -Parent $fmtPath) -Filter 'install-manifest.json.xpz-mcp.bak-*' -ErrorAction SilentlyContinue).Count
    $fmtRun = Invoke-McpRemovalCase -Params @{ Client = 'all' }
    $fmtBackupsAfter = @(Get-ChildItem -LiteralPath (Split-Path -Parent $fmtPath) -Filter 'install-manifest.json.xpz-mcp.bak-*' -ErrorAction SilentlyContinue).Count
    Assert-True ($fmtRun.Exit -eq 0) "(reformat) exit 0; obtido $($fmtRun.Exit)"
    Assert-True (-not [bool]$fmtRun.Json.changed) '(reformat) changed false: so a formatacao mudou'
    Assert-True ([System.IO.File]::ReadAllText($fmtPath) -ceq $fmtBefore) '(reformat) manifesto nao foi regravado'
    Assert-True ($fmtBackupsAfter -eq $fmtBackupsBefore) "(reformat) nenhum backup novo; antes=$fmtBackupsBefore depois=$fmtBackupsAfter"

    # 9f. Install: manifesto so reformatado (mesmo conteudo) nao e regravado no reparo; changed false.
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(reformat-install) install exit 0'
    $fmtInstPath = Get-McpManifestPath
    $fmtInstObj = Get-Content -Raw -LiteralPath $fmtInstPath | ConvertFrom-Json
    [System.IO.File]::WriteAllText($fmtInstPath, (($fmtInstObj | ConvertTo-Json -Depth 30 -Compress) + "`n"), [System.Text.UTF8Encoding]::new($false))
    $fmtInstBefore = [System.IO.File]::ReadAllText($fmtInstPath)
    $fmtInstBackupsBefore = @(Get-ChildItem -LiteralPath (Split-Path -Parent $fmtInstPath) -Filter 'install-manifest.json.xpz-mcp.bak-*' -ErrorAction SilentlyContinue).Count
    $fmtInstOutput = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1)
    $fmtInstExit = $LASTEXITCODE
    $fmtInstJson = (($fmtInstOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $fmtInstBackupsAfter = @(Get-ChildItem -LiteralPath (Split-Path -Parent $fmtInstPath) -Filter 'install-manifest.json.xpz-mcp.bak-*' -ErrorAction SilentlyContinue).Count
    Assert-True ($fmtInstExit -eq 0) "(reformat-install) repair exit 0; obtido $fmtInstExit"
    Assert-True (-not [bool]$fmtInstJson.changed) '(reformat-install) repair changed false: so a formatacao mudou'
    Assert-True ([System.IO.File]::ReadAllText($fmtInstPath) -ceq $fmtInstBefore) '(reformat-install) manifesto nao foi regravado'
    Assert-True ($fmtInstBackupsAfter -eq $fmtInstBackupsBefore) "(reformat-install) nenhum backup novo; antes=$fmtInstBackupsBefore depois=$fmtInstBackupsAfter"

    # 9g. Install com cliente detectado cuja configuracao sumiu: recusa com config_ausente (exit 62),
    # nao cria a configuracao e nao regrava o manifesto. Registro do cliente segue no manifesto (o
    # Uninstall o remove); o Install nao avisa sobre ele. Comportamento atual, travado de proposito.
    $null = Invoke-McpRemovalCase -Params @{ Client = 'all' }
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(install-orphan) reinstall exit 0'
    $auditCleanOutput = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $auditClean = (($auditCleanOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True (@($auditClean.findings | Where-Object { $_.code -eq 'registro_orfao' }).Count -eq 0) '(audit-clean) sem registro_orfao quando as configuracoes existem'
    Remove-Item -LiteralPath $cxFile -Force
    $orphanInstBefore = [System.IO.File]::ReadAllText((Get-McpManifestPath))
    $orInstOutput = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client codex 2>&1)
    $orInstExit = $LASTEXITCODE
    $orInstJson = (($orInstOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ($orInstExit -eq 62) "(install-orphan) config_ausente sai com exit 62; obtido $orInstExit"
    Assert-True (@($orInstJson.findings | Where-Object { $_.code -eq 'config_ausente' -and $_.class -eq 'blocking' }).Count -eq 1) '(install-orphan) achado config_ausente blocking'
    Assert-True (-not (Test-Path -LiteralPath $cxFile)) '(install-orphan) Install nao cria a configuracao'
    Assert-True ([System.IO.File]::ReadAllText((Get-McpManifestPath)) -ceq $orphanInstBefore) '(install-orphan) manifesto intacto apos a recusa'
    $auditOrphanOutput = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $auditOrphan = (($auditOrphanOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $orphanFindings = @($auditOrphan.findings | Where-Object { $_.code -eq 'registro_orfao' })
    Assert-True ($orphanFindings.Count -eq 1 -and [string]$orphanFindings[0].class -eq 'warn' -and [string]$orphanFindings[0].client -eq 'codex') '(audit-orphan) registro_orfao warn somente para o codex'
    Assert-True (@($auditOrphan.nextActions | Where-Object { $_ -match 'Uninstall-McpIntegration\.ps1 -Client codex' }).Count -eq 1) '(audit-orphan) acao sugerida: Uninstall do codex'

    # 9h. Set-McpManifest direto: arquivo com as mesmas chaves em outra ordem e valor em ordem canonica.
    # Mesmo conteudo: nao regrava, nao faz backup, status unchanged. Chamada direta porque o Uninstall
    # mantem a ordem do arquivo em memoria e nao exercita esse caso.
    $ordPath = Get-McpManifestPath
    $ordObj = Get-Content -Raw -LiteralPath $ordPath | ConvertFrom-Json
    $ordValue = [ordered]@{}
    foreach ($key in @('schemaVersion', 'packageVersion', 'launchers', 'clients', 'e2e')) { $ordValue[$key] = $ordObj.PSObject.Properties[$key].Value }
    $ordRev = [ordered]@{}
    foreach ($key in @('e2e', 'clients', 'launchers', 'packageVersion', 'schemaVersion')) { $ordRev[$key] = $ordObj.PSObject.Properties[$key].Value }
    [System.IO.File]::WriteAllText($ordPath, (($ordRev | ConvertTo-Json -Depth 30) + "`n"), [System.Text.UTF8Encoding]::new($false))
    $ordBefore = [System.IO.File]::ReadAllText($ordPath)
    $ordBackupsBefore = @(Get-ChildItem -LiteralPath (Split-Path -Parent $ordPath) -Filter 'install-manifest.json.xpz-mcp.bak-*' -ErrorAction SilentlyContinue).Count
    $ordResult = Set-McpManifest -Value $ordValue
    $ordBackupsAfter = @(Get-ChildItem -LiteralPath (Split-Path -Parent $ordPath) -Filter 'install-manifest.json.xpz-mcp.bak-*' -ErrorAction SilentlyContinue).Count
    Assert-True ([string]$ordResult.Status -eq 'unchanged') "(key-order) Set-McpManifest devolve unchanged; obtido $($ordResult.Status)"
    Assert-True ([System.IO.File]::ReadAllText($ordPath) -ceq $ordBefore) '(key-order) manifesto nao foi regravado'
    Assert-True ($ordBackupsAfter -eq $ordBackupsBefore) "(key-order) nenhum backup novo; antes=$ordBackupsBefore depois=$ordBackupsAfter"

    # 9i. Manifesto corrompido (chave extra): o auditor trata como bloqueio, como os mutadores.
    # Sem bloqueio, INTEGRATIONS_OK afirmaria um estado que o registro nao consegue confirmar.
    $corruptPath = Get-McpManifestPath
    $corruptObj = Get-Content -Raw -LiteralPath $corruptPath | ConvertFrom-Json -AsHashtable
    $corruptObj['chaveExtraManual'] = 'valor-do-usuario'
    [System.IO.File]::WriteAllText($corruptPath, (($corruptObj | ConvertTo-Json -Depth 30) + "`n"), [System.Text.UTF8Encoding]::new($false))
    $corruptAuditOutput = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $corruptAuditExit = $LASTEXITCODE
    $corruptAudit = (($corruptAuditOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $corruptFindings = @($corruptAudit.findings | Where-Object { $_.code -eq 'manifesto_corrompido' })
    Assert-True ($corruptFindings.Count -eq 1 -and [string]$corruptFindings[0].class -eq 'blocking') '(corrupt) manifesto_corrompido com classe blocking no auditor'
    Assert-True ([string]$corruptAudit.overall -eq 'INTEGRATIONS_GAPS') "(corrupt) overall GAPS com manifesto corrompido; obtido $($corruptAudit.overall)"
    Assert-True ($corruptAuditExit -eq 67) "(corrupt) exit 67 (manifesto_corrompido); obtido $corruptAuditExit"

    # 9i-b. Mutadores com o mesmo manifesto corrompido: exit 67 = escrita recusada. O Uninstall nao
    # remove a entrada do OpenCode nem o cofre; o Install nao recria o launcher nem regrava config.json.
    # Estado proprio: instalacao limpa com entrada nos dois clientes, depois a mesma corrupcao (chave extra).
    Remove-Item -LiteralPath $corruptPath -Force -ErrorAction SilentlyContinue
    [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(corrupt-mutators) install inicial exit 0'
    Assert-True ([System.IO.File]::ReadAllText($ocFile) -match '"jev"') '(corrupt-mutators) entrada do OpenCode presente'
    $corruptObj = Get-Content -Raw -LiteralPath $corruptPath | ConvertFrom-Json -AsHashtable
    $corruptObj['chaveExtraManual'] = 'valor-do-usuario'
    [System.IO.File]::WriteAllText($corruptPath, (($corruptObj | ConvertTo-Json -Depth 30) + "`n"), [System.Text.UTF8Encoding]::new($false))
    $corruptManifestBefore = [System.IO.File]::ReadAllText($corruptPath)
    $corruptOcBefore = [System.IO.File]::ReadAllText($ocFile)
    $corruptRm = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveVault = $true }
    Assert-True ($corruptRm.Exit -eq 67 -and -not [bool]$corruptRm.Json.changed) "(corrupt-uninstall) exit 67 sem mudanca; obtido exit $($corruptRm.Exit) changed=$($corruptRm.Json.changed)"
    Assert-True (-not [bool]$corruptRm.Json.vaultRemoved -and (Test-McpVaultExists)) '(corrupt-uninstall) cofre preservado'
    Assert-True ([System.IO.File]::ReadAllText($ocFile) -ceq $corruptOcBefore) '(corrupt-uninstall) entrada do OpenCode intacta'
    Assert-True ([System.IO.File]::ReadAllText($corruptPath) -ceq $corruptManifestBefore) '(corrupt-uninstall) manifesto intacto'
    $corruptLauncherBackup = [System.IO.File]::ReadAllBytes($launcherPath)
    $corruptConfigBefore = [System.IO.File]::ReadAllText((Get-McpConfigPath))
    Remove-Item -LiteralPath $launcherPath -Force
    $corruptInstOutput = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client opencode 2>&1)
    $corruptInstExit = $LASTEXITCODE
    $corruptInst = (($corruptInstOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ($corruptInstExit -eq 67 -and -not [bool]$corruptInst.changed) "(corrupt-install) exit 67 sem mudanca; obtido exit $corruptInstExit changed=$($corruptInst.changed)"
    Assert-True (-not (Test-Path -LiteralPath $launcherPath)) '(corrupt-install) launcher nao recriado antes do bloqueio'
    Assert-True ([System.IO.File]::ReadAllText((Get-McpConfigPath)) -ceq $corruptConfigBefore) '(corrupt-install) config.json intacto'
    [System.IO.File]::WriteAllBytes($launcherPath, $corruptLauncherBackup)

    # 9i-c. Launcher de molde anterior (sem a linha de revisao), reconhecido por sentinela e hash
    # registrado no manifesto: a auditoria nao pode dar ok; pede reparo, e o reparo re-emite a rev atual.
    Remove-Item -LiteralPath $corruptPath -Force -ErrorAction SilentlyContinue
    [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(launcher-old) install inicial exit 0'
    $oldLauncherText = ([System.IO.File]::ReadAllText($launcherPath)) -replace '(?m)^# template-revision: \d+\r?\n', ''
    Assert-True ((Get-McpLauncherTextRevision -Text $oldLauncherText) -eq 1) '(launcher-old) copia sem linha de revisao vale rev 1'
    [System.IO.File]::WriteAllText($launcherPath, $oldLauncherText, [System.Text.UTF8Encoding]::new($false))
    $oldManifest = Get-McpManifest
    $oldManifestValue = Set-McpManifestLauncher -Manifest $oldManifest.Value -Version '0.13.0' -Path $launcherPath -Sentinel (Get-McpLauncherSentinel) -Hash ([string](Read-McpTextDocument -Path $launcherPath).Hash)
    $null = Set-McpManifest -Value $oldManifestValue
    $oldAuditOutput = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $oldAuditExit = $LASTEXITCODE
    $oldAudit = (($oldAuditOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ([string]$oldAudit.launcher.state -eq 'launcher_desatualizado') "(launcher-old) estado launcher_desatualizado; obtido $($oldAudit.launcher.state)"
    Assert-True (@($oldAudit.findings | Where-Object { $_.code -eq 'launcher_desatualizado' -and $_.class -eq 'blocking' }).Count -eq 1) '(launcher-old) achado blocking'
    Assert-True ([string]$oldAudit.overall -eq 'INTEGRATIONS_GAPS' -and $oldAuditExit -eq 65) "(launcher-old) GAPS com exit 65; obtido $($oldAudit.overall)/$oldAuditExit"
    Assert-True (@($oldAudit.nextActions | Where-Object { $_ -match '-Action repair' }).Count -ge 1) '(launcher-old) acao sugerida: reparo'
    $null = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client all 2>&1)
    Assert-True ((Get-McpLauncherTextRevision -Text ([System.IO.File]::ReadAllText($launcherPath))) -eq (Get-McpLauncherTemplateRevision)) '(launcher-old) reparo re-emite a revisao atual'
    $repairedAuditOutput = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $repairedAudit = (($repairedAuditOutput | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    Assert-True ([string]$repairedAudit.launcher.state -eq 'ok') "(launcher-old) launcher ok apos o reparo; obtido $($repairedAudit.launcher.state)"

    # 9j. Configuracao de cliente que nao e arquivo regular (aqui, diretorio no lugar do arquivo): conflito
    # bloqueante. -RemoveSkillData nao remove launcher nem vendor, e o Install nao escreve. Um link
    # simbolico ou reparse point cai no mesmo ramo; o caso com link real e coberto pela secao 9l (condicional a privilegio).
    Remove-Item -LiteralPath (Get-McpManifestPath) -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path -LiteralPath $ocFile)) {
        [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    }
    if (-not (Test-Path -LiteralPath $cxFile)) {
        [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))
    }
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(nonregular) install inicial exit 0'

    # Caso A: OpenCode com diretorio no lugar de opencode.jsonc.
    Remove-Item -LiteralPath $ocFile -Force
    $null = New-Item -ItemType Directory -Path $ocFile
    $nrA = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true }
    Assert-True ($nrA.Exit -ne 0) "(nonregular-opencode) -RemoveSkillData bloqueado; obtido exit $($nrA.Exit)"
    Assert-True (-not [bool]$nrA.Json.dataRemoved -and -not [bool]$nrA.Json.launcherRemoved -and -not [bool]$nrA.Json.vendorRemoved) '(nonregular-opencode) nenhum dado removido'
    Assert-True ((Test-Path -LiteralPath $launcherPath) -and (Test-Path -LiteralPath $vendorDir)) '(nonregular-opencode) launcher e vendor preservados'
    Assert-True (@($nrA.Json.findings | Where-Object { $_.code -eq 'entrada_em_conflito' -and $_.class -eq 'blocking' }).Count -ge 1) '(nonregular-opencode) achado entrada_em_conflito blocking'
    Remove-Item -LiteralPath $ocFile -Recurse -Force
    [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))

    # Caso B: Codex com diretorio no lugar de config.toml.
    Assert-True ((Invoke-McpInstallForRemoval) -eq 0) '(nonregular) reinstall antes do caso Codex exit 0'
    Remove-Item -LiteralPath $cxFile -Force
    $null = New-Item -ItemType Directory -Path $cxFile
    $nrInstall = @(& (Join-Path $scriptDir 'Install-McpIntegration.ps1') -Action repair -Client codex 2>&1)
    $nrInstallExit = $LASTEXITCODE
    Assert-True ($nrInstallExit -ne 0) "(nonregular-codex) Install recusa escrever; obtido exit $nrInstallExit"
    Assert-True ((Get-Item -LiteralPath $cxFile).PSIsContainer) '(nonregular-codex) Install nao substitui o diretorio'
    $nrB = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true }
    Assert-True ($nrB.Exit -ne 0) "(nonregular-codex) -RemoveSkillData bloqueado; obtido exit $($nrB.Exit)"
    Assert-True (-not [bool]$nrB.Json.dataRemoved -and -not [bool]$nrB.Json.launcherRemoved -and -not [bool]$nrB.Json.vendorRemoved) '(nonregular-codex) nenhum dado removido'
    Assert-True ((Test-Path -LiteralPath $launcherPath) -and (Test-Path -LiteralPath $vendorDir)) '(nonregular-codex) launcher e vendor preservados'
    Assert-True (@($nrB.Json.findings | Where-Object { $_.code -eq 'entrada_em_conflito' -and $_.class -eq 'blocking' }).Count -ge 1) '(nonregular-codex) achado entrada_em_conflito blocking'
    Remove-Item -LiteralPath $cxFile -Recurse -Force
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))

    # 9k. Auditor com configuracao que nao e arquivo regular: conflito bloqueante (entrada_em_conflito), nao
    # ausencia; e nao sugere Install (que recusa por conflito). Vale para OpenCode e Codex.
    Remove-Item -LiteralPath $ocFile -Force
    $null = New-Item -ItemType Directory -Path $ocFile
    Remove-Item -LiteralPath $cxFile -Force
    $null = New-Item -ItemType Directory -Path $cxFile
    $aud9k = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $aud9kJson = (($aud9k | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $conflictFindings = @($aud9kJson.findings | Where-Object { $_.code -eq 'entrada_em_conflito' -and $_.class -eq 'blocking' })
    # O Codex e detectado pela pasta .codex do ambiente de teste. O OpenCode nao e detectado aqui, e o auditor
    # Cliente nao detectado tambem avisa quando o caminho de configuracao nao e arquivo regular.
    Assert-True ($conflictFindings.Count -ge 2) "(audit-nonregular) entrada_em_conflito blocking para opencode (nao detectado) e codex; obtido $($conflictFindings.Count)"
    Assert-True ([string]$aud9kJson.overall -eq 'INTEGRATIONS_GAPS') "(audit-nonregular) overall GAPS; obtido $($aud9kJson.overall)"
    Assert-True (@($aud9kJson.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client (codex|opencode)' }).Count -eq 0) '(audit-nonregular) nao sugere Install para cliente em conflito'
    Remove-Item -LiteralPath $ocFile -Recurse -Force
    [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))
    Remove-Item -LiteralPath $cxFile -Recurse -Force
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))

    # 9m. Sugestao de Install com config.json personalizado: Codex e OpenCode levam baseUrl/model atuais
    # (sem eles o Install grava o preset); endpoint fora do preset ja confirmado leva -ConfirmEndpoint.
    $null = Set-McpConfig -BaseUrl 'https://custom.example/provider/v1' -Model 'custom/jev-model' -EndpointConfirmed $true
    $aud9m = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $aud9mJson = (($aud9m | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $codexSuggest9m = @($aud9mJson.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client codex(?!.*MigrateLegacy)' })
    $opencodeSuggest9m = @($aud9mJson.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client opencode(?!.*MigrateLegacy)' })
    Assert-True ($codexSuggest9m.Count -eq 1) "(audit-custom-codex) uma sugestao de Install do codex; obtido $($codexSuggest9m.Count)"
    Assert-True ($codexSuggest9m.Count -eq 1 -and $codexSuggest9m[0] -like "*-BaseUrl 'https://custom.example/provider/v1' -Model 'custom/jev-model'*") "(audit-custom-codex) sugestao leva baseUrl e model atuais; obtido: $($codexSuggest9m -join ' | ')"
    Assert-True ($codexSuggest9m.Count -eq 1 -and $codexSuggest9m[0] -like '*-ConfirmEndpoint*') '(audit-custom-codex) sugestao leva -ConfirmEndpoint para endpoint ja confirmado'
    Assert-True ($opencodeSuggest9m.Count -eq 1) "(audit-custom-opencode) uma sugestao de Install do opencode; obtido $($opencodeSuggest9m.Count)"
    Assert-True ($opencodeSuggest9m.Count -eq 1 -and $opencodeSuggest9m[0] -like "*-BaseUrl 'https://custom.example/provider/v1' -Model 'custom/jev-model'*") "(audit-custom-opencode) sugestao leva baseUrl e model atuais; obtido: $($opencodeSuggest9m -join ' | ')"
    Assert-True ($opencodeSuggest9m.Count -eq 1 -and $opencodeSuggest9m[0] -like '*-ConfirmEndpoint*') '(audit-custom-opencode) sugestao leva -ConfirmEndpoint para endpoint ja confirmado'

    # 9m2. Codex com entrada manual migravel: so -MigrateLegacy (com BaseUrl/Model), sem Install cru conflitante.
    $manualCodexAudit = @"
model = `"gpt-5`"

[mcp_servers.jev]
command = `"node`"
args = [`"legacy.js`"]
"@
    [System.IO.File]::WriteAllText($cxFile, $manualCodexAudit, [System.Text.UTF8Encoding]::new($false))
    $aud9m2 = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $aud9m2Json = (($aud9m2 | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $codexMigrate9m2 = @($aud9m2Json.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client codex.*MigrateLegacy' })
    $codexPlain9m2 = @($aud9m2Json.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client codex' -and $_ -notmatch 'MigrateLegacy' })
    Assert-True ($codexMigrate9m2.Count -eq 1) "(audit-migrate-codex) uma sugestao MigrateLegacy do codex; obtido $($codexMigrate9m2.Count) :: $($codexMigrate9m2 -join ' | ')"
    Assert-True ($codexMigrate9m2.Count -eq 1 -and $codexMigrate9m2[0] -like "*-BaseUrl 'https://custom.example/provider/v1' -Model 'custom/jev-model'*") "(audit-migrate-codex) MigrateLegacy leva baseUrl e model; obtido: $($codexMigrate9m2 -join ' | ')"
    Assert-True ($codexMigrate9m2.Count -eq 1 -and $codexMigrate9m2[0] -like '*-ConfirmEndpoint*') '(audit-migrate-codex) MigrateLegacy leva -ConfirmEndpoint'
    Assert-True ($codexPlain9m2.Count -eq 0) "(audit-migrate-codex) sem Install cru do codex quando ha MigrateLegacy; obtido: $($codexPlain9m2 -join ' | ')"
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))
    $null = Set-McpConfig -BaseUrl 'https://api.commandcode.ai/provider/v1/systemone' -Model 'typesafe/jev' -EndpointConfirmed $true

    # 9m3. Codex sem Python 3.11+: o edicao_manual_necessaria e aviso, nao entrada migravel. A auditoria nao
    # sugere -MigrateLegacy (o Install devolveria python_indisponivel) e mantem o Install simples, que entrega o snippet.
    $savedPath9m3 = $env:PATH
    $env:PATH = $env:SystemRoot + '\System32'
    try {
        $aud9m3 = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    } finally {
        $env:PATH = $savedPath9m3
    }
    $aud9m3Json = (($aud9m3 | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $codexWarnManual9m3 = @($aud9m3Json.clients.codex.findings | Where-Object { $_.code -eq 'edicao_manual_necessaria' -and $_.class -eq 'warn' })
    $codexMigrate9m3 = @($aud9m3Json.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client codex.*MigrateLegacy' })
    $codexPlain9m3 = @($aud9m3Json.nextActions | Where-Object { $_ -match 'Install-McpIntegration\.ps1 -Client codex' -and $_ -notmatch 'MigrateLegacy' })
    Assert-True ($codexWarnManual9m3.Count -eq 1) "(audit-no-python-codex) pre-condicao: aviso edicao_manual_necessaria sem Python; obtido $($codexWarnManual9m3.Count)"
    Assert-True ($codexMigrate9m3.Count -eq 0) "(audit-no-python-codex) sem sugestao MigrateLegacy sem Python; obtido: $($codexMigrate9m3 -join ' | ')"
    Assert-True ($codexPlain9m3.Count -eq 1) "(audit-no-python-codex) uma sugestao de Install simples do codex; obtido $($codexPlain9m3.Count) :: $($codexPlain9m3 -join ' | ')"

    # 9n. Link simbolico (reparse point real) no lugar do config.toml: mesmo ramo de 9j. Criar link exige
    # privilegio (ou Modo de Desenvolvedor); sem ele o caso e registrado como SKIP e nada e afirmado.
    $symTarget = "$cxFile.real"
    $symlinkOk = $false
    try {
        Remove-Item -LiteralPath $cxFile -Force -ErrorAction SilentlyContinue
        [System.IO.File]::WriteAllText($symTarget, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))
        New-Item -ItemType SymbolicLink -Path $cxFile -Target $symTarget -ErrorAction Stop | Out-Null
        $symlinkOk = $true
    } catch {
        Write-Host "[SKIP] 9n link simbolico indisponivel (sem privilegio ou Modo de Desenvolvedor): $($_.Exception.Message)" -ForegroundColor Yellow
    }
    if ($symlinkOk) {
        Assert-True ((Get-Item -LiteralPath $cxFile -Force).Attributes.HasFlag([System.IO.FileAttributes]::ReparsePoint)) '(symlink) config.toml e reparse point'
        $nrSym = Invoke-McpRemovalCase -Params @{ Client = 'all'; RemoveSkillData = $true }
        Assert-True ($nrSym.Exit -ne 0) "(symlink) -RemoveSkillData bloqueado; obtido exit $($nrSym.Exit)"
        Assert-True (-not [bool]$nrSym.Json.dataRemoved -and -not [bool]$nrSym.Json.launcherRemoved -and -not [bool]$nrSym.Json.vendorRemoved) '(symlink) nenhum dado removido'
        Assert-True ((Test-Path -LiteralPath $launcherPath) -and (Test-Path -LiteralPath $vendorDir)) '(symlink) launcher e vendor preservados'
        Assert-True (@($nrSym.Json.findings | Where-Object { $_.code -eq 'entrada_em_conflito' -and $_.class -eq 'blocking' }).Count -ge 1) '(symlink) achado entrada_em_conflito blocking'
    }
    # Limpeza: remove so o link (sem -Recurse) e o alvo; restaura o config.toml regular.
    if (Test-Path -LiteralPath $cxFile) { Remove-Item -LiteralPath $cxFile -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $symTarget -Force -ErrorAction SilentlyContinue
    [System.IO.File]::WriteAllText($cxFile, "model = `"gpt-5`"`n", [System.Text.UTF8Encoding]::new($false))

    # 9m. Cliente detectado (opencode.json regular) com opencode.jsonc nao regular: um unico entrada_em_conflito
    # para o cliente, sem duplicar o achado do caminho nao detectado.
    Remove-Item -LiteralPath $ocFile -Force
    $null = New-Item -ItemType Directory -Path $ocFile
    $ocJsonFile = Join-Path $oc 'opencode.json'
    [System.IO.File]::WriteAllText($ocJsonFile, "{}`n", [System.Text.UTF8Encoding]::new($false))
    $aud9m = @(& (Join-Path $scriptDir 'Test-McpIntegrations.ps1') 2>&1)
    $aud9mJson = (($aud9m | ForEach-Object { [string]$_ }) -join "`n") | ConvertFrom-Json -AsHashtable
    $ocConflict9m = @($aud9mJson.findings | Where-Object { $_.code -eq 'entrada_em_conflito' -and $_.client -eq 'opencode' })
    Assert-True ($ocConflict9m.Count -eq 1) "(audit-detected-conflict) um unico entrada_em_conflito para opencode detectado; obtido $($ocConflict9m.Count)"
    Remove-Item -LiteralPath $ocFile -Recurse -Force
    Remove-Item -LiteralPath $ocJsonFile -Force
    [System.IO.File]::WriteAllText($ocFile, "{`n  `"mcp`": {}`n}`n", [System.Text.UTF8Encoding]::new($false))

    # 10. Gate do dist real, quando informado.
    if (-not [string]::IsNullOrWhiteSpace($DistManagedRoot)) {
        $distOutput = & (Get-Command pwsh).Source -NoProfile -File (Join-Path $scriptDir 'Test-McpDistEvidenceSelfTest.ps1') -ManagedRoot $DistManagedRoot 2>&1
        $distExit = $LASTEXITCODE
        Assert-True ($distExit -eq 0) "(dist) exit 0; obtido $distExit :: $(($distOutput | Select-Object -Last 3) -join ' | ')"
    }
} finally {
    $env:USERPROFILE = $originalProfile
    $env:LOCALAPPDATA = $originalLocalAppData
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($failures.Count -gt 0) {
    foreach ($failure in $failures) {
        Write-Output "FAIL: $failure"
    }
    Write-Output "XPZ_MCP_INTEGRATIONS_SELFTEST_FAILED: $($failures.Count)/$assertCount"
    exit 1
}
Write-Output "XPZ_MCP_INTEGRATIONS_SELFTEST_OK: $assertCount asserts"
exit 0
