#requires -Version 7.4

<#
.SYNOPSIS
  Self-test de SEGURANCA: roda o check forwards_unknown_engine_param sobre TODOS os moldes
  xpz-kb-parallel-setup/examples/*.example.ps1 contra os motores REAIS do repo.

.DESCRIPTION
  Os moldes sao, por definicao, corretos: um sinal forwards_unknown_engine_param sobre eles
  e falso-positivo do extrator. Alem de "zero sinais", assevera COBERTURA EXATA (constante
  nomeada derivada do inventario de sites) para o "zero sinais" nao passar por vacuidade, e
  cobertura por molde (prova as formas reais: var intermediaria, Join-Path aninhado, splat com
  chaves condicionais, redirecionamento 2>&1, forma -Param:$v). Aplica tambem
  Get-XpzHelpSurfaceFinding sobre os moldes (recorrencia): ajuda visivel e 0 orfao no .EXAMPLE,
  com PISO de cobertura (medido: 20) contra vacuidade. Por fim, confere a paridade do molde
  Start-KbBuildAll com o motor BuildAll: superficie, repasse, codigo de saida e ajuda; e que os
  moldes de frente, pacote e colisao repassam o codigo de saida do motor.
  Sentinela final: XPZ_WRAPPER_ENGINE_PARAM_MOLDES_OK.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $PSCommandPath
. (Join-Path $scriptDir 'XpzWrapperEngineParamSupport.ps1')

$repoRoot = Split-Path -Parent $scriptDir
$examplesDir = Join-Path $repoRoot 'xpz-kb-parallel-setup\examples'
if (-not (Test-Path -LiteralPath $examplesDir -PathType Container)) {
    throw "ASSERT_FAILED: pasta de moldes nao encontrada: $examplesDir"
}

# Inventario canonico das 4 formas conhecidas (constante nomeada, derivada da tabela do
# desenho). Cada molde -> nº exato de sites de motor advanced auditados, provando cada forma.
# Outros moldes tambem delegam a motores compartilhados (cobertura agregada maior); aqui
# fixamos so as formas-prova e usamos um PISO derivado (soma destas) para anti-vacuidade,
# tolerante a novos moldes (evita numero magico fragil).
$ExpectedAuditedByMolde = [ordered]@{
    'Update-KbFromXpz.example.ps1'  = 4  # Sync (splat) + reminder (-AsJson) + inventory (-FailOnUnknownTypes 2>&1) + consulta ao indice
    'Test-KbIndexGate.example.ps1'  = 1  # Join-Path aninhado + splat por indice condicional
    'Test-KbSetupAudit.example.ps1' = 1  # explicitos com continuacao + -AsJson:$AsJson
    'Test-KbSourceSanity.example.ps1' = 1  # & $enginePath -InputPath $file
    'Start-KbBuildAll.example.ps1' = 1  # splat com chaves literais dentro de try
}
$MinExpectedAuditedSites = (@($ExpectedAuditedByMolde.Values) | Measure-Object -Sum).Sum  # = 7

$totalAudited = 0
$totalSignals = [System.Collections.Generic.List[string]]::new()
$perMolde = [ordered]@{}

foreach ($molde in (Get-ChildItem -LiteralPath $examplesDir -Filter '*.example.ps1' -File | Sort-Object Name)) {
    $finding = Get-XpzWrapperEngineParamFinding -WrapperPath $molde.FullName -EnginesRoot $scriptDir
    $totalAudited += [int]$finding.AuditedSiteCount
    $perMolde[$molde.Name] = [int]$finding.AuditedSiteCount
    foreach ($sig in $finding.Signals) {
        $totalSignals.Add(('{0}: {1}={2}' -f $molde.Name, $sig.Reason, $sig.Detail))
    }
}

# 1. Zero sinais sobre os moldes (corretos por definicao).
if ($totalSignals.Count -gt 0) {
    throw "ASSERT_FAILED: moldes nao podem gerar sinais; obtidos=$($totalSignals -join ' | ')"
}

# 2. Anti-vacuidade: cobertura agregada nunca abaixo do piso das formas-prova.
if ($totalAudited -lt $MinExpectedAuditedSites) {
    throw "ASSERT_FAILED: auditedSiteCount agregado=$totalAudited abaixo do piso $MinExpectedAuditedSites (cobertura parcial?) (perMolde=$(($perMolde.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ', '))"
}

# 3. Cobertura por molde (prova as formas reais).
foreach ($name in $ExpectedAuditedByMolde.Keys) {
    $got = if ($perMolde.Contains($name)) { [int]$perMolde[$name] } else { -1 }
    if ($got -ne [int]$ExpectedAuditedByMolde[$name]) {
        throw "ASSERT_FAILED: molde $name esperava $($ExpectedAuditedByMolde[$name]) site(s) auditado(s); obtido=$got"
    }
}

# 4. Repasse de [switch] para funcao local exige a forma com dois pontos. Com parametros
# nomeados obrigatorios, "-Switch $valor" vira argumento posicional e quebra o binding.
$updateExampleText = [System.IO.File]::ReadAllText((Join-Path $examplesDir 'Update-KbFromXpz.example.ps1'))
$expectedSwitchForm = '-AllowMaskDegraded:$AllowMaskDegraded'
$spaceSwitchForm = '-AllowMaskDegraded $AllowMaskDegraded'
if (-not $updateExampleText.Contains($expectedSwitchForm)) {
    throw "ASSERT_FAILED: Update-KbFromXpz.example.ps1 deve repassar $expectedSwitchForm"
}
if ($updateExampleText.Contains($spaceSwitchForm)) {
    throw "ASSERT_FAILED: Update-KbFromXpz.example.ps1 nao pode usar $spaceSwitchForm (binde como argumento posicional)"
}

# 4. Comment-based help dos moldes (recorrencia): todo molde com invocacao do proprio nome no
# .EXAMPLE tem ajuda visivel e 0 achado (flag orfa, .PARAMETER orfao, ajuda invisivel). Anti-vacuidade
# por PISO de cobertura (medido: 20), tolerante a novos moldes.
$helpFindings = [System.Collections.Generic.List[string]]::new()
$moldesWithExampleSelf = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($molde in (Get-ChildItem -LiteralPath $examplesDir -Filter '*.example.ps1' -File | Sort-Object Name)) {
    $base = $molde.Name -replace '\.example\.ps1$', ''
    $r = Get-XpzHelpSurfaceFinding -WrapperPath $molde.FullName -AlternateSelfLeaf @("$base.ps1")
    foreach ($x in @(@($r.Blocking) + @($r.Advisory) + @($r.EngineDiagnostics))) {
        $helpFindings.Add(('{0}: {1}' -f $molde.Name, $x.Reason))
    }
    $body = Get-XpzHelpCommentBody -Text ([System.IO.File]::ReadAllText($molde.FullName))
    if ($null -ne $body) {
        foreach ($sec in (Get-XpzHelpSections -Body $body -Keyword 'EXAMPLE')) {
            $raw = Get-XpzHelpSectionRaw -Section $sec
            if (($raw -match [regex]::Escape($molde.Name)) -or ($raw -match [regex]::Escape("$base.ps1"))) {
                [void]$moldesWithExampleSelf.Add($molde.Name)
            }
        }
    }
}
if ($helpFindings.Count -gt 0) {
    throw "ASSERT_FAILED: moldes nao podem ter achados de comment-based help; obtidos=$($helpFindings -join ' | ')"
}
if ($moldesWithExampleSelf.Count -lt 20) {
    throw "ASSERT_FAILED: cobertura de .EXAMPLE com invocacao do proprio nome=$($moldesWithExampleSelf.Count) abaixo do piso 20 (recorrencia de help seria vacua)"
}

# 5. Start-KbBuildAll: paridade com o motor. O molde expoe todo parametro publico do motor (menos o
# DontShow de self-test) mais SharedSkillsRoot, e repassa cada um por chave literal com origem propria.
function Get-ParamFacts {
    param([Parameter(Mandatory = $true)]$Parameter)

    $typeName = 'object'
    $mandatory = $false
    $dontShow = $false
    $validators = [System.Collections.Generic.List[string]]::new()
    foreach ($attribute in $Parameter.Attributes) {
        if ($attribute -is [System.Management.Automation.Language.TypeConstraintAst]) {
            $typeName = $attribute.TypeName.FullName
            continue
        }
        if ($attribute.TypeName.FullName -eq 'Parameter') {
            foreach ($named in $attribute.NamedArguments) {
                switch ($named.ArgumentName) {
                    'Mandatory' { $mandatory = $true }
                    'DontShow' { $dontShow = $true }
                    default { $validators.Add(('Parameter.{0}' -f $named.Extent.Text)) }
                }
            }
            continue
        }
        $validators.Add(($attribute.Extent.Text -replace '\s', ''))
    }
    return [pscustomobject]@{
        Name       = $Parameter.Name.VariablePath.UserPath
        Type       = $typeName
        Default    = $(if ($null -ne $Parameter.DefaultValue) { $Parameter.DefaultValue.Extent.Text } else { '' })
        Mandatory  = $mandatory
        DontShow   = $dontShow
        Validators = (@($validators | Sort-Object) -join ';')
    }
}

function Get-ScriptAst {
    param([Parameter(Mandatory = $true)][string]$Path)

    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$errors)
    if (@($errors).Count -gt 0) { throw "ASSERT_FAILED: erro de parse em $Path" }
    return $ast
}

$startMoldePath = Join-Path $examplesDir 'Start-KbBuildAll.example.ps1'
$startAst = Get-ScriptAst -Path $startMoldePath
$engineAst = Get-ScriptAst -Path (Join-Path $scriptDir 'Invoke-GeneXusKbBuildAll.ps1')
$startParams = @($startAst.ParamBlock.Parameters | ForEach-Object { Get-ParamFacts -Parameter $_ })
$publicEngineParams = @($engineAst.ParamBlock.Parameters | ForEach-Object { Get-ParamFacts -Parameter $_ } | Where-Object { -not $_.DontShow })
$startNames = @($startParams | ForEach-Object { $_.Name })

# 5a. Superficie: mesmos nomes, e os 7 parametros originais nas mesmas posicoes.
$expectedNames = @(@($publicEngineParams | ForEach-Object { $_.Name }) + 'SharedSkillsRoot' | Sort-Object)
$surfaceDiff = @(Compare-Object -ReferenceObject $expectedNames -DifferenceObject @($startNames | Sort-Object))
if ($surfaceDiff.Count -gt 0) {
    throw "ASSERT_FAILED: superficie do Start-KbBuildAll difere do motor: $(($surfaceDiff | ForEach-Object { "$($_.SideIndicator)$($_.InputObject)" }) -join ', ')"
}
$originalOrder = 'KbPath,ParallelKbRoot,WorkingDirectory,LogPath,EnvironmentName,KbMetadataPath,SharedSkillsRoot'
if ((@($startNames | Select-Object -First 7) -join ',') -cne $originalOrder) {
    throw "ASSERT_FAILED: os 7 parametros originais do Start-KbBuildAll mudaram de ordem: $(@($startNames | Select-Object -First 7) -join ',')"
}

# 5b. Tipo, default, validadores e obrigatoriedade iguais aos do motor. Excecoes de obrigatoriedade:
# ParallelKbRoot e obrigatorio so no molde; WorkingDirectory e LogPath, so no motor.
$mandatoryExceptions = @{ ParallelKbRoot = $true; WorkingDirectory = $false; LogPath = $false }
foreach ($engineParam in $publicEngineParams) {
    $startParam = @($startParams | Where-Object { $_.Name -ceq $engineParam.Name })[0]
    foreach ($field in @('Type', 'Default', 'Validators')) {
        if ($startParam.$field -cne $engineParam.$field) {
            throw "ASSERT_FAILED: Start-KbBuildAll -$($engineParam.Name): $field '$($startParam.$field)' difere do motor '$($engineParam.$field)'"
        }
    }
    $expectedMandatory = if ($mandatoryExceptions.ContainsKey($engineParam.Name)) { $mandatoryExceptions[$engineParam.Name] } else { $engineParam.Mandatory }
    if ($startParam.Mandatory -ne $expectedMandatory) {
        throw "ASSERT_FAILED: Start-KbBuildAll -$($engineParam.Name): Mandatory=$($startParam.Mandatory), esperado $expectedMandatory"
    }
}

# 5c. Repasse: chave literal com origem propria. Texto opcional sem default so entra quando preenchido;
# switch, so com IsPresent; os demais entram sempre.
$forwardForms = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
foreach ($assignment in $startAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
    $left = $assignment.Left.Extent.Text
    if ($left -ceq '$engineArgs') {
        foreach ($pair in $assignment.Right.Expression.KeyValuePairs) {
            $forwardForms.Add($pair.Item1.Extent.Text, ('sempre:{0}' -f $pair.Item2.Extent.Text))
        }
    }
    elseif ($left -cmatch "^\`$engineArgs\['(\w+)'\]$") {
        $key = $Matches[1]
        $ifAst = $assignment.Parent.Parent
        if ($ifAst -isnot [System.Management.Automation.Language.IfStatementAst] -or $ifAst.Clauses.Count -ne 1) {
            throw "ASSERT_FAILED: repasse condicional de -$key fora de um if simples no Start-KbBuildAll"
        }
        $forwardForms.Add($key, ('{0}:{1}' -f $ifAst.Clauses[0].Item1.Extent.Text, $assignment.Right.Extent.Text))
    }
    elseif ($left -clike '$engineArgs*') {
        throw "ASSERT_FAILED: escrita nao prevista em engineArgs no Start-KbBuildAll: $left"
    }
}
$alwaysResolved = @('KbPath', 'WorkingDirectory', 'LogPath', 'ParallelKbRoot')
foreach ($engineParam in $publicEngineParams) {
    $name = $engineParam.Name
    $expectedForm = "sempre:`$$name"
    if ($engineParam.Type -eq 'switch') {
        $expectedForm = "`$$name.IsPresent:`$true"
    }
    elseif ($engineParam.Type -eq 'string' -and $engineParam.Default -eq '' -and $name -notin $alwaysResolved) {
        $expectedForm = "-not [string]::IsNullOrWhiteSpace(`$$name):`$$name"
    }
    $actualForm = if ($forwardForms.ContainsKey($name)) { $forwardForms[$name] } else { '<ausente>' }
    if ($actualForm -cne $expectedForm) {
        throw "ASSERT_FAILED: Start-KbBuildAll repassa -$name como '$actualForm'; esperado '$expectedForm'"
    }
}
if ($forwardForms.Count -ne $publicEngineParams.Count) {
    throw "ASSERT_FAILED: Start-KbBuildAll repassa $($forwardForms.Count) chaves; o motor tem $($publicEngineParams.Count) parametros publicos"
}

# 5d. Codigo de saida: so valor global [int] e propagado, e o catch nao consulta LASTEXITCODE.
$propagation = @($startAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.IfStatementAst] -and $n.Clauses[0].Item2.Extent.Text -cmatch 'exit \$lastExitCodeVariable\.Value' }, $true))
if ($propagation.Count -ne 1 -or $propagation[0].Clauses[0].Item1.Extent.Text -cne '$null -ne $lastExitCodeVariable -and $lastExitCodeVariable.Value -is [int]') {
    throw 'ASSERT_FAILED: Start-KbBuildAll deve propagar somente LASTEXITCODE global do tipo [int]'
}
$catches = @($startAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CatchClauseAst] }, $true))
if ($catches.Count -ne 1 -or @($catches[0].Body.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] -and $n.VariablePath.UserPath -match 'LASTEXITCODE' }, $true)).Count -gt 0 -or
    $catches[0].Body.Statements[-1].Extent.Text -cne 'exit 1') {
    throw 'ASSERT_FAILED: o catch do Start-KbBuildAll deve terminar em exit 1 sem consultar LASTEXITCODE'
}

# 5e. Ajuda: um .PARAMETER por parametro, e .EXAMPLE so com flags declaradas e sem -Confirm*.
# Get-XpzHelpExampleSelfFlag nao extrai flags da forma "pwsh -File", por isso a leitura e feita aqui.
$startBody = Get-XpzHelpCommentBody -Text ([System.IO.File]::ReadAllText($startMoldePath))
$helpNames = @([regex]::Matches($startBody, '(?m)^\s*\.PARAMETER\s+(\w+)\s*$') | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
if (($helpNames -join ',') -cne (@($startNames | Sort-Object) -join ',')) {
    throw "ASSERT_FAILED: .PARAMETER do Start-KbBuildAll nao corresponde aos parametros: $($helpNames -join ',')"
}
$exampleFlagCount = 0
foreach ($section in (Get-XpzHelpSections -Body $startBody -Keyword 'EXAMPLE')) {
    $exampleText = Get-XpzHelpSectionRaw -Section $section
    $selfIndex = $exampleText.IndexOf('Start-KbBuildAll.ps1', [System.StringComparison]::Ordinal)
    if ($selfIndex -lt 0) { throw 'ASSERT_FAILED: .EXAMPLE do Start-KbBuildAll sem chamada do proprio wrapper' }
    foreach ($flag in [regex]::Matches($exampleText.Substring($selfIndex), '(?<=\s)-([A-Za-z]\w*)')) {
        $exampleFlagCount++
        $flagName = $flag.Groups[1].Value
        if ($flagName -cnotin $startNames) { throw "ASSERT_FAILED: .EXAMPLE do Start-KbBuildAll usa flag inexistente -$flagName" }
        if ($flagName -like 'Confirm*') { throw "ASSERT_FAILED: .EXAMPLE do Start-KbBuildAll nao pode mostrar -$flagName" }
    }
}
if ($exampleFlagCount -eq 0) { throw 'ASSERT_FAILED: nenhuma flag lida nos .EXAMPLE do Start-KbBuildAll' }

# 6. Codigo de saida: bloqueio do motor chega ao chamador; sucesso nao herda LASTEXITCODE antigo.
# Motores simulados numa base de skills temporaria; a colisao usa tambem o motor real.
$exitRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('xpz-moldes-exit-selftest-{0}' -f ([guid]::NewGuid().ToString('N')))
try {
    $stubScripts = Join-Path $exitRoot 'skills\scripts'
    $localScripts = Join-Path $exitRoot 'kb\scripts'
    $packages = Join-Path $exitRoot 'kb\PacotesGeradosParaImportacaoNaKbNoGenexus'
    foreach ($folder in @($stubScripts, $localScripts, $packages)) { [void][System.IO.Directory]::CreateDirectory($folder) }
    $round = 'Demo_11111111-1111-1111-1111-111111111111_20261227'
    [System.IO.File]::WriteAllText((Join-Path $packages "${round}_01.import_file.xml"), '<ExportFile />')
    foreach ($case in @(
        @{ Molde = 'New-KbFront'; Engine = 'New-GeneXusXpzFront'; Arguments = @('-NomeCurto', 'Demo') },
        @{ Molde = 'New-KbImportPackage'; Engine = 'New-XpzImportPackage'; Arguments = @('-FrontName', $round) },
        @{ Molde = 'Test-KbPackageCollision'; Engine = 'Test-XpzPackageCollision'; Arguments = @('-FrontPrefix', $round, '-NN', '01') }
    )) {
        $localPath = Join-Path $localScripts "$($case.Molde).ps1"
        Copy-Item -LiteralPath (Join-Path $examplesDir "$($case.Molde).example.ps1") -Destination $localPath
        $stubPath = Join-Path $stubScripts "$($case.Engine).ps1"
        foreach ($expected in @(
            @{ Code = 20; Body = 'exit 20' },
            @{ Code = 0; Body = '& "$env:ComSpec" /c exit 5; "ok"' }
        )) {
            [System.IO.File]::WriteAllText($stubPath, $expected.Body)
            $arguments = $case.Arguments
            [void](& pwsh -NoProfile -File $localPath @arguments -SharedSkillsRoot (Join-Path $exitRoot 'skills') 2>&1)
            if ($LASTEXITCODE -ne $expected.Code) {
                throw "ASSERT_FAILED: $($case.Molde) deveria sair com $($expected.Code); obtido=$LASTEXITCODE"
            }
        }
    }
    foreach ($expected in @(@{ NN = '01'; Code = 20 }, @{ NN = '02'; Code = 0 })) {
        [void](& pwsh -NoProfile -File (Join-Path $localScripts 'Test-KbPackageCollision.ps1') -FrontPrefix $round -NN $expected.NN -SharedSkillsRoot $repoRoot 2>&1)
        if ($LASTEXITCODE -ne $expected.Code) {
            throw "ASSERT_FAILED: colisao real na rodada $($expected.NN) deveria sair com $($expected.Code); obtido=$LASTEXITCODE"
        }
    }
} finally {
    if (Test-Path -LiteralPath $exitRoot) { Remove-Item -LiteralPath $exitRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Output 'XPZ_WRAPPER_ENGINE_PARAM_MOLDES_OK'
