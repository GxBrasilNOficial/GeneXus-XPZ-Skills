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
    apenas em ~/.gemini/config/skills/ (nunca em ~/.agents/skills/).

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
if ($RemoveStaleGeminiJunctions) {
    $geminiSkillsDir = Join-Path $profileRoot '.gemini\config\skills'
    if (Test-Path -LiteralPath $geminiSkillsDir -PathType Container) {
        foreach ($child in @(Get-ChildItem -LiteralPath $geminiSkillsDir -Force -ErrorAction SilentlyContinue)) {
            $item = Get-Item -LiteralPath $child.FullName -Force -ErrorAction SilentlyContinue
            if ($null -eq $item -or $item.LinkType -ne 'Junction') { continue }
            if ($PSCmdlet.ShouldProcess($item.FullName, 'Remover Junction residual ignorada pelo Antigravity')) {
                # Remove apenas o reparse point sem seguir o alvo.
                $item.Delete()
                [void]$removedJunctions.Add($item.FullName)
            }
        }
    }
}

$out = [ordered]@{
    manifestPath     = $manifestPath
    manifestWritten  = $manifestWritten
    backupPath       = $backupPath
    includeRepo      = [bool]$IncludeRepo
    includeGx4aPayload = [bool]$IncludeGx4aPayload
    removedJunctions = @($removedJunctions)
    warnings         = @($warnings)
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
}
