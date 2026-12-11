#requires -Version 7.4

<#
.SYNOPSIS
    Atualiza ~/.gemini/config/skills.json para registrar as skills XPZ e/ou
    do GeneXus for Agents no Antigravity no Windows.

.DESCRIPTION
    Windows-only (usa USERPROFILE, LOCALAPPDATA e GetLongPathName).
    Preserva inherits, exclude top-level, outras entries e propriedades
    desconhecidas. Falha fechado em JSON invalido ou com comentarios JSONC.
    Cria backup skills.json.bak-<timestamp> antes de sobrescrever e grava
    atomicamente em UTF-8 sem BOM.

    Opcionalmente, com -RemoveStaleGeminiJunctions, remove junctions residuais
    apenas em ~/.gemini/config/skills/ (nunca em ~/.agents/skills/), e somente
    quando o nome E o alvo forem skill gerenciada (inventario do RepoRoot e/ou
    do payload Gx4A com SKILL.md) E o manifesto atual cobrir a skill
    (Test-AntigravityManifestCoversSkill). Junctions de terceiros no mesmo
    diretorio — inclusive colisao de nome com alvo fora do inventario — e
    junctions sem cobertura confirmada no manifesto sao preservadas.

.EXAMPLE
    pwsh -NoProfile -File scripts/Update-AntigravitySkillsManifest.ps1 -IncludeRepo -IncludeGx4aPayload -WhatIf -AsJson
#>

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [string]$RepoRoot,
    [switch]$IncludeRepo,
    [switch]$IncludeGx4aPayload,
    [switch]$RemoveStaleGeminiJunctions,
    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'XpzAntigravitySkillsManifestSupport.ps1')

if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
    throw 'BLOCK: USERPROFILE nao definido.'
}
$profileRoot = $env:USERPROFILE

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
}
else {
    $RepoRoot = (Resolve-Path -LiteralPath $RepoRoot).Path
}

$payloadRoot = if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { '' } else { Join-Path $env:LOCALAPPDATA 'Programs\GeneXus\GeneXus4Agents\payload\skills' }

if (-not $IncludeRepo -and -not $IncludeGx4aPayload -and -not $RemoveStaleGeminiJunctions) {
    $IncludeRepo = $true
    if (-not [string]::IsNullOrWhiteSpace($payloadRoot) -and (Test-Path -LiteralPath $payloadRoot -PathType Container)) {
        $IncludeGx4aPayload = $true
    }
}

$manifestPath = Get-AntigravitySkillsManifestPath -ProfileRoot $profileRoot
$manifestWritten = $false
$backupPath = ''
$warnings = @()

if ($IncludeRepo -or $IncludeGx4aPayload) {
    $desc = ("Atualizar {0} (repo={1}; gx4aPayload={2})" -f $manifestPath, [bool]$IncludeRepo, [bool]$IncludeGx4aPayload)
    if ($PSCmdlet.ShouldProcess($manifestPath, $desc)) {
        $saved = Save-AntigravitySkillsManifest `
            -ProfileRoot $profileRoot `
            -RepoRoot $RepoRoot `
            -PayloadSkillsRoot $payloadRoot `
            -IncludeRepo ([bool]$IncludeRepo) `
            -IncludeGx4aPayload ([bool]$IncludeGx4aPayload)
        $manifestWritten = $true
        $backupPath = [string]$saved.backupPath
        $warnings = @($saved.warnings)
    }
}

$removedJunctions = [System.Collections.Generic.List[string]]::new()
$skippedUnmanagedJunctions = [System.Collections.Generic.List[string]]::new()
$skippedNotCoveredJunctions = [System.Collections.Generic.List[string]]::new()
if ($RemoveStaleGeminiJunctions) {
    $managedNames = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $managedTargets = [System.Collections.Generic.List[object]]::new()
    foreach ($root in @($RepoRoot, $payloadRoot)) {
        if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        $rootFull = [System.IO.Path]::GetFullPath($root)
        foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
            if (Test-Path -LiteralPath (Join-Path $dir.FullName 'SKILL.md') -PathType Leaf) {
                [void]$managedNames.Add([string]$dir.Name)
                [void]$managedTargets.Add([ordered]@{
                    name       = [string]$dir.Name
                    fullPath   = (ConvertTo-LongPath -Path ([System.IO.Path]::GetFullPath($dir.FullName)))
                    parentDir  = (ConvertTo-LongPath -Path $rootFull)
                })
            }
        }
    }

    $manifestForCleanup = Read-AntigravitySkillsManifest -ProfileRoot $profileRoot
    $geminiSkillsDir = Join-Path $profileRoot '.gemini\config\skills'
    if (Test-Path -LiteralPath $geminiSkillsDir -PathType Container) {
        foreach ($child in @(Get-ChildItem -LiteralPath $geminiSkillsDir -Force -ErrorAction SilentlyContinue)) {
            $item = Get-Item -LiteralPath $child.FullName -Force -ErrorAction SilentlyContinue
            if ($null -eq $item -or $item.LinkType -ne 'Junction') { continue }
            if (-not $managedNames.Contains([string]$item.Name)) {
                [void]$skippedUnmanagedJunctions.Add($item.FullName)
                continue
            }

            $targetRaw = $item.Target
            $target = ''
            if ($null -ne $targetRaw) {
                $targetArr = @($targetRaw)
                if ($targetArr.Count -gt 0) { $target = [string]$targetArr[0] }
            }
            $matchedManaged = $null
            if (-not [string]::IsNullOrWhiteSpace($target)) {
                foreach ($mt in $managedTargets) {
                    if (([string]$mt.name -eq [string]$item.Name) -and (Test-SamePath -A $target -B ([string]$mt.fullPath))) {
                        $matchedManaged = $mt
                        break
                    }
                }
            }
            if ($null -eq $matchedManaged) {
                # Nome gerenciado com alvo de terceiro (ou alvo ilegivel): preservar.
                [void]$skippedUnmanagedJunctions.Add($item.FullName)
                continue
            }

            $cov = Test-AntigravityManifestCoversSkill `
                -Manifest $manifestForCleanup `
                -SkillName ([string]$item.Name) `
                -ExpectedParentDir ([string]$matchedManaged.parentDir)
            if (-not [bool]$cov.covered) {
                [void]$skippedNotCoveredJunctions.Add($item.FullName)
                continue
            }

            if ($PSCmdlet.ShouldProcess($item.FullName, 'Remover Junction residual gerenciada ignorada pelo Antigravity')) {
                # Remove apenas o reparse point sem seguir o alvo.
                $item.Delete()
                [void]$removedJunctions.Add($item.FullName)
            }
        }
    }
}

$out = [ordered]@{
    manifestPath                 = $manifestPath
    manifestWritten              = $manifestWritten
    backupPath                   = $backupPath
    includeRepo                  = [bool]$IncludeRepo
    includeGx4aPayload           = [bool]$IncludeGx4aPayload
    removedJunctions             = @($removedJunctions)
    skippedUnmanagedJunctions    = @($skippedUnmanagedJunctions)
    skippedNotCoveredJunctions   = @($skippedNotCoveredJunctions)
    warnings                     = @($warnings)
}

if ($AsJson) {
    $out | ConvertTo-Json -Depth 6
}
else {
    Write-Output ("Manifesto: {0} (gravado={1})" -f $manifestPath, $manifestWritten)
    if (-not [string]::IsNullOrWhiteSpace($backupPath)) { Write-Output ("Backup: {0}" -f $backupPath) }
    foreach ($w in $warnings) { Write-Output ("Aviso: {0}" -f $w) }
    if ($removedJunctions.Count -gt 0) {
        Write-Output ("Junctions removidas em .gemini\\config\\skills: {0}" -f ($removedJunctions -join ', '))
    }
    if ($skippedUnmanagedJunctions.Count -gt 0) {
        Write-Output ("Junctions de terceiros preservadas: {0}" -f ($skippedUnmanagedJunctions -join ', '))
    }
    if ($skippedNotCoveredJunctions.Count -gt 0) {
        Write-Output ("Junctions preservadas sem cobertura no manifesto: {0}" -f ($skippedNotCoveredJunctions -join ', '))
    }
}
