#requires -Version 7.4

<#
.SYNOPSIS
    Suporte compartilhado para leitura, auditoria e atualizacao segura do manifesto
    ~/.gemini/config/skills.json do Antigravity no Windows.

.DESCRIPTION
    Windows-only (usa USERPROFILE, LOCALAPPDATA e GetLongPathName).
    Este arquivo apenas define funcoes compartilhadas pela auditoria
    (Test-XpzSkillsRegistration.ps1), pelo reparo (Invoke-GeneXusForAgentsSetupSafe.ps1)
    e pelo atualizador dedicado (Update-AntigravitySkillsManifest.ps1).
#>

Set-StrictMode -Version Latest

. (Join-Path $PSScriptRoot 'XpzAtomicTextWriteSupport.ps1')

Add-Type -Name XpzNativeLong -Namespace Xpz -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll", CharSet = System.Runtime.InteropServices.CharSet.Auto)]
public static extern uint GetLongPathName(string lpszShortPath, System.Text.StringBuilder lpszLongPath, uint cchBuffer);
'@ -ErrorAction SilentlyContinue | Out-Null

function Get-XpzRegistryExcludedSkills {
    return @('xpz-skills-setup', 'xpz-mcp-integrations-setup')
}

function ConvertTo-LongPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $Path }
    try {
        $sb = New-Object System.Text.StringBuilder 1024
        $n = [Xpz.XpzNativeLong]::GetLongPathName($Path, $sb, [uint32]1024)
        if ($n -gt 0 -and $n -lt 1024) { return $sb.ToString() }
    }
    catch { }
    return $Path
}

function Test-SamePath {
    param([string]$A, [string]$B)
    if ([string]::IsNullOrWhiteSpace($A) -or [string]::IsNullOrWhiteSpace($B)) { return $false }
    try {
        $pa = [System.IO.Path]::GetFullPath($A)
        $pb = [System.IO.Path]::GetFullPath($B)
        if ($pa -notmatch '^[A-Za-z]:\\$') { $pa = $pa.TrimEnd('\') }
        if ($pb -notmatch '^[A-Za-z]:\\$') { $pb = $pb.TrimEnd('\') }
        return [string]::Equals($pa, $pb, [System.StringComparison]::OrdinalIgnoreCase)
    }
    catch {
        return $false
    }
}

function ConvertTo-AntigravityManifestPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    $long = ConvertTo-LongPath -Path $full
    if ($long -notmatch '^[A-Za-z]:\\$') { $long = $long.TrimEnd('\') }
    return ($long -replace '\\', '/')
}

function Get-AntigravitySkillsManifestPath {
    param([Parameter(Mandatory = $true)][string]$ProfileRoot)
    return (Join-Path $ProfileRoot '.gemini\config\skills.json')
}

function Test-JsonHasComments {
    param([AllowEmptyString()][string]$Raw)
    if ([string]::IsNullOrEmpty($Raw)) { return $false }
    $inString = $false
    $escaped = $false
    $len = $Raw.Length
    for ($i = 0; $i -lt $len; $i++) {
        $ch = $Raw[$i]
        if ($inString) {
            if ($escaped) {
                $escaped = $false
                continue
            }
            if ($ch -eq '\') {
                $escaped = $true
                continue
            }
            if ($ch -eq '"') {
                $inString = $false
            }
            continue
        }
        if ($ch -eq '"') {
            $inString = $true
            continue
        }
        if ($ch -eq '/' -and ($i + 1) -lt $len) {
            $next = $Raw[$i + 1]
            if ($next -eq '/' -or $next -eq '*') {
                return $true
            }
        }
    }
    return $false
}

function Test-AntigravityPatternListMatch {
    param(
        [Parameter(Mandatory = $true)][string]$SkillName,
        [string[]]$Patterns
    )
    foreach ($pat in @($Patterns)) {
        if ([string]::IsNullOrWhiteSpace($pat)) { continue }
        if ([regex]::IsMatch($SkillName, $pat, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
            return $true
        }
    }
    return $false
}

function Read-AntigravitySkillsManifest {
    param([Parameter(Mandatory = $true)][string]$ProfileRoot)

    $manifestPath = Get-AntigravitySkillsManifestPath -ProfileRoot $ProfileRoot
    $result = [ordered]@{
        present         = $false
        path            = $manifestPath
        validJson       = $true
        hasComments     = $false
        inheritsPresent = $false
        entries         = @()
        topLevelExclude = @()
        invalidEntries  = @()
        rawObject       = $null
        error           = ''
    }

    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        return $result
    }

    $result.present = $true
    $raw = ''
    try {
        $raw = Get-Content -LiteralPath $manifestPath -Raw -Encoding utf8
    }
    catch {
        $result.validJson = $false
        $result.error = "READ_ERROR: $($_.Exception.Message)"
        return $result
    }

    if ([string]::IsNullOrWhiteSpace($raw)) {
        $result.validJson = $false
        $result.error = 'EMPTY_MANIFEST'
        return $result
    }

    if (Test-JsonHasComments -Raw $raw) {
        $result.validJson = $false
        $result.hasComments = $true
        $result.error = 'JSONC_COMMENTS_NOT_SUPPORTED'
        return $result
    }

    $parsed = $null
    try {
        $parsed = $raw | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        $result.validJson = $false
        $result.error = "INVALID_JSON: $($_.Exception.Message)"
        return $result
    }

    if ($null -eq $parsed -or $parsed -isnot [System.Management.Automation.PSCustomObject]) {
        $result.validJson = $false
        $result.error = 'NON_OBJECT_ROOT'
        return $result
    }

    $result.rawObject = $parsed

    $inheritsProp = $parsed.PSObject.Properties['inherits']
    if ($null -ne $inheritsProp -and $null -ne $inheritsProp.Value -and @($inheritsProp.Value).Count -gt 0) {
        $result.inheritsPresent = $true
    }

    $topExcludeProp = $parsed.PSObject.Properties['exclude']
    if ($null -ne $topExcludeProp -and $null -ne $topExcludeProp.Value) {
        $topList = [System.Collections.Generic.List[string]]::new()
        foreach ($p in @($topExcludeProp.Value)) {
            $s = [string]$p
            if ([string]::IsNullOrWhiteSpace($s)) { continue }
            try {
                [void][regex]::new($s)
                [void]$topList.Add($s)
            }
            catch {
                $result.invalidEntries += [ordered]@{ path = '<top-level-exclude>'; pattern = $s; reason = 'invalid-regex' }
            }
        }
        $result.topLevelExclude = @($topList)
    }

    $entriesProp = $parsed.PSObject.Properties['entries']
    $validEntries = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $entriesProp -and $null -ne $entriesProp.Value) {
        foreach ($ent in @($entriesProp.Value)) {
            if ($null -eq $ent -or $ent -isnot [System.Management.Automation.PSCustomObject]) {
                $result.invalidEntries += [ordered]@{ path = '<non-object-entry>'; reason = 'invalid-entry-shape' }
                continue
            }
            $pathProp = $ent.PSObject.Properties['path']
            $rawPath = if ($null -ne $pathProp) { [string]$pathProp.Value } else { '' }
            if ([string]::IsNullOrWhiteSpace($rawPath)) {
                $result.invalidEntries += [ordered]@{ path = ''; reason = 'missing-path' }
                continue
            }
            if ($rawPath -eq '~' -or $rawPath -match '^~[/\\]') {
                $result.invalidEntries += [ordered]@{ path = $rawPath; reason = 'unexpanded-tilde' }
                continue
            }
            if ($rawPath -match '%[^%]+%|\$[A-Za-z_]') {
                $result.invalidEntries += [ordered]@{ path = $rawPath; reason = 'unexpanded-env-var' }
                continue
            }
            if (-not [System.IO.Path]::IsPathRooted($rawPath) -or $rawPath -match '^[/\\](?![/\\])') {
                $result.invalidEntries += [ordered]@{ path = $rawPath; reason = 'relative-or-drive-less-path' }
                continue
            }
            $winPath = $rawPath -replace '/', '\'
            if (-not (Test-Path -LiteralPath $winPath -PathType Container)) {
                $result.invalidEntries += [ordered]@{ path = $rawPath; reason = 'directory-not-found' }
                continue
            }

            $entryExclude = @()
            $exProp = $ent.PSObject.Properties['exclude']
            if ($null -ne $exProp -and $null -ne $exProp.Value) {
                $exList = [System.Collections.Generic.List[string]]::new()
                $exValid = $true
                foreach ($p in @($exProp.Value)) {
                    $s = [string]$p
                    if ([string]::IsNullOrWhiteSpace($s)) { continue }
                    try {
                        [void][regex]::new($s)
                        [void]$exList.Add($s)
                    }
                    catch {
                        $result.invalidEntries += [ordered]@{ path = $rawPath; pattern = $s; reason = 'invalid-regex' }
                        $exValid = $false
                    }
                }
                if (-not $exValid) { continue }
                $entryExclude = @($exList)
            }

            $entryIncludeOnly = @()
            $incProp = $ent.PSObject.Properties['include_only']
            if ($null -ne $incProp -and $null -ne $incProp.Value) {
                $incList = [System.Collections.Generic.List[string]]::new()
                $incValid = $true
                foreach ($p in @($incProp.Value)) {
                    $s = [string]$p
                    if ([string]::IsNullOrWhiteSpace($s)) { continue }
                    try {
                        [void][regex]::new($s)
                        [void]$incList.Add($s)
                    }
                    catch {
                        $result.invalidEntries += [ordered]@{ path = $rawPath; pattern = $s; reason = 'invalid-regex' }
                        $incValid = $false
                    }
                }
                if (-not $incValid) { continue }
                $entryIncludeOnly = @($incList)
            }

            $resolvedDir = ConvertTo-LongPath -Path ([System.IO.Path]::GetFullPath($winPath))
            [void]$validEntries.Add([ordered]@{
                rawPath     = $rawPath
                winPath     = $resolvedDir
                exclude     = @($entryExclude)
                includeOnly = @($entryIncludeOnly)
            })
        }
    }
    $result.entries = @($validEntries)
    return $result
}

function Test-AntigravityManifestCoversSkill {
    param(
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)][string]$SkillName,
        [Parameter(Mandatory = $true)][string]$ExpectedParentDir
    )

    if (-not [bool]$Manifest.present -or -not [bool]$Manifest.validJson) {
        return [ordered]@{ covered = $false; entryPath = ''; excluded = $false }
    }
    if ([string]::IsNullOrWhiteSpace($ExpectedParentDir)) {
        return [ordered]@{ covered = $false; entryPath = ''; excluded = $false }
    }

    # Fail-closed: regex invalida no exclude global foi retirada de topLevelExclude;
    # sem isso a cobertura poderia continuar positiva e liberar limpeza.
    foreach ($inv in @($Manifest.invalidEntries)) {
        if ([string]$inv.reason -eq 'invalid-regex' -and [string]$inv.path -eq '<top-level-exclude>') {
            return [ordered]@{ covered = $false; entryPath = ''; excluded = $false }
        }
    }

    $skillMd = Join-Path (Join-Path $ExpectedParentDir $SkillName) 'SKILL.md'
    if (-not (Test-Path -LiteralPath $skillMd -PathType Leaf)) {
        return [ordered]@{ covered = $false; entryPath = ''; excluded = $false }
    }

    $topExcluded = Test-AntigravityPatternListMatch -SkillName $SkillName -Patterns @($Manifest.topLevelExclude)
    if ($topExcluded) {
        return [ordered]@{ covered = $false; entryPath = ''; excluded = $true }
    }

    foreach ($ent in @($Manifest.entries)) {
        if (-not (Test-SamePath -A $ent.winPath -B $ExpectedParentDir)) { continue }
        if (@($ent.includeOnly).Count -gt 0) {
            if (-not (Test-AntigravityPatternListMatch -SkillName $SkillName -Patterns @($ent.includeOnly))) {
                continue
            }
        }
        if (@($ent.exclude).Count -gt 0) {
            if (Test-AntigravityPatternListMatch -SkillName $SkillName -Patterns @($ent.exclude)) {
                return [ordered]@{ covered = $false; entryPath = [string]$ent.rawPath; excluded = $true }
            }
        }
        return [ordered]@{ covered = $true; entryPath = [string]$ent.rawPath; excluded = $false }
    }

    return [ordered]@{ covered = $false; entryPath = ''; excluded = $false }
}

function Get-AntigravityManifestAudit {
    param(
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [AllowEmptyString()][string]$PayloadSkillsRoot = '',
        [string[]]$InternalSkills = @(),
        [string[]]$ExternalSkills = @()
    )

    $excludedSetup = @(Get-XpzRegistryExcludedSkills)
    $exposedSetup = [System.Collections.Generic.List[string]]::new()
    $staleEntries = [System.Collections.Generic.List[object]]::new()

    if ([bool]$Manifest.present -and [bool]$Manifest.validJson) {
        # Conservador: setup skill so conta como bloqueada se o nome literal estiver no exclude.
        $topLiteralSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($p in @($Manifest.topLevelExclude)) { [void]$topLiteralSet.Add($p) }

        foreach ($ent in @($Manifest.entries)) {
            if (Test-SamePath -A $ent.winPath -B $RepoRoot) {
                $entryLiteralSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
                foreach ($p in @($ent.exclude)) { [void]$entryLiteralSet.Add($p) }

                foreach ($setupSkill in $excludedSetup) {
                    $dirHasSkill = Test-Path -LiteralPath (Join-Path (Join-Path $RepoRoot $setupSkill) 'SKILL.md') -PathType Leaf
                    if (-not $dirHasSkill) { continue }
                    if (@($ent.includeOnly).Count -gt 0 -and -not (Test-AntigravityPatternListMatch -SkillName $setupSkill -Patterns @($ent.includeOnly))) {
                        continue
                    }
                    if (-not $topLiteralSet.Contains($setupSkill) -and -not $entryLiteralSet.Contains($setupSkill)) {
                        [void]$exposedSetup.Add($setupSkill)
                    }
                }
            }
            elseif (-not (Test-SamePath -A $ent.winPath -B $PayloadSkillsRoot)) {
                # Detectar entradas apontando para outro clone/copia do repo ou payload antigo
                $matched = [System.Collections.Generic.List[string]]::new()
                $allKnown = @($InternalSkills) + @($ExternalSkills)
                foreach ($sk in $allKnown) {
                    if ([string]::IsNullOrWhiteSpace($sk)) { continue }
                    if (Test-Path -LiteralPath (Join-Path (Join-Path $ent.winPath $sk) 'SKILL.md') -PathType Leaf) {
                        if (@($ent.includeOnly).Count -gt 0 -and -not (Test-AntigravityPatternListMatch -SkillName $sk -Patterns @($ent.includeOnly))) {
                            continue
                        }
                        if (@($ent.exclude).Count -gt 0 -and (Test-AntigravityPatternListMatch -SkillName $sk -Patterns @($ent.exclude))) {
                            continue
                        }
                        [void]$matched.Add($sk)
                    }
                }
                if ($matched.Count -gt 0) {
                    [void]$staleEntries.Add([ordered]@{
                        path   = [string]$ent.rawPath
                        skills = @($matched)
                        reason = 'stale-source-outside-repo-or-payload'
                    })
                }
            }
        }
    }

    return [ordered]@{
        present            = [bool]$Manifest.present
        path               = [string]$Manifest.path
        validJson          = [bool]$Manifest.validJson
        hasComments        = [bool]$Manifest.hasComments
        inheritsPresent    = [bool]$Manifest.inheritsPresent
        coverageNote       = if ([bool]$Manifest.inheritsPresent) { 'best-effort-without-inherits-resolution' } else { '' }
        exposedSetupSkills = @($exposedSetup | Select-Object -Unique)
        invalidEntries     = @($Manifest.invalidEntries)
        staleEntries       = @($staleEntries)
        error              = [string]$Manifest.error
    }
}

function Save-AntigravitySkillsManifest {
    param(
        [Parameter(Mandatory = $true)][string]$ProfileRoot,
        [string]$RepoRoot = '',
        [string]$PayloadSkillsRoot = '',
        [bool]$IncludeRepo = $false,
        [bool]$IncludeGx4aPayload = $false
    )

    $manifest = Read-AntigravitySkillsManifest -ProfileRoot $ProfileRoot
    if ([bool]$manifest.present -and -not [bool]$manifest.validJson) {
        throw ("BLOCK: manifesto Antigravity invalido ou com comentarios JSONC ({0}): {1}" -f $manifest.error, $manifest.path)
    }

    $manifestPath = [string]$manifest.path
    $configDir = Split-Path -Parent $manifestPath
    if (-not (Test-Path -LiteralPath $configDir -PathType Container)) {
        New-Item -ItemType Directory -Path $configDir -Force | Out-Null
    }

    $rootDict = [ordered]@{}
    if ($null -ne $manifest.rawObject) {
        foreach ($prop in @($manifest.rawObject.PSObject.Properties)) {
            $rootDict[$prop.Name] = $prop.Value
        }
    }

    $existingEntries = @()
    if ($rootDict.Contains('entries') -and $null -ne $rootDict['entries']) {
        $existingEntries = @($rootDict['entries'])
    }

    $newEntries = [System.Collections.Generic.List[object]]::new()
    foreach ($e in $existingEntries) {
        [void]$newEntries.Add($e)
    }

    $warnings = [System.Collections.Generic.List[string]]::new()
    if ([bool]$manifest.inheritsPresent) {
        [void]$warnings.Add('inherits presente no manifesto; preservado sem resolucao recursiva.')
    }

    $upsertEntry = {
        param([string]$DirPath, [string[]]$RequiredExcludes)
        $targetNorm = ConvertTo-AntigravityManifestPath -Path $DirPath
        $targetWin = $targetNorm -replace '/', '\'
        $foundIdx = -1
        for ($i = 0; $i -lt $newEntries.Count; $i++) {
            $cur = $newEntries[$i]
            if ($null -ne $cur -and $cur.PSObject.Properties['path']) {
                $curRaw = [string]$cur.path
                $curWin = $curRaw -replace '/', '\'
                if ([System.IO.Path]::IsPathRooted($curWin) -and (Test-SamePath -A $curWin -B $targetWin)) {
                    $foundIdx = $i
                    break
                }
            }
        }

        if ($foundIdx -ge 0) {
            $cur = $newEntries[$foundIdx]
            $entryDict = [ordered]@{}
            foreach ($p in @($cur.PSObject.Properties)) {
                $entryDict[$p.Name] = $p.Value
            }
            $entryDict['path'] = $targetNorm
            if ($entryDict.Contains('include_only') -and @($entryDict['include_only']).Count -gt 0) {
                [void]$warnings.Add(("Entrada '{0}' possui include_only pre-existente; preservado." -f $targetNorm))
            }
            if ($RequiredExcludes.Count -gt 0) {
                $exList = [System.Collections.Generic.List[string]]::new()
                if ($entryDict.Contains('exclude') -and $null -ne $entryDict['exclude']) {
                    foreach ($x in @($entryDict['exclude'])) {
                        if (-not [string]::IsNullOrWhiteSpace([string]$x)) { [void]$exList.Add([string]$x) }
                    }
                }
                foreach ($req in $RequiredExcludes) {
                    if ($exList -cnotcontains $req) { [void]$exList.Add($req) }
                }
                $entryDict['exclude'] = @($exList)
            }
            $newEntries[$foundIdx] = [pscustomobject]$entryDict
        }
        else {
            $entryDict = [ordered]@{ path = $targetNorm }
            if ($RequiredExcludes.Count -gt 0) {
                $entryDict['exclude'] = @($RequiredExcludes)
            }
            [void]$newEntries.Add([pscustomobject]$entryDict)
        }
    }

    if ($IncludeRepo) {
        if ([string]::IsNullOrWhiteSpace($RepoRoot) -or -not (Test-Path -LiteralPath $RepoRoot -PathType Container)) {
            throw ("BLOCK: RepoRoot invalido para skills.json: {0}" -f $RepoRoot)
        }
        & $upsertEntry $RepoRoot @(Get-XpzRegistryExcludedSkills)
    }

    if ($IncludeGx4aPayload) {
        if ([string]::IsNullOrWhiteSpace($PayloadSkillsRoot) -or -not (Test-Path -LiteralPath $PayloadSkillsRoot -PathType Container)) {
            throw ("BLOCK: PayloadSkillsRoot invalido para skills.json: {0}" -f $PayloadSkillsRoot)
        }
        & $upsertEntry $PayloadSkillsRoot @()
    }

    $rootDict['entries'] = @($newEntries)

    $backupPath = ''
    if ([bool]$manifest.present) {
        $backupPath = Join-Path $configDir ('skills.json.bak-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
        Copy-Item -LiteralPath $manifestPath -Destination $backupPath -Force
    }

    $jsonText = (([pscustomobject]$rootDict) | ConvertTo-Json -Depth 12) + "`n"
    Write-XpzTextFileAtomic -Path $manifestPath -Text $jsonText -TempDir $configDir -ReplaceExisting | Out-Null

    return [ordered]@{
        manifestPath = $manifestPath
        backupPath   = $backupPath
        warnings     = @($warnings)
    }
}
