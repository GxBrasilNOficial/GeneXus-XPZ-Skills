#requires -Version 7.4

<#
.SYNOPSIS
  Suporte (dot-source) para seis checks do inventario de wrappers locais
  (Test-XpzWrapperInventory.ps1): (1) forwards_unknown_engine_param — repasse a motor
  compartilhado advanced de parametro nao-declarado (direcao wrapper->motor); (2) diff de
  superficie wrapper-local vs molde — surface_mismatch (bloqueio) e INVENTORY_SURFACE_ADVISORY
  (aviso), ver bloco proprio no fim do arquivo (direcao wrapper->molde);
  (3) perda dirigida de tipo em ObjectList consumido pelo Copy; (4) comment-based help —
  help_example_undeclared_param (bloqueio) e INVENTORY_HELP_ADVISORY (aviso), ver bloco
  proprio no fim do arquivo (direcao wrapper->ajuda); (5) consumidor do contrato de
  cobertura de gravabilidade — direto/delegado/engine sem contrato/indisponivel; (6) import
  real sem watcher — import_real_without_watcher, documentado em Test-XpzImportRealWithoutWatcher.

.DESCRIPTION
  Este arquivo hospeda seis checks do inventario; o terceiro é o detector dirigido
  copy_objectlist_type_loss, documentado em Test-XpzCopyObjectListTypeLoss.
  Esta secao .DESCRIPTION e os LIMITES
  CONHECIDOS abaixo cobrem o check (1) forwards_unknown_engine_param (direcao wrapper->motor);
  o check (2) diff de superficie wrapper->molde (`surface_mismatch`/`INVENTORY_SURFACE_ADVISORY`,
  helpers Get-XpzScriptParamSurface/Get-XpzWrapperSurfaceFinding), o check (4) comment-based
  help (`help_example_undeclared_param`/`INVENTORY_HELP_ADVISORY`, helper Get-XpzHelpSurfaceFinding)
  e o check (5) consumidor de gravabilidade (helper Get-XpzWritabilityConsumerFinding)
  tem documentacao propria no bloco de comentario do respectivo helper.

  Check (1): verifica, por AST + Get-Command (sem executar o motor, sem KB), que todo parametro
  que um wrapper local REPASSA a um motor compartilhado ADVANCED de fato EXISTE no motor (nome
  canonico ou alias). Em motor advanced, repassar um parametro nao-declarado e erro de
  binding em runtime, invisivel ao parse/STRUCTURE_OK/GATE_OK e ao naming-contract.

  NAO e um self-test; nao emite sentinela. E dot-sourced por Test-XpzWrapperInventory.ps1.

  Discriminador de escopo (por VALOR, nao pelo nome da variavel-raiz):
    - site = `& $V ...` onde $V e atribuido (profundidade 1, mesmo escopo) de uma expressao
      `Join-Path <raiz> 'scripts\<Leaf>.ps1'` (formas literal/aninhada/multi-arg);
    - o discriminador opera no LITERAL 'scripts' da expressao Join-Path (AST), nao no caminho
      resolvido: `Join-Path $PSScriptRoot 'Rebuild.ps1'` resolve para .../scripts/Rebuild.ps1
      mas NAO tem o literal 'scripts' -> irmao local, fora de escopo;
    - leaf existente na pasta de motores do auditor (EnginesRoot) -> motor compartilhado;
    - leaf inexistente sob expressao com literal 'scripts' -> shared_engine_unresolved
      (sinal de desvio-de-wrapper; coerente com 8.a.ii do xpz-kb-parallel-setup);
    - alvo nao-resoluvel a uma expressao Join-Path literal (raiz dinamica, reatribuicao,
      multi-hop) -> pular o site (conservador; ver LIMITES).

  Deteccao advanced (sem executar): advanced sse os CommonParameters foram INJETADOS pelo
  runtime, i.e. presentes em Get-Command.Parameters mas AUSENTES do param() block declarado
  no AST do motor. Um SIMPLE que declare $Verbose literalmente nao e confundido com advanced.

  Comparacao de nomes: OrdinalIgnoreCase em todo o pipeline (binding e case-insensitive).

  LIMITES CONHECIDOS (pular o site + follow-up no 999-ideias-pendentes.md), nao auditados:
    - reatribuicao da variavel-raiz/intermediaria por expressao nao-rastreavel, multi-hop,
      basename composto por variavel, raiz totalmente dinamica;
    - invocacao direta sem variavel, Invoke-Expression, dot-source, pipeline, repasse
      posicional;
    - colisao de nome via `Join-Path $repoRoot 'scripts\<X>.ps1'` apontando para arquivo
      LOCAL cujo leaf coincide com motor canonico (fora do padrao dos moldes).
#>

Set-StrictMode -Version Latest

function Test-XpzCopyObjectListTypeLoss {
    <#
      Detector dirigido do fluxo legado ObjectList -> extração Matches -> ObjectNames
      numa chamada efetiva ao Copy. Prova somente a regex/captura canônica do
      molde legado; outra regex, mesmo contendo dois-pontos, não prova perda.
      Usa o resolvedor AST de motor deste helper.
      Não prova conformidade: fluxo multi-hop, reatribuições, funções auxiliares,
      extrações por outro algoritmo e chaves dinâmicas ficam fora desta prova.
    #>
    param([string]$WrapperPath)
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($WrapperPath, [ref]$null, [ref]$errors)
    if ($errors.Count -gt 0) { return $false }
    $assigns = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true))
    $stripped = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($a in $assigns) {
        if ($a.Left -isnot [System.Management.Automation.Language.VariableExpressionAst]) { continue }
        if (@($assigns | Where-Object {
            $_.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $_.Left.VariablePath.UserPath -ieq $a.Left.VariablePath.UserPath
        }).Count -ne 1) { continue }
        $vars = @($a.Right.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true))
        $extract = @($a.Right.FindAll({
            param($n)
            # Matches dentro de string reconstruída não prova remoção do tipo.
            $ancestor = $n.Parent
            while ($null -ne $ancestor -and $ancestor -ne $a.Right) {
                if ($ancestor -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) { return $false }
                $ancestor = $ancestor.Parent
            }
            $n -is [System.Management.Automation.Language.IndexExpressionAst] -and
            $n.Target -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $n.Target.VariablePath.UserPath -ieq 'Matches' -and
            $n.Index -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
            $n.Index.Value -ieq 'name' -and
            $n.Parent -is [System.Management.Automation.Language.CommandExpressionAst]
        }, $true))
        $typedMatch = @($a.Right.FindAll({
            param($n)
            $n -is [System.Management.Automation.Language.BinaryExpressionAst] -and
            $n.Operator -eq 'Imatch' -and
            $n.Right -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
            $n.Right.Value -ceq '^[^:]+:(?<name>.+)$'
        }, $true))
        if (@($vars | Where-Object { $_.VariablePath.UserPath -ieq 'ObjectList' }).Count -gt 0 -and $extract.Count -gt 0 -and $typedMatch.Count -gt 0) {
            [void]$stripped.Add($a.Left.VariablePath.UserPath)
        }
    }
    if ($stripped.Count -eq 0) { return $false }
    $calls = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq 'Ampersand' }, $true))
    foreach ($call in $calls) {
        $target = Resolve-XpzEngineTarget -TargetAst $call.CommandElements[0] -RootAst $ast
        if ($target.Kind -ne 'shared' -or $target.Leaf -ine 'Copy-GeneXusAcervoToFront.ps1') { continue }
        $elements = @($call.CommandElements)
        for ($i = 1; $i -lt $elements.Count; $i++) {
            $el = $elements[$i]
            if ($el -is [System.Management.Automation.Language.CommandParameterAst] -and $el.ParameterName -ieq 'ObjectNames' -and $i + 1 -lt $elements.Count) {
                $value = $elements[$i + 1]
                if ($value -is [System.Management.Automation.Language.VariableExpressionAst] -and $stripped.Contains($value.VariablePath.UserPath)) { return $true }
            }
            if ($el -isnot [System.Management.Automation.Language.VariableExpressionAst] -or -not $el.Splatted) { continue }
            $splat = $el.VariablePath.UserPath
            if (Test-XpzSplatVarMutated -SplatVarName $splat -RootAst $ast) { continue }
            # Reatribuição da chave/hashtable não prova qual ramo foi consumido.
            $nameWrites = @($assigns | Where-Object {
                $_.Extent.EndOffset -lt $call.Extent.StartOffset -and
                ($_.Left -is [System.Management.Automation.Language.MemberExpressionAst] -or
                    $_.Left -is [System.Management.Automation.Language.IndexExpressionAst]) -and
                $_.Left.Extent.Text -match ('^\$' + [regex]::Escape($splat) + '(\.ObjectNames|\[[''"]ObjectNames[''"]\])$')
            })
            # Excecao dirigida ao molde legado real: uma escrita anterior que so repassa o
            # parametro literal ($splat.ObjectNames = $ObjectNames) nao remove tipo e e sobrescrita
            # pela escrita seguinte que acrescenta os nomes extraidos. So vale quando todos os
            # repasses literais vem ANTES da escrita restante; repasse depois dela pode limpar o valor.
            $passThroughWrites = @($nameWrites | Where-Object { $_.Right.Extent.Text.Trim() -ieq '$ObjectNames' })
            $otherWrites = @($nameWrites | Where-Object { $_.Right.Extent.Text.Trim() -ine '$ObjectNames' })
            if ($otherWrites.Count -gt 1) { continue }
            if ($otherWrites.Count -eq 1 -and @($passThroughWrites | Where-Object { $_.Extent.StartOffset -gt $otherWrites[0].Extent.StartOffset }).Count -gt 0) { continue }
            foreach ($a in $assigns) {
                if ($a.Extent.EndOffset -gt $call.Extent.StartOffset) { continue }
                $left = $a.Left
                $isNames = $false
                if ($left -is [System.Management.Automation.Language.MemberExpressionAst] -and $left.Expression -is [System.Management.Automation.Language.VariableExpressionAst]) {
                    $isNames = $left.Expression.VariablePath.UserPath -ieq $splat -and $left.Member -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $left.Member.Value -ieq 'ObjectNames'
                } elseif ($left -is [System.Management.Automation.Language.IndexExpressionAst] -and $left.Target -is [System.Management.Automation.Language.VariableExpressionAst]) {
                    $isNames = $left.Target.VariablePath.UserPath -ieq $splat -and $left.Index -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $left.Index.Value -ieq 'ObjectNames'
                }
                if ($isNames) {
                    $refs = @($a.Right.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true))
                    if (@($refs | Where-Object { $stripped.Contains($_.VariablePath.UserPath) }).Count -gt 0) { return $true }
                }
                if ($left -is [System.Management.Automation.Language.VariableExpressionAst] -and $left.VariablePath.UserPath -ieq $splat) {
                    foreach ($table in @($a.Right.FindAll({ param($n) $n -is [System.Management.Automation.Language.HashtableAst] }, $true))) {
                        foreach ($pair in $table.KeyValuePairs) {
                            if ($pair.Item1 -isnot [System.Management.Automation.Language.StringConstantExpressionAst] -or $pair.Item1.Value -ine 'ObjectNames') { continue }
                            $refs = @($pair.Item2.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true))
                            if (@($refs | Where-Object { $stripped.Contains($_.VariablePath.UserPath) }).Count -gt 0) { return $true }
                        }
                    }
                }
            }
        }
    }
    return $false
}

# CommonParameters que so coexistem em funcoes/scripts ADVANCED (injetados pelo runtime).
# Subconjunto estavel entre versoes do PowerShell 7.x usado como discriminador.
$script:XpzEngineParamCommonMarkers = @('Verbose', 'Debug', 'ErrorAction', 'WarningAction', 'OutBuffer')

function Get-XpzAstJoinPathLeaf {
    <#
      Recebe um Ast de expressao (lado direito de uma atribuicao ou o alvo do &).
      Se for (ou contiver) uma chamada Join-Path com um segmento literal 'scripts' e um
      leaf literal '<algo>.ps1', devolve [pscustomobject]@{ HasScriptsSegment; Leaf }.
      Caso nao seja Join-Path resoluvel a literais, devolve $null (alvo nao-resoluvel).
    #>
    param([System.Management.Automation.Language.Ast]$Ast)

    if ($null -eq $Ast) { return $null }

    # Desembrulhar Pipeline/CommandExpression ate o CommandAst do Join-Path, ou ParenExpression.
    $node = $Ast
    while ($true) {
        if ($node -is [System.Management.Automation.Language.PipelineAst]) {
            if (@($node.PipelineElements).Count -ne 1) { return $null }
            $node = $node.PipelineElements[0]; continue
        }
        if ($node -is [System.Management.Automation.Language.CommandExpressionAst]) { $node = $node.Expression; continue }
        if ($node -is [System.Management.Automation.Language.ParenExpressionAst]) { $node = $node.Pipeline; continue }
        break
    }

    if (-not ($node -is [System.Management.Automation.Language.CommandAst])) { return $null }

    $elements = @($node.CommandElements)
    if ($elements.Count -lt 1) { return $null }
    $cmdName = $elements[0]
    if (-not ($cmdName -is [System.Management.Automation.Language.StringConstantExpressionAst])) { return $null }
    if ($cmdName.Value -ine 'Join-Path') { return $null }

    # Coletar literais string desta chamada + de Join-Path aninhados nos argumentos.
    $literals = [System.Collections.Generic.List[string]]::new()
    $rootVariable = $null
    for ($ei = 1; $ei -lt $elements.Count; $ei++) {
        $el = $elements[$ei]
        if ($el -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
            $literals.Add([string]$el.Value)
        } elseif ($el -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) {
            # string interpolada (ex.: "scripts\$leaf") -> nao-resoluvel a literal seguro
            return $null
        } elseif ($el -is [System.Management.Automation.Language.VariableExpressionAst]) {
            # A primeira variavel de topo e a raiz candidata. O discriminador de escopo
            # continua sendo forma+leaf; a raiz so e usada pelo check de consumidor.
            if (-not $rootVariable) { $rootVariable = $el.VariablePath.UserPath }
        } elseif ($el -is [System.Management.Automation.Language.ParenExpressionAst] -or
                  $el -is [System.Management.Automation.Language.CommandExpressionAst] -or
                  $el -is [System.Management.Automation.Language.PipelineAst]) {
            $nested = Get-XpzAstJoinPathLeaf -Ast $el
            if ($null -ne $nested) {
                if (-not $rootVariable -and $nested.RootVariable) { $rootVariable = $nested.RootVariable }
                if ($nested.HasScriptsSegment) {
                    return [pscustomobject]@{
                        HasScriptsSegment = $true
                        Leaf = $nested.Leaf
                        RootVariable = $rootVariable
                    }
                }
                # aninhado resolveu mas sem 'scripts' -> agrega seus segmentos via leaf
                if ($nested.Leaf) { $literals.Add([string]$nested.Leaf) }
            }
        }
        # VariableExpressionAst (a raiz) e ignorado de proposito: o discriminador e por forma+leaf.
    }

    if ($literals.Count -eq 0) { return $null }

    # Quebrar cada literal em segmentos por \ ou /.
    $segments = [System.Collections.Generic.List[string]]::new()
    foreach ($lit in $literals) {
        foreach ($seg in @($lit -split '[\\/]+')) {
            if (-not [string]::IsNullOrWhiteSpace($seg)) { $segments.Add($seg) }
        }
    }

    $hasScripts = $false
    foreach ($seg in $segments) { if ($seg -ieq 'scripts') { $hasScripts = $true; break } }

    $leaf = $null
    for ($i = $segments.Count - 1; $i -ge 0; $i--) {
        if ($segments[$i] -imatch '\.ps1$') { $leaf = $segments[$i]; break }
    }

    if ($null -eq $leaf) { return $null }
    return [pscustomobject]@{ HasScriptsSegment = $hasScripts; Leaf = $leaf; RootVariable = $rootVariable }
}

function Resolve-XpzEngineTarget {
    <#
      Resolve o alvo de um `& <target> ...` a um leaf de motor (profundidade 1, mesmo
      ScriptBlock raiz). Devolve [pscustomobject]@{ Kind; Leaf } onde Kind e:
        'shared'      -> Join-Path com literal 'scripts' + leaf (auditar; checar existencia)
        'local'       -> Join-Path sem literal 'scripts' (irmao local; fora de escopo)
        'unresolved'  -> nao-resoluvel a literal (pular)
    #>
    param(
        [System.Management.Automation.Language.Ast]$TargetAst,
        [System.Management.Automation.Language.Ast]$RootAst
    )

    # Caso 1: alvo e a propria expressao Join-Path (ex.: & (Join-Path ...) -P) — defensivo.
    $direct = Get-XpzAstJoinPathLeaf -Ast $TargetAst
    if ($null -ne $direct) {
        if ($direct.HasScriptsSegment) {
            return [pscustomobject]@{ Kind = 'shared'; Leaf = $direct.Leaf; RootVariable = $direct.RootVariable }
        }
        return [pscustomobject]@{ Kind = 'local'; Leaf = $direct.Leaf; RootVariable = $direct.RootVariable }
    }

    # Caso 2: alvo e uma variavel -> resolver a UNICA atribuicao literal no escopo.
    if (-not ($TargetAst -is [System.Management.Automation.Language.VariableExpressionAst])) {
        return [pscustomobject]@{ Kind = 'unresolved'; Leaf = $null; RootVariable = $null }
    }
    $varName = $TargetAst.VariablePath.UserPath

    $assignments = @($RootAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Left.VariablePath.UserPath -ieq $varName
            }, $true))

    if ($assignments.Count -ne 1) {
        # nenhuma, ou multiplas (reatribuicao) -> nao-rastreavel
        return [pscustomobject]@{ Kind = 'unresolved'; Leaf = $null; RootVariable = $null }
    }

    $resolved = Get-XpzAstJoinPathLeaf -Ast $assignments[0].Right
    if ($null -eq $resolved) { return [pscustomobject]@{ Kind = 'unresolved'; Leaf = $null; RootVariable = $null } }
    if ($resolved.HasScriptsSegment) {
        return [pscustomobject]@{ Kind = 'shared'; Leaf = $resolved.Leaf; RootVariable = $resolved.RootVariable }
    }
    return [pscustomobject]@{ Kind = 'local'; Leaf = $resolved.Leaf; RootVariable = $resolved.RootVariable }
}

function Get-XpzForwardedParamName {
    <#
      Extrai os NOMES de parametros repassados num site `& <target> <elements...>`.
      Explicitos via CommandParameterAst; splat via resolucao das chaves literais da
      variavel splatada. Redirecionamentos nao sao CommandElement -> ignorados.
    #>
    param(
        [System.Management.Automation.Language.CommandAst]$CommandAst,
        [System.Management.Automation.Language.Ast]$RootAst
    )

    $names = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $elements = @($CommandAst.CommandElements)
    # elemento 0 e o alvo (& $V); demais sao parametros/argumentos.
    for ($i = 1; $i -lt $elements.Count; $i++) {
        $el = $elements[$i]
        if ($el -is [System.Management.Automation.Language.CommandParameterAst]) {
            [void]$names.Add([string]$el.ParameterName)
        } elseif ($el -is [System.Management.Automation.Language.VariableExpressionAst] -and $el.Splatted) {
            foreach ($k in (Get-XpzSplatLiteralKey -SplatVarName $el.VariablePath.UserPath -RootAst $RootAst)) {
                [void]$names.Add($k)
            }
        }
    }
    return @($names)
}

function Get-XpzSplatLiteralKey {
    <#
      Coleta as chaves literais de uma hashtable de splat (@var):
        - HashtableAst literal atribuido a $var;
        - membro  $var.Chave = ...
        - indice  $var['Chave'] = ...
        - metodo  $var.Add('Chave', ...)
      Chave nao-literal (dinamica) -> ignorada. Se $var sofrer mutacao por .Remove/.Clear
      ou reatribuicao por expressao nao-rastreavel, o chamador ja tera pulado o site; aqui
      apenas coletamos o que e literal.
    #>
    param([string]$SplatVarName, [System.Management.Automation.Language.Ast]$RootAst)

    $keys = [System.Collections.Generic.List[string]]::new()

    # (a) HashtableAst literal atribuido diretamente a $var.
    $assigns = @($RootAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Left.VariablePath.UserPath -ieq $SplatVarName
            }, $true))
    foreach ($a in $assigns) {
        $right = $a.Right
        if ($right -is [System.Management.Automation.Language.CommandExpressionAst]) { $right = $right.Expression }
        if ($right -is [System.Management.Automation.Language.HashtableAst]) {
            foreach ($pair in $right.KeyValuePairs) {
                $keyAst = $pair.Item1
                if ($keyAst -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
                    $keys.Add([string]$keyAst.Value)
                }
            }
        }
    }

    # (b) membro/indice: $var.Chave = ... ou $var['Chave'] = ...
    $memberAssigns = @($RootAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst]
            }, $true))
    foreach ($a in $memberAssigns) {
        $left = $a.Left
        if ($left -is [System.Management.Automation.Language.MemberExpressionAst] -and
            $left.Expression -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $left.Expression.VariablePath.UserPath -ieq $SplatVarName -and
            $left.Member -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
            $keys.Add([string]$left.Member.Value)
        } elseif ($left -is [System.Management.Automation.Language.IndexExpressionAst] -and
            $left.Target -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $left.Target.VariablePath.UserPath -ieq $SplatVarName -and
            $left.Index -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
            $keys.Add([string]$left.Index.Value)
        }
    }

    # (c) metodo .Add('Chave', ...)
    $invokes = @($RootAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and
                $n.Expression -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Expression.VariablePath.UserPath -ieq $SplatVarName -and
                $n.Member -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                $n.Member.Value -ieq 'Add'
            }, $true))
    foreach ($inv in $invokes) {
        $argList = @($inv.Arguments)
        if ($argList.Count -ge 1 -and $argList[0] -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
            $keys.Add([string]$argList[0].Value)
        }
    }

    return @($keys)
}

function Test-XpzSplatVarMutated {
    <# True se a variavel de splat sofre .Remove/.Clear ou foi reatribuida >1 vez (nao-rastreavel). #>
    param([string]$SplatVarName, [System.Management.Automation.Language.Ast]$RootAst)

    $mutators = @($RootAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and
                $n.Expression -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Expression.VariablePath.UserPath -ieq $SplatVarName -and
                $n.Member -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                ($n.Member.Value -ieq 'Remove' -or $n.Member.Value -ieq 'Clear')
            }, $true))
    return $mutators.Count -gt 0
}

function Get-XpzEngineAcceptedParam {
    <#
      Resolve o conjunto de parametros aceitos por um motor ADVANCED, ou um diagnostico.
      Devolve [pscustomobject]@{ Status; Accepted } onde Status e:
        'advanced'   -> Accepted = HashSet (OrdinalIgnoreCase) de nomes + aliases aceitos
        'simple'     -> motor nao-advanced (binder permissivo); nao auditavel
        'unparseable'-> parse-error/Get-Command falhou/Parameters nulo
        'dynamic'    -> motor declara DynamicParam (nao enxergavel estaticamente)
    #>
    param([string]$EngineFullPath)

    # Parse primario (fonte de unparseable).
    $perrs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($EngineFullPath, [ref]$null, [ref]$perrs)
    if ($null -ne $perrs -and @($perrs).Count -gt 0) {
        return [pscustomobject]@{ Status = 'unparseable'; Accepted = $null }
    }

    $cmd = $null
    try { $cmd = Get-Command -Name $EngineFullPath -ErrorAction Stop } catch {
        return [pscustomobject]@{ Status = 'unparseable'; Accepted = $null }
    }
    if ($null -eq $cmd -or $null -eq $cmd.Parameters) {
        return [pscustomobject]@{ Status = 'unparseable'; Accepted = $null }
    }

    # Guard DynamicParam (nao aparece estaticamente em Get-Command).
    $body = [System.IO.File]::ReadAllText($EngineFullPath)
    if ($body -imatch '(?m)^\s*dynamicparam\b') {
        return [pscustomobject]@{ Status = 'dynamic'; Accepted = $null }
    }

    $surface = @($cmd.Parameters.Keys)

    # Nomes declarados no param() block do AST (TrimStart '$').
    $declared = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $engineAst = [System.Management.Automation.Language.Parser]::ParseFile($EngineFullPath, [ref]$null, [ref]$null)
    $paramBlocks = @($engineAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.ParamBlockAst]
            }, $true))
    foreach ($pb in $paramBlocks) {
        foreach ($p in $pb.Parameters) {
            [void]$declared.Add(([string]$p.Name.VariablePath.UserPath))
        }
    }

    # injetados = surface - declarados.
    $injected = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($s in $surface) { if (-not $declared.Contains([string]$s)) { [void]$injected.Add([string]$s) } }

    $isAdvanced = $true
    foreach ($marker in $script:XpzEngineParamCommonMarkers) {
        if (-not $injected.Contains($marker)) { $isAdvanced = $false; break }
    }
    if (-not $isAdvanced) { return [pscustomobject]@{ Status = 'simple'; Accepted = $null } }

    $accepted = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($s in $surface) { [void]$accepted.Add([string]$s) }
    foreach ($pname in $cmd.Parameters.Keys) {
        foreach ($alias in @($cmd.Parameters[$pname].Aliases)) { [void]$accepted.Add([string]$alias) }
    }
    return [pscustomobject]@{ Status = 'advanced'; Accepted = $accepted }
}

function Get-XpzScriptPathLeaf {
    <#
      Leaf `.ps1` de um alvo de chamada: Join-Path (com ou sem segmento 'scripts'), string
      literal, string interpolada cujo final e literal, ou variavel com UMA atribuicao
      resolvivel. Devolve $null quando nao resolvivel.
    #>
    param(
        [System.Management.Automation.Language.Ast]$TargetAst,
        [System.Management.Automation.Language.Ast]$RootAst
    )

    $node = $TargetAst
    if ($node -is [System.Management.Automation.Language.VariableExpressionAst]) {
        $varName = $node.VariablePath.UserPath
        $assignments = @($RootAst.FindAll({
                    param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                    $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                    $n.Left.VariablePath.UserPath -ieq $varName
                }, $true))
        if ($assignments.Count -ne 1) { return $null }
        $node = $assignments[0].Right
    }

    $joined = Get-XpzAstJoinPathLeaf -Ast $node
    if ($null -ne $joined) { return [string]$joined.Leaf }

    if ($node -is [System.Management.Automation.Language.CommandExpressionAst]) { $node = $node.Expression }
    if ($node -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
        $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) {
        $segment = @(([string]$node.Value) -split '[\\/]+')[-1]
        if ($segment -imatch '^[^$]+\.ps1$') { return $segment }
    }
    return $null
}

function Get-XpzEnclosingAst {
    <# Ancestral mais proximo de um dos tipos informados, ou $null. #>
    param([System.Management.Automation.Language.Ast]$Ast, [type[]]$Type)

    $node = $Ast.Parent
    while ($null -ne $node) {
        foreach ($candidate in $Type) { if ($node -is $candidate) { return $node } }
        $node = $node.Parent
    }
    return $null
}

function Test-XpzAstUnconditionalBefore {
    <#
      True quando $EventAst e instrucao propria, esta antes de $SiteAst no texto e o bloco que o
      contem tambem contem $SiteAst (fora de if/laco/try/switch alheio e de expressao maior,
      como `$a && (...)`). Pressupoe os dois no mesmo ScriptBlock.
    #>
    param([System.Management.Automation.Language.Ast]$EventAst, [System.Management.Automation.Language.Ast]$SiteAst)

    if ($EventAst.Extent.StartOffset -ge $SiteAst.Extent.StartOffset) { return $false }
    $block = $EventAst.Parent
    while ($block -is [System.Management.Automation.Language.CommandExpressionAst] -or $block -is [System.Management.Automation.Language.PipelineAst]) { $block = $block.Parent }
    if ($block -isnot [System.Management.Automation.Language.StatementBlockAst] -and $block -isnot [System.Management.Automation.Language.NamedBlockAst]) { return $false }
    return $block.Extent.StartOffset -le $SiteAst.Extent.StartOffset -and $block.Extent.EndOffset -ge $SiteAst.Extent.EndOffset
}

function Get-XpzArgumentState {
    <#
      Estado de um valor de argumento: 'absent' ($false, $null ou texto vazio literais),
      'present' ($true ou texto literal nao vazio) ou 'unknown' (qualquer outra expressao).
      Variavel comum e sempre 'unknown': nao ha rastreamento de variavel solta.
    #>
    param([System.Management.Automation.Language.Ast]$ValueAst)

    $node = $ValueAst
    if ($node -is [System.Management.Automation.Language.PipelineAst] -and @($node.PipelineElements).Count -eq 1) { $node = $node.PipelineElements[0] }
    if ($node -is [System.Management.Automation.Language.CommandExpressionAst]) { $node = $node.Expression }
    if ($node -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
        if ([string]::IsNullOrWhiteSpace([string]$node.Value)) { return 'absent' }
        return 'present'
    }
    if ($node -is [System.Management.Automation.Language.VariableExpressionAst]) {
        if ($node.VariablePath.UserPath -in @('false', 'null')) { return 'absent' }
        if ($node.VariablePath.UserPath -ieq 'true') { return 'present' }
    }
    return 'unknown'
}

function Get-XpzSplatState {
    <#
      Estado das chaves de uma hashtable de splat no ponto da chamada $SiteAst: aplica, em
      ordem, as escritas anteriores a ela. Devolve um dicionario chave -> present/absent/unknown
      (chave fora dele = ausente), ou $null quando a variavel nao e rastreavel: parametro,
      copia, repasse a comando, .Remove/.Clear, chave dinamica, uso em outro ScriptBlock, ou
      dot-source, Invoke-Expression e comando que cite o nome dela antes da chamada.
    #>
    param(
        [string]$SplatVarName,
        [System.Management.Automation.Language.Ast]$RootAst,
        [System.Management.Automation.Language.Ast]$SiteAst
    )

    $scopePrefix = '^(?i)(script|global|local|private):'
    $plainName = $SplatVarName -replace $scopePrefix, ''
    $scriptBlockType = @([System.Management.Automation.Language.ScriptBlockAst])
    $scope = Get-XpzEnclosingAst -Ast $SiteAst -Type $scriptBlockType
    $siteStart = $SiteAst.Extent.StartOffset
    $state = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $initializedAt = -1

    $uses = @($RootAst.FindAll({
                param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] -and
                ($n.VariablePath.UserPath -replace $scopePrefix, '') -ieq $plainName
            }, $true) | Sort-Object { $_.Extent.StartOffset })
    foreach ($use in $uses) {
        if ((Get-XpzEnclosingAst -Ast $use -Type $scriptBlockType) -ne $scope) { return $null }
        if ($use.Extent.StartOffset -ge $siteStart -or $use.Splatted) { continue }

        $target = $use
        if ($target.Parent -is [System.Management.Automation.Language.ConvertExpressionAst] -and
            $target.Parent.Parent -is [System.Management.Automation.Language.AssignmentStatementAst] -and
            $target.Parent.Parent.Left -eq $target.Parent) { $target = $target.Parent }
        $parent = $target.Parent

        # Pares (chave, valor) escritos por este uso; $compound = operador que nao substitui (+=, ??=).
        $writes = [System.Collections.Generic.List[object]]::new()
        $compound = $false
        if ($parent -is [System.Management.Automation.Language.AssignmentStatementAst] -and $parent.Left -eq $target) {
            $statement = $parent
            $right = $parent.Right
            if ($right -is [System.Management.Automation.Language.CommandExpressionAst]) { $right = $right.Expression }
            if ($right -is [System.Management.Automation.Language.ConvertExpressionAst]) { $right = $right.Child }
            if ($right -isnot [System.Management.Automation.Language.HashtableAst]) { return $null }
            if ($parent.Operator -eq [System.Management.Automation.Language.TokenKind]::Equals) {
                if (-not (Test-XpzAstUnconditionalBefore -EventAst $statement -SiteAst $SiteAst)) { return $null }
                $state.Clear()
                $initializedAt = $statement.Extent.StartOffset
            } elseif ($parent.Operator -ne [System.Management.Automation.Language.TokenKind]::PlusEquals) {
                return $null
            }
            foreach ($pair in $right.KeyValuePairs) { $writes.Add(@($pair.Item1, $pair.Item2)) }
        } elseif ($parent -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $parent.Expression -eq $use) {
            $statement = $parent
            $member = if ($parent.Member -is [System.Management.Automation.Language.StringConstantExpressionAst]) { [string]$parent.Member.Value } else { '' }
            if ($member -in @('ContainsKey', 'Contains')) { continue }
            $argList = @($parent.Arguments)
            if ($member -ine 'Add' -or $argList.Count -ne 2) { return $null }
            $writes.Add(@($argList[0], $argList[1]))
        } elseif (($parent -is [System.Management.Automation.Language.MemberExpressionAst] -and $parent.Expression -eq $use) -or
            ($parent -is [System.Management.Automation.Language.IndexExpressionAst] -and $parent.Target -eq $use)) {
            # Leitura de membro/indice nao altera o estado.
            if ($parent.Parent -isnot [System.Management.Automation.Language.AssignmentStatementAst] -or $parent.Parent.Left -ne $parent) { continue }
            $statement = $parent.Parent
            $compound = $statement.Operator -ne [System.Management.Automation.Language.TokenKind]::Equals
            $keyAst = if ($parent -is [System.Management.Automation.Language.MemberExpressionAst]) { $parent.Member } else { $parent.Index }
            $writes.Add(@($keyAst, $statement.Right))
        } else {
            return $null
        }

        $unconditional = Test-XpzAstUnconditionalBefore -EventAst $statement -SiteAst $SiteAst
        foreach ($write in $writes) {
            if ($write[0] -isnot [System.Management.Automation.Language.StringConstantExpressionAst]) { return $null }
            $key = [string]$write[0].Value
            $newState = Get-XpzArgumentState -ValueAst $write[1]
            $oldState = if ($state.ContainsKey($key)) { $state[$key] } else { 'absent' }
            if ($compound) {
                if ($newState -ne 'absent') { $state[$key] = 'unknown' }
            } elseif ($unconditional -or $newState -eq $oldState) {
                $state[$key] = $newState
            } else {
                $state[$key] = 'unknown'
            }
        }
    }
    if ($initializedAt -lt 0) { return $null }

    # Comandos que podem trocar a variavel sem escreve-la como expressao.
    foreach ($command in @($RootAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))) {
        if ($command.Extent.StartOffset -le $initializedAt -or $command.Extent.StartOffset -ge $siteStart) { continue }
        if ($command.InvocationOperator -eq [System.Management.Automation.Language.TokenKind]::Dot) { return $null }
        if ([string]$command.GetCommandName() -in @('Invoke-Expression', 'iex')) { return $null }
        foreach ($element in $command.CommandElements) {
            $text = if ($element -is [System.Management.Automation.Language.CommandParameterAst]) { $element.Argument } else { $element }
            if ($text -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                (([string]$text.Value).TrimStart('+') -replace $scopePrefix, '') -ieq $plainName) { return $null }
        }
    }
    return , $state
}

function Test-XpzImportRealWithoutWatcher {
    <#
      True quando ao menos uma chamada direta a Invoke-GeneXusXpzImport.ps1 (`& alvo`, `. alvo`,
      caminho literal ou `pwsh -File alvo`) comprovadamente nao pode ter par completo:
      StartWatcher + MonitorLogPath, ou AllowWithoutWatcher + WithoutWatcherReason (este so se
      StartWatcher nao estiver certamente ligado, pois ele tem precedencia no motor).

      Politica: aviso antecipado, sem falso positivo. Cada parametro fica presente, ausente ou
      desconhecido, e desconhecido nunca acusa. Chamada incompleta que escape em construcao
      dinamica e limite aceito; o gate do motor (exit 46) e a autoridade em runtime. Nao
      acrescentar aqui rastreamento de variavel solta nem outra analise de fluxo.
    #>
    param([Parameter(Mandatory)][string]$WrapperPath)

    $engineLeaf = 'Invoke-GeneXusXpzImport.ps1'
    $watchedNames = @('StartWatcher', 'MonitorLogPath', 'AllowWithoutWatcher', 'WithoutWatcherReason')
    $ignoreCase = [System.StringComparison]::OrdinalIgnoreCase
    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($WrapperPath, [ref]$null, [ref]$parseErrors)
    if ($null -eq $ast) { return $false }

    foreach ($site in @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))) {
        $elements = @($site.CommandElements)
        $targetIndex = -1
        $isPwshFile = $false
        if ([string]$site.GetCommandName() -imatch '(^|[\\/])(pwsh|powershell)(\.exe)?$') {
            for ($i = 1; $i -lt $elements.Count - 1; $i++) {
                if ($elements[$i] -is [System.Management.Automation.Language.CommandParameterAst] -and
                    $elements[$i].ParameterName -in @('File', 'f')) { $targetIndex = $i + 1; $isPwshFile = $true; break }
            }
        } elseif ($elements.Count -gt 0) {
            $targetIndex = 0
        }
        if ($targetIndex -lt 0) { continue }
        if ((Get-XpzScriptPathLeaf -TargetAst $elements[$targetIndex] -RootAst $ast) -ine $engineLeaf) { continue }

        $callState = @{}
        foreach ($name in $watchedNames) { $callState[$name] = 'absent' }
        $explicitState = @{}
        $traceable = $true
        for ($i = $targetIndex + 1; $i -lt $elements.Count; $i++) {
            $element = $elements[$i]
            $targetState = $callState
            $given = [System.Collections.Generic.List[object]]::new()
            if ($element -is [System.Management.Automation.Language.CommandParameterAst]) {
                $parameterName = [string]$element.ParameterName
                $valueAst = $element.Argument
                if ($null -eq $valueAst -and $i + 1 -lt $elements.Count) {
                    $next = $elements[$i + 1]
                    $nextIsValue = $next -isnot [System.Management.Automation.Language.CommandParameterAst] -and
                        -not ($next -is [System.Management.Automation.Language.VariableExpressionAst] -and $next.Splatted)
                    # Switch so recebe valor por -Nome:valor; os demais consomem o proximo elemento.
                    if ($nextIsValue -and -not 'StartWatcher'.StartsWith($parameterName, $ignoreCase) -and
                        -not 'AllowWithoutWatcher'.StartsWith($parameterName, $ignoreCase)) {
                        $valueAst = $next
                        $i++
                    }
                }
                $takesValue = 'MonitorLogPath'.StartsWith($parameterName, $ignoreCase) -or 'WithoutWatcherReason'.StartsWith($parameterName, $ignoreCase)
                # Parametro de valor sem valor na linha falha no binding: equivale a ausente.
                $newState = if ($null -ne $valueAst) { Get-XpzArgumentState -ValueAst $valueAst } elseif ($takesValue) { 'absent' } else { 'present' }
                $given.Add(@($parameterName, $newState))
                $targetState = $explicitState
            } elseif ($element -is [System.Management.Automation.Language.VariableExpressionAst] -and $element.Splatted) {
                $splatState = Get-XpzSplatState -SplatVarName $element.VariablePath.UserPath -RootAst $ast -SiteAst $site
                if ($null -eq $splatState) { $traceable = $false; break }
                foreach ($key in $splatState.Keys) { $given.Add(@($key, $splatState[$key])) }
            } elseif ($isPwshFile -and
                ($element -isnot [System.Management.Automation.Language.StringConstantExpressionAst] -or ([string]$element.Value).StartsWith('-'))) {
                # Processo externo: lista, variavel ou texto '-Nome' solto pode trazer parametros.
                $traceable = $false
                break
            }
            foreach ($item in $given) {
                foreach ($name in $watchedNames) {
                    # O binder aceita prefixo nao ambiguo.
                    if ($name.StartsWith([string]$item[0], $ignoreCase)) { $targetState[$name] = $item[1] }
                }
            }
        }
        if (-not $traceable) { continue }
        # O binder faz o argumento explicito prevalecer sobre o splat, em qualquer ordem e mesmo
        # quando o valor explicito e nulo, vazio ou falso.
        foreach ($name in @($explicitState.Keys)) { $callState[$name] = $explicitState[$name] }

        $watcherPairPossible = $callState['StartWatcher'] -ne 'absent' -and $callState['MonitorLogPath'] -ne 'absent'
        $escapePairPossible = $callState['StartWatcher'] -ne 'present' -and
            $callState['AllowWithoutWatcher'] -ne 'absent' -and $callState['WithoutWatcherReason'] -ne 'absent'
        if (-not $watcherPairPossible -and -not $escapePairPossible) { return $true }
    }
    return $false
}

function Get-XpzWrapperEngineParamFinding {
    <#
      Ponto de entrada. Para um wrapper local, devolve:
        [pscustomobject]@{
          Signals          = @( @{ Reason; Detail } )   # desvios-de-wrapper (-> INVENTORY_CUSTOMIZED)
          EngineDiagnostics = @( @{ Reason; Detail } )   # infra brando (-> INVENTORY_ENGINE_DIAGNOSTIC)
          AuditedSiteCount = <int>                        # nº de sites de motor advanced auditados
        }
      EnginesRoot = pasta dos motores canonicos do auditor (tipicamente $PSScriptRoot do inventory).
    #>
    param(
        [Parameter(Mandatory)][string]$WrapperPath,
        [Parameter(Mandatory)][string]$EnginesRoot
    )

    $signals = [System.Collections.Generic.List[object]]::new()
    $diagnostics = [System.Collections.Generic.List[object]]::new()
    $audited = 0

    $perrs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($WrapperPath, [ref]$null, [ref]$perrs)
    if ($null -eq $ast) {
        return [pscustomobject]@{ Signals = @(); EngineDiagnostics = @(); AuditedSiteCount = 0 }
    }

    $callSites = @($ast.FindAll({
                param($n) $n -is [System.Management.Automation.Language.CommandAst] -and
                $n.InvocationOperator -eq [System.Management.Automation.Language.TokenKind]::Ampersand
            }, $true))

    foreach ($site in $callSites) {
        $elements = @($site.CommandElements)
        if ($elements.Count -lt 1) { continue }
        $target = Resolve-XpzEngineTarget -TargetAst $elements[0] -RootAst $ast
        if ($target.Kind -eq 'local' -or $target.Kind -eq 'unresolved') { continue }
        # target.Kind = 'shared'
        $leaf = $target.Leaf
        $enginePath = Join-Path $EnginesRoot $leaf
        if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
            $signals.Add(@{ Reason = 'shared_engine_unresolved'; Detail = $leaf })
            continue
        }

        # Se a variavel de splat sofre mutacao nao-rastreavel, pular o site (conservador).
        $splatVar = $null
        for ($i = 1; $i -lt $elements.Count; $i++) {
            if ($elements[$i] -is [System.Management.Automation.Language.VariableExpressionAst] -and $elements[$i].Splatted) {
                $splatVar = $elements[$i].VariablePath.UserPath; break
            }
        }
        if ($splatVar -and (Test-XpzSplatVarMutated -SplatVarName $splatVar -RootAst $ast)) { continue }

        $engine = Get-XpzEngineAcceptedParam -EngineFullPath $enginePath
        # NOTA: 'continue' dentro de switch continua o switch, nao o foreach; por isso o
        # switch e a ultima instrucao do corpo do laco e cada caso so faz seu trabalho.
        switch ($engine.Status) {
            'unparseable' { $diagnostics.Add(@{ Reason = 'engine_unresolved_or_unparseable'; Detail = $leaf }) }
            'dynamic'     { }
            'simple'      { }
            'advanced' {
                $audited++
                $forwarded = Get-XpzForwardedParamName -CommandAst $site -RootAst $ast
                foreach ($name in $forwarded) {
                    if (-not $engine.Accepted.Contains([string]$name)) {
                        $signals.Add(@{ Reason = 'forwards_unknown_engine_param'; Detail = ('-{0} -> {1}' -f $name, $leaf) })
                    }
                }
            }
        }
    }

    return [pscustomobject]@{
        Signals           = @($signals)
        EngineDiagnostics = @($diagnostics)
        AuditedSiteCount  = $audited
    }
}

# ============================================================================
# Diff de superficie de wrapper (check surface_mismatch / INVENTORY_SURFACE_ADVISORY)
#
# Compara a superficie {nomes de parametro; Mandatory; conjunto de valores de cada
# [ValidateSet]} do wrapper LOCAL contra o MOLDE canonico (.example.ps1). VALOR DEFAULT
# NAO faz parte da superficie (o molde usa placeholders como SharedSkillsRoot). Severidade
# consciente de direcao: o falso-positivo mora no lado "a mais / a frente" (o repo remove
# [ValidateSet] de proposito para delegar ao motor; ha index-gate runtime), entao esse lado
# NAO e punido. BLOQUEIA so PERDA de contrato obrigatorio; AVISA reducoes opcionais/ValidateSet;
# QUIETO no excedente/delegacao legitima. Complementa (nao duplica) o check por direcao inversa
# forwards_unknown_engine_param acima: la o wrapper repassa demais; aqui o wrapper acompanha de
# menos o molde.
# ============================================================================

function Test-XpzAttributeAstIsType {
    <# True se $Attr e um AttributeAst cujo TypeName casa (accelerator OU FQN) um dos $Names. #>
    param([System.Management.Automation.Language.Ast]$Attr, [string[]]$Names)
    if (-not ($Attr -is [System.Management.Automation.Language.AttributeAst])) { return $false }
    $fn = [string]$Attr.TypeName.FullName
    foreach ($n in $Names) { if ($fn -ieq $n) { return $true } }
    return $false
}

function Test-XpzParamAstMandatory {
    <#
      Um parametro e obrigatorio SSE QUALQUER [Parameter] o marca Mandatory=$true (uniao entre
      parameter-sets). Atributo [Parameter] ausente OU sem Mandatory=opcional; Mandatory sem valor
      (ExpressionOmitted)=obrigatorio; =$true=obrigatorio; =$false=opcional por esse attr; QUALQUER
      expressao nao-literal-bool (=$var, =[bool]"x")=conservador OBRIGATORIO (nao avaliar). Casa
      [Parameter] por accelerator E FQN.
    #>
    param([System.Management.Automation.Language.ParameterAst]$ParameterAst)
    foreach ($attr in $ParameterAst.Attributes) {
        if (-not (Test-XpzAttributeAstIsType -Attr $attr -Names @('Parameter', 'ParameterAttribute', 'System.Management.Automation.ParameterAttribute'))) { continue }
        foreach ($na in $attr.NamedArguments) {
            if ($na.ArgumentName -ine 'Mandatory') { continue }
            if ($na.ExpressionOmitted) { return $true }
            $arg = $na.Argument
            if ($arg -is [System.Management.Automation.Language.VariableExpressionAst]) {
                $vp = $arg.VariablePath.UserPath
                if ($vp -ieq 'true') { return $true }
                elseif ($vp -ieq 'false') { continue }
                else { return $true }
            } else {
                return $true
            }
        }
    }
    return $false
}

function Get-XpzParamAstValidateSet {
    <#
      Devolve [pscustomobject]@{ Comparable; Values }. Comparavel (Values=HashSet OrdinalIgnoreCase)
      SSE existe EXATAMENTE 1 [ValidateSet] e TODOS os posicionais sao literais STRING. Nao-comparavel
      (Values=$null) quando: zero ou >1 [ValidateSet] (multiplos = AND/INTERSECAO, nao uniao); vazio;
      qualquer posicional nao-literal (misto/gerador/variavel) ou literal nao-string (ex.: 1,2,3).
      Argumentos NOMEADOS (IgnoreCase=/ErrorMessage=) sao ignorados. Cobre posicional direto e
      ArrayLiteralAst. Casa [ValidateSet] por accelerator E FQN.
    #>
    param([System.Management.Automation.Language.ParameterAst]$ParameterAst)
    $vsAttrs = @($ParameterAst.Attributes | Where-Object {
            Test-XpzAttributeAstIsType -Attr $_ -Names @('ValidateSet', 'ValidateSetAttribute', 'System.Management.Automation.ValidateSetAttribute')
        })
    if ($vsAttrs.Count -ne 1) { return [pscustomobject]@{ Comparable = $false; Values = $null } }

    $attr = $vsAttrs[0]
    $positionals = [System.Collections.Generic.List[object]]::new()
    foreach ($pa in $attr.PositionalArguments) {
        if ($pa -is [System.Management.Automation.Language.ArrayLiteralAst]) {
            foreach ($el in $pa.Elements) { $positionals.Add($el) }
        } else {
            $positionals.Add($pa)
        }
    }
    if ($positionals.Count -eq 0) { return [pscustomobject]@{ Comparable = $false; Values = $null } }

    $values = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($pa in $positionals) {
        if (-not ($pa -is [System.Management.Automation.Language.StringConstantExpressionAst])) {
            return [pscustomobject]@{ Comparable = $false; Values = $null }
        }
        [void]$values.Add(([string]$pa.Value).Trim())
    }
    return [pscustomobject]@{ Comparable = $true; Values = $values }
}

function Get-XpzScriptParamSurface {
    <#
      Extrai a superficie de parametros do ParamBlock de TOPO do ScriptBlock raiz
      ($ast.ParamBlock), NUNCA FindAll(ParamBlockAst) recursivo — recursivo colheria os param()
      de funcoes/filtros internos (ex.: Update-KbFromXpz.example.ps1 tem param() de topo E ~5
      funcoes internas com param() Mandatory). Script sem param() de topo (so funcao/filtro) tem
      ParamBlock NULO -> HasParamBlock=$false, sem fallback para param() interno. CUIDADO:
      [CmdletBinding()] sem param() gera ParamBlock nulo (parse-error); [CmdletBinding()] COM
      param() vazio gera ParamBlock nao-nulo Count 0 (molde zero-superficie).

      Devolve [pscustomobject]@{ Parseable; HasParamBlock; Params(Dictionary OrdinalIgnoreCase);
      ParamCount; MandatoryCount }. Extrai de AST, nao de Get-Command (que injeta CommonParameters
      em advanced).
    #>
    param([Parameter(Mandatory)][string]$ScriptPath)

    $perrs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($ScriptPath, [ref]$null, [ref]$perrs)
    $parseable = ($null -ne $ast) -and ($null -eq $perrs -or @($perrs).Count -eq 0)

    $paramBlock = if ($null -ne $ast) { $ast.ParamBlock } else { $null }
    $hasParamBlock = ($null -ne $paramBlock)

    $params = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $mandatoryCount = 0
    if ($hasParamBlock) {
        foreach ($p in $paramBlock.Parameters) {
            $name = [string]$p.Name.VariablePath.UserPath
            if ($params.ContainsKey($name)) { continue }
            $mandatory = Test-XpzParamAstMandatory -ParameterAst $p
            $vs = Get-XpzParamAstValidateSet -ParameterAst $p
            $params[$name] = [pscustomobject]@{
                Name                  = $name
                Mandatory             = $mandatory
                ValidateSetComparable = $vs.Comparable
                ValidateSetValues     = $vs.Values
            }
            if ($mandatory) { $mandatoryCount++ }
        }
    }

    return [pscustomobject]@{
        Parseable      = $parseable
        HasParamBlock  = $hasParamBlock
        Params         = $params
        ParamCount     = $params.Count
        MandatoryCount = $mandatoryCount
    }
}

function Get-XpzWrapperSurfaceFinding {
    <#
      Compara a superficie do wrapper LOCAL contra o MOLDE canonico. Devolve
      [pscustomobject]@{ Blocking; Advisory } onde cada item e @{ Reason; Detail }.
        Blocking (-> INVENTORY_CUSTOMIZED reason=surface_mismatch): mandatory_param_missing,
          mandatory_downgraded, no_param_block (quando o molde tem obrigatorio).
        Advisory (-> INVENTORY_SURFACE_ADVISORY, fora do regex de pendencia do agregador):
          optional_param_missing, validateset_reduced (DIFERENCA DE CONJUNTO molde-local),
          optional_promoted_to_mandatory, extra_mandatory_added, no_param_block (molde >=1 param
          todos opcionais).
      QUIETO: param extra opcional; ValidateSet local superset/removido/nao-comparavel; molde
      zero-superficie sem obrigatorio; qualquer lado nao-parseavel (conservador — wrapper quebrado
      e pego por outro gate).
    #>
    param(
        [Parameter(Mandatory)][string]$MoldePath,
        [Parameter(Mandatory)][string]$LocalPath
    )
    $blocking = [System.Collections.Generic.List[object]]::new()
    $advisory = [System.Collections.Generic.List[object]]::new()

    $molde = Get-XpzScriptParamSurface -ScriptPath $MoldePath
    $local = Get-XpzScriptParamSurface -ScriptPath $LocalPath

    if (-not $molde.Parseable -or -not $local.Parseable) {
        return [pscustomobject]@{ Blocking = @(); Advisory = @() }
    }

    # LOCAL sem param() de topo -> no_param_block; severidade pela superficie do MOLDE.
    if (-not $local.HasParamBlock) {
        if ($molde.MandatoryCount -gt 0) {
            $blocking.Add(@{ Reason = 'no_param_block'; Detail = '' })
        } elseif ($molde.ParamCount -gt 0) {
            $advisory.Add(@{ Reason = 'no_param_block'; Detail = '' })
        }
        return [pscustomobject]@{ Blocking = @($blocking); Advisory = @($advisory) }
    }

    foreach ($mName in @($molde.Params.Keys)) {
        $mp = $molde.Params[$mName]
        if (-not $local.Params.ContainsKey($mName)) {
            if ($mp.Mandatory) {
                $blocking.Add(@{ Reason = 'mandatory_param_missing'; Detail = ('-{0}' -f $mp.Name) })
            } else {
                $advisory.Add(@{ Reason = 'optional_param_missing'; Detail = ('-{0}' -f $mp.Name) })
            }
            continue
        }
        $lp = $local.Params[$mName]
        if ($mp.Mandatory -and -not $lp.Mandatory) {
            $blocking.Add(@{ Reason = 'mandatory_downgraded'; Detail = ('-{0}' -f $mp.Name) })
        } elseif (-not $mp.Mandatory -and $lp.Mandatory) {
            $advisory.Add(@{ Reason = 'optional_promoted_to_mandatory'; Detail = ('-{0}' -f $mp.Name) })
        }
        if ($mp.ValidateSetComparable -and $lp.ValidateSetComparable) {
            $missing = [System.Collections.Generic.List[string]]::new()
            foreach ($v in $mp.ValidateSetValues) {
                if (-not $lp.ValidateSetValues.Contains($v)) { $missing.Add($v) }
            }
            if ($missing.Count -gt 0) {
                $sorted = @($missing | Sort-Object)
                $advisory.Add(@{ Reason = 'validateset_reduced'; Detail = ('-{0} [{1}]' -f $mp.Name, ($sorted -join ', ')) })
            }
        }
    }

    foreach ($lName in @($local.Params.Keys)) {
        if ($molde.Params.ContainsKey($lName)) { continue }
        $lp = $local.Params[$lName]
        if ($lp.Mandatory) {
            $advisory.Add(@{ Reason = 'extra_mandatory_added'; Detail = ('-{0}' -f $lp.Name) })
        }
    }

    return [pscustomobject]@{ Blocking = @($blocking); Advisory = @($advisory) }
}

# ============================================================================
# Comment-based help do wrapper (check help_example_undeclared_param /
# INVENTORY_HELP_ADVISORY / INVENTORY_ENGINE_DIAGNOSTIC)
#
# Audita o comment-based help do wrapper LOCAL (entry `Get-XpzHelpSurfaceFinding`):
#   BLOQUEIA `help_example_undeclared_param:-<flag>` quando um `.EXAMPLE` invoca o PROPRIO
#     script (leaf real do arquivo OU `-AlternateSelfLeaf`, ex.: nome-base do molde) com uma
#     flag que o binder ADVANCED rejeitaria (fora de param()/alias/CommonParameters/prefixo
#     nao-ambiguo de um unico parametro). So em script advanced com `param()` de topo.
#   AVISA (`help_invisible`, `help_parameter_orphan`, `help_example_unknown_flag_simple_script`)
#     -> canal INVENTORY_HELP_ADVISORY (fora do regex de 4 tokens do agregador).
#   INFRA (`help_query_failed`, `help_molde_<...>`) -> INVENTORY_ENGINE_DIAGNOSTIC.
#   Paridade (-MoldePath): suprime SO o bloqueio (motivo+flag) IDENTICO achado num molde
#   sadio; achado no molde vira diagnostico (defeito da referencia), nunca desvio local.
#
# Discriminador de tipo de comando no `.EXAMPLE`: prefixo `.\<leaf>.ps1` literal, ou
# `& (Join-Path ... '<leaf>.ps1')` (reusa `Get-XpzAstJoinPathLeaf`). Alvo `$var`, splat,
# `pwsh -File` e pipeline ficam FORA de escopo (falso-negativo consciente). Nomes de flag
# comparados OrdinalIgnoreCase; texto de ajuda comparado por `IndexOf(..., OrdinalIgnoreCase)`
# (NUNCA `-like`: crase e escape de curinga). Prototipo: juntar linhas do `.EXAMPLE` por
# NEWLINE para o parse (comentario `#` inline engole o comando seguinte se juntado por espaco).
# LIMITES: nao resolve fluxo de dados nem prefixo KB; `.EXAMPLE` que nao parseia e pulado.
# ============================================================================

function Get-XpzHelpCommentBody {
    <# Devolve o corpo interno do PRIMEIRO bloco de comentario que contem keywords de ajuda. #>
    param([string]$Text)
    $rx = [regex]'(?s)<#(.*?)#>'
    foreach ($m in $rx.Matches($Text)) {
        $body = $m.Groups[1].Value
        if ($body -match '(?m)^\s*\.(SYNOPSIS|DESCRIPTION|EXAMPLE|PARAMETER)\b') { return $body }
    }
    return $null
}

function Get-XpzHelpSections {
    <# Extrai as secoes de um keyword (ex.: EXAMPLE) de um corpo de ajuda. #>
    param([string]$Body, [string]$Keyword)
    $sections = [System.Collections.Generic.List[object]]::new()
    $lines = @($Body -split "`r?`n")
    $current = $null
    $inline = ''
    $kwRx = '^\s*\.' + [regex]::Escape($Keyword) + '\b(?<inline>.*)$'
    foreach ($line in $lines) {
        $m = [regex]::Match($line, $kwRx)
        if ($m.Success) {
            if ($null -ne $current) { $sections.Add([pscustomobject]@{ Inline = $inline; Lines = @($current) }) }
            $current = [System.Collections.Generic.List[string]]::new()
            $inline = $m.Groups['inline'].Value.Trim()
            continue
        }
        if ($line -match '^\s*\.[A-Za-z]') {
            if ($null -ne $current) { $sections.Add([pscustomobject]@{ Inline = $inline; Lines = @($current) }); $current = $null; $inline = '' }
            continue
        }
        if ($null -ne $current) { $current.Add($line) }
    }
    if ($null -ne $current) { $sections.Add([pscustomobject]@{ Inline = $inline; Lines = @($current) }) }
    return ,$sections
}

function Get-XpzHelpSectionRaw {
    <# Reconstitui o texto CRU de uma secao (inline + linhas) com NEWLINE (para parse). #>
    param($Section)
    $parts = [System.Collections.Generic.List[string]]::new()
    if ($Section.Inline) { $parts.Add([string]$Section.Inline) }
    foreach ($l in @($Section.Lines)) { $parts.Add([string]$l) }
    return ([string]::Join("`n", $parts))
}

function Get-XpzHelpSectionText {
    <# Texto normalizado (espacos colapsados) de uma secao (para comparacao de visibilidade). #>
    param($Section)
    $raw = Get-XpzHelpSectionRaw -Section $Section
    return (($raw -replace '\s+', ' ').Trim())
}

function Test-XpzHelpFlagAccepted {
    <# Flag aceita sse alguma grafia (nome OU alias) for exata, OU prefixo nao-ambiguo de UM unico
       parametro distinto. $ParamSpellings = lista de grafias por parametro (cada item = array de
       nome+aliases do MESMO parametro; varias grafias do mesmo parametro nao contam como ambiguidade). #>
    param([string]$Flag, $ParamSpellings)
    $prefixParams = 0
    foreach ($spellings in @($ParamSpellings)) {
        $hasPrefix = $false
        foreach ($s in @($spellings)) {
            $sv = [string]$s
            if ($sv -ieq $Flag) { return $true }
            if ($sv.StartsWith($Flag, [System.StringComparison]::OrdinalIgnoreCase)) { $hasPrefix = $true }
        }
        if ($hasPrefix) { $prefixParams++ }
    }
    return ($prefixParams -eq 1)
}

function Get-XpzHelpExampleSelfFlag {
    <# Flags de invocacoes do PROPRIO script (leaf em $SelfLeaves) dentro de uma secao `.EXAMPLE`. #>
    param($Section, [string[]]$SelfLeaves)
    $text = Get-XpzHelpSectionRaw -Section $Section
    $tokens = $null; $errs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$errs)
    $flags = [System.Collections.Generic.List[string]]::new()
    # Secao que NAO parseia -> pulada (conservador): AST parcial nao prova flag orfa; evita falso bloqueio.
    if (@($errs).Count -gt 0) { return ,$flags }
    foreach ($cmd in @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))) {
        $els = @($cmd.CommandElements)
        if ($els.Count -lt 1) { continue }
        $leaf = $null
        $e0 = $els[0]
        if ($e0 -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
            $v = [string]$e0.Value
            if ($v -match '\.ps1$') { $leaf = @($v -split '[\\/]')[-1] }
        } elseif ($cmd.InvocationOperator -eq [System.Management.Automation.Language.TokenKind]::Ampersand) {
            $jp = Get-XpzAstJoinPathLeaf -Ast $e0
            if ($null -ne $jp -and $jp.Leaf) { $leaf = $jp.Leaf }
        }
        if (-not $leaf) { continue }
        $isSelf = $false
        foreach ($sl in $SelfLeaves) { if ($leaf -ieq $sl) { $isSelf = $true; break } }
        if (-not $isSelf) { continue }
        for ($i = 1; $i -lt $els.Count; $i++) {
            $el = $els[$i]
            if ($el -is [System.Management.Automation.Language.CommandParameterAst]) {
                $flags.Add([string]$el.ParameterName)
            }
        }
    }
    return ,$flags
}

function Get-XpzHelpSurfaceForFile {
    <# Achados de help de UM arquivo (Blocking/Advisory/EngineDiagnostics). #>
    param([Parameter(Mandatory)][string]$Path, [string[]]$SelfLeaves, [string[]]$AlternateSelfLeaf)
    $blocking = [System.Collections.Generic.List[object]]::new()
    $advisory = [System.Collections.Generic.List[object]]::new()
    $diagnostics = [System.Collections.Generic.List[object]]::new()

    $text = [System.IO.File]::ReadAllText($Path)
    $body = Get-XpzHelpCommentBody -Text $text

    $perrs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$perrs)
    $hasParamBlock = ($null -ne $ast) -and ($null -ne $ast.ParamBlock)

    $cmd = $null
    try { $cmd = Get-Command -Name $Path -ErrorAction Stop } catch { $cmd = $null }

    if ($null -eq $body) {
        return [pscustomobject]@{ Blocking = @($blocking); Advisory = @($advisory); EngineDiagnostics = @($diagnostics) }
    }

    if ($hasParamBlock) {
        # .PARAMETER orfao: nome nao declarado em param() (nem alias). Sem param() de topo -> pulado.
        $declared = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        if ($null -ne $cmd -and $null -ne $cmd.Parameters) {
            foreach ($k in $cmd.Parameters.Keys) {
                [void]$declared.Add([string]$k)
                foreach ($al in @($cmd.Parameters[$k].Aliases)) { [void]$declared.Add([string]$al) }
            }
        } else {
            foreach ($p in $ast.ParamBlock.Parameters) { [void]$declared.Add([string]$p.Name.VariablePath.UserPath) }
        }
        foreach ($sec in (Get-XpzHelpSections -Body $body -Keyword 'PARAMETER')) {
            $name = (Get-XpzHelpSectionText -Section $sec).Split(' ')[0]
            if ($name -and -not $declared.Contains($name)) {
                $advisory.Add(@{ Reason = ('help_parameter_orphan:-{0}' -f $name); Detail = '' })
            }
        }

        # .EXAMPLE: flags em invocacoes do proprio script.
        # Grafias por parametro (nome + aliases; inclui CommonParameters quando advanced): o prefixo
        # nao-ambiguo pode casar QUALQUER grafia, nao so o nome canonico (o PowerShell liga alias por prefixo).
        $paramSpellings = [System.Collections.Generic.List[object]]::new()
        if ($null -ne $cmd -and $null -ne $cmd.Parameters) {
            foreach ($k in $cmd.Parameters.Keys) {
                $grafias = [System.Collections.Generic.List[string]]::new()
                $grafias.Add([string]$k)
                foreach ($al in @($cmd.Parameters[$k].Aliases)) { $grafias.Add([string]$al) }
                $paramSpellings.Add($grafias)
            }
        } else {
            foreach ($p in $ast.ParamBlock.Parameters) {
                $grafias = [System.Collections.Generic.List[string]]::new()
                $grafias.Add([string]$p.Name.VariablePath.UserPath)
                $paramSpellings.Add($grafias)
            }
        }
        $eng = Get-XpzEngineAcceptedParam -EngineFullPath $Path
        $selfSeq = [System.Collections.Generic.List[string]]::new()
        foreach ($sl in @($SelfLeaves)) { $selfSeq.Add([string]$sl) }
        foreach ($al in @($AlternateSelfLeaf)) { if ($al) { $selfSeq.Add([string]$al) } }
        if ($eng.Status -eq 'advanced' -or $eng.Status -eq 'simple') {
            foreach ($sec in (Get-XpzHelpSections -Body $body -Keyword 'EXAMPLE')) {
                foreach ($flag in (Get-XpzHelpExampleSelfFlag -Section $sec -SelfLeaves @($selfSeq))) {
                    if (Test-XpzHelpFlagAccepted -Flag $flag -ParamSpellings $paramSpellings) { continue }
                    if ($eng.Status -eq 'advanced') {
                        $blocking.Add(@{ Reason = ('help_example_undeclared_param:-{0}' -f $flag); Detail = '' })
                    } else {
                        $advisory.Add(@{ Reason = ('help_example_unknown_flag_simple_script:-{0}' -f $flag); Detail = '' })
                    }
                }
            }
        }
    }

    # Visibilidade: so quando ha .SYNOPSIS; compara o texto da fonte com a sinopse runtime.
    $srcSyn = ''
    foreach ($sec in (Get-XpzHelpSections -Body $body -Keyword 'SYNOPSIS')) { $srcSyn = Get-XpzHelpSectionText -Section $sec; break }
    if ($srcSyn) {
        $helpObj = $null
        try { $helpObj = Get-Help -Full -Name $Path -ErrorAction Stop } catch { $helpObj = $null }
        if ($null -eq $helpObj) {
            $diagnostics.Add(@{ Reason = 'help_query_failed'; Detail = '' })
        } else {
            $rt = (([string]$helpObj.Synopsis) -replace '\s+', ' ').Trim()
            if ($rt.IndexOf($srcSyn, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
                $advisory.Add(@{ Reason = 'help_invisible'; Detail = '' })
            }
        }
    }

    return [pscustomobject]@{ Blocking = @($blocking); Advisory = @($advisory); EngineDiagnostics = @($diagnostics) }
}

function Select-XpzHelpUnique {
    <# Deduplica achados de help por Reason (OrdinalIgnoreCase), preservando a ordem de primeira ocorrencia. #>
    param($Items)
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $out = [System.Collections.Generic.List[object]]::new()
    foreach ($it in @($Items)) {
        if ($seen.Add([string]$it.Reason)) { $out.Add($it) }
    }
    return @($out)
}

function Test-XpzIndexGateMaskOutputEvidence {
    <#
      Prova estrutural de que um wrapper de gate com implementacao local EMITE o
      estado da mascara no fluxo que o consumidor captura, em vez de apenas
      mencionar o campo. Comentarios ficam fora por construcao (AST); variavel
      morta nao conta. Evidencia valida:
      - pipeline de sucesso (NamedBlock/StatementBlock/Return) contendo o campo;
      - variavel atribuida com o campo e usada em Write-Output/ConvertTo-Json/Out-String.
      Write-Host, Write-Verbose, Write-Information e sinks de host/arquivo/descarte
      (Out-Host/Out-Null/Out-File/Set-Content) nao contam: nao chegam ao consumidor
      sem opcoes/preferencias adicionais. Redirecionamento de saida para null/arquivo
      (> $null, > arquivo, *> $null) tambem nao conta; 2> e 2>&1/*>&1 preservam o
      fluxo de sucesso.
      Limite: prova estrutural, nao execucao. K9 e setup audit continuam sendo a
      autoridade em runtime.
    #>
    param([Parameter(Mandatory)][string]$WrapperPath)

    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($WrapperPath, [ref]$null, [ref]$parseErrors)
    if ($null -eq $ast -or @($parseErrors).Count -gt 0) { return $false }

    $fieldPattern = 'source_mask_degraded|sourceMaskDegraded'
    # Somente fluxos que K9 e setup audit realmente capturam (success stream).
    # Write-Host/Write-Verbose/Write-Information e sinks de host/arquivo/descarte
    # (Out-Host/Out-Null/Out-File/Set-Content) nao contam: o campo nao chega ao
    # consumidor. Redirecionamento de saida para null/arquivo (> $null, > arquivo,
    # *> $null) tambem nao conta; 2> e 2>&1/*>&1 preservam o fluxo de sucesso.
    $outputCommands = @('Write-Output', 'ConvertTo-Json', 'Out-String')
    # Sinks que descartam ou desviam o fluxo de stdout; o campo nao chega ao consumidor.
    $nonCapturableSinks = @('Out-Host', 'Out-Null', 'Out-File', 'Set-Content', 'Add-Content', 'Out-GridView', 'Out-Printer')
    $statementParentTypes = @('NamedBlockAst', 'StatementBlockAst', 'ReturnStatementAst')

    $statementPipelines = @($ast.FindAll({
                param($n) $n -is [System.Management.Automation.Language.PipelineAst] -and
                $null -ne $n.Parent -and
                $statementParentTypes -contains $n.Parent.GetType().Name
            }, $true))

    function Get-PipelineCommandNames {
        param($Pipeline)
        return @($Pipeline.FindAll({
                    param($n) $n -is [System.Management.Automation.Language.CommandAst]
                }, $true) | ForEach-Object { $_.GetCommandName() })
    }

    function Test-PipelineOutputCapturable {
        param($Pipeline)
        foreach ($element in @($Pipeline.PipelineElements)) {
            if ($element.PSObject.Properties.Name -notcontains 'Redirections') { continue }
            foreach ($redir in @($element.Redirections)) {
                if ($redir -is [System.Management.Automation.Language.FileRedirectionAst]) {
                    $fromStream = [string]$redir.FromStream
                    if ($fromStream -in @('Output', 'All')) { return $false }
                }
            }
        }
        return $true
    }

    foreach ($pipe in $statementPipelines) {
        if ($pipe.Extent.Text -notmatch $fieldPattern) { continue }
        if (-not (Test-PipelineOutputCapturable -Pipeline $pipe)) { continue }
        $commandNames = Get-PipelineCommandNames -Pipeline $pipe
        if (@($commandNames | Where-Object { $nonCapturableSinks -contains $_ }).Count -gt 0) { continue }
        $hasOutputCommand = @($commandNames | Where-Object { $outputCommands -contains $_ }).Count -gt 0
        $isBareExpression = @($commandNames).Count -eq 0
        if (-not $hasOutputCommand -and -not $isBareExpression) { continue }
        return $true
    }

    $variables = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($assign in $ast.FindAll({
                param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                $n.Extent.Text -match $fieldPattern
            }, $true)) {
        $match = [regex]::Match($assign.Left.Extent.Text, '\$(?<name>[A-Za-z_][A-Za-z0-9_]*)')
        if ($match.Success) { [void]$variables.Add($match.Groups['name'].Value) }
    }
    if ($variables.Count -eq 0) { return $false }

    foreach ($pipe in $statementPipelines) {
        if (-not (Test-PipelineOutputCapturable -Pipeline $pipe)) { continue }
        $commandNames = Get-PipelineCommandNames -Pipeline $pipe
        if (@($commandNames | Where-Object { $nonCapturableSinks -contains $_ }).Count -gt 0) { continue }
        $hasOutputCommand = @($commandNames | Where-Object { $outputCommands -contains $_ }).Count -gt 0
        $isBareExpression = @($commandNames).Count -eq 0
        if (-not $hasOutputCommand -and -not $isBareExpression) { continue }
        foreach ($name in $variables) {
            $escapedName = [regex]::Escape($name)
            if ($pipe.Extent.Text -notmatch ('\$' + $escapedName + '\b')) { continue }
            $fieldAccessPatterns = @(
                ('\$' + $escapedName + '\s*\.\s*sourceMaskDegraded\b'),
                ('\$' + $escapedName + '\s*\[\s*[''"]sourceMaskDegraded[''"]\s*\]')
            )
            $hasFieldAccess = $false
            foreach ($pattern in $fieldAccessPatterns) {
                if ($pipe.Extent.Text -match $pattern) { $hasFieldAccess = $true; break }
            }
            if ($hasFieldAccess) { return $true }
            # Acesso a outra propriedade/indice nao prova que o campo foi emitido.
            if ($pipe.Extent.Text -match ('\$' + $escapedName + '\s*[.\[]')) { continue }
            return $true
        }
    }

    return $false
}


function Test-XpzSetupAuditMaskConsumerBehavior {
    <#
      Prova estrutural de que um consumidor DIRETO de Test-*KbSetupAudit.ps1
      le e valida source_mask_degraded a partir de $gateRaw. Exige extracao por
      [regex]::Match($gateRaw, ...source_mask_degraded...) e um fallback executavel
      (sourceMaskDegraded='unknown' ou gateStatus='PENDENTE'). Nao prova
      alcançabilidade; K9/setup audit continuam sendo a autoridade em runtime.
    #>
    param([Parameter(Mandatory)][string]$WrapperPath)

    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($WrapperPath, [ref]$null, [ref]$parseErrors)
    if ($null -eq $ast -or @($parseErrors).Count -gt 0) { return $false }

    $hasMaskExtraction = @($ast.FindAll({
                param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and
                $n.Extent.Text -match '(?is)^\[regex\]::Match\s*\(\s*\$gateRaw\s*,.*source_mask_degraded(?![A-Za-z0-9_])'
            }, $true)).Count -gt 0
    if (-not $hasMaskExtraction) { return $false }

    $hasUnknownAssignment = @($ast.FindAll({
                param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Left.VariablePath.UserPath -ieq 'sourceMaskDegraded' -and
                $n.Right -is [System.Management.Automation.Language.CommandExpressionAst] -and
                $n.Right.Expression -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                $n.Right.Expression.Value -eq 'unknown'
            }, $true)).Count -gt 0
    $hasPendingAssignment = @($ast.FindAll({
                param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $n.Left.VariablePath.UserPath -ieq 'gateStatus' -and
                $n.Right -is [System.Management.Automation.Language.CommandExpressionAst] -and
                $n.Right.Expression -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                $n.Right.Expression.Value -eq 'PENDENTE'
            }, $true)).Count -gt 0

    return ($hasUnknownAssignment -or $hasPendingAssignment)
}


function Get-XpzWritabilityConsumerFinding {
    <#
      Classifica o consumo do contrato de cobertura de gravabilidade por um wrapper
      Test-*KbSetupAudit.ps1. O consumidor real do contrato e o motor
      Test-XpzSetupAudit.ps1; o wrapper local pode ser um delegador puro.

      Retorna Classification/Channel/Reason/Detail/EmitFinding. O inventario mapeia
      Channel+EmitFinding para INVENTORY_CUSTOMIZED ou INVENTORY_ENGINE_DIAGNOSTIC.

      Precedencia: direct-* antes de delegated. AST so para $gateRaw/GATE_OK; os
      marcadores WRITABILITY_COVERAGE_CONTRACT_V1/writability_coverage sao textuais
      (o motor canonico tem o marcador em comentario). Um consumidor direto so e
      compliant quando o AST tambem mostra a extracao por regex sobre $gateRaw, com
      os tres valores aceitos, e o fallback do gate para PENDENTE; o nome da
      variavel do match nao importa. Outras formas de extracao/validacao (switch,
      -notin, JSON) ficam em unclassified para revisao humana. A prova do consumidor
      direto e estrutural: nao verifica alcancabilidade nem se o status decidido
      alimenta a saida; codigo inerte com a mesma forma ainda passa.

      LIMITES: nao prova fluxo principal, repasse de parametros obrigatorios,
      repasse de stdout, `[void](& ...)` nem `& $engine; exit 0`. Raiz diferente
      de $SharedSkillsRoot, copia local do motor e caminho dinamico/interpolado
      resultam em unclassified; chamada dinamica ao mesmo motor tambem resulta
      em unclassified, e outras chamadas dinamicas sao ignoradas. Dot-source ao
      mesmo motor com caminho resolvido por Join-Path ou nome literal no proprio
      site resulta em unclassified (dot-sourced-setup-call); montagem por
      concatenacao em variavel intermediaria nao e detectada. Dot-source a outro
      destino nao classifica o wrapper como consumidor.
    #>
    param(
        [Parameter(Mandatory)][string]$WrapperPath,
        [Parameter(Mandatory)][string]$EnginesRoot
    )

    function New-Result {
        param(
            [string]$Classification,
            [string]$Channel,
            [string]$Reason,
            [string]$Detail,
            [bool]$EmitFinding
        )
        return [pscustomobject]@{
            Classification = $Classification
            Channel        = $Channel
            Reason         = $Reason
            Detail         = $Detail
            EmitFinding    = $EmitFinding
        }
    }

    try {
        $parseErrors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($WrapperPath, [ref]$null, [ref]$parseErrors)
        if ($null -eq $ast -or @($parseErrors).Count -gt 0) {
            return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                -Reason 'writability_consumer_contract_unclassified' -Detail 'wrapper-parse-error' -EmitFinding $true
        }

        $hasGateRaw = @($ast.FindAll({
                    param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] -and
                    $n.VariablePath.UserPath -ieq 'gateRaw'
                }, $true)).Count -gt 0
        $hasGateOk = @($ast.FindAll({
                    param($n) ($n -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
                        $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and
                    $n.Extent.Text -match 'GATE_OK'
                }, $true)).Count -gt 0
        $localText = [System.IO.File]::ReadAllText($WrapperPath)
        $hasGateWrapperPath = $localText -match 'GateWrapperPath'

        $coverageExtractionVars = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($node in $ast.FindAll({
                    param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                    $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                    $n.Right.Extent.Text -match '(?is)^\[regex\]::Match\s*\(\s*\$gateRaw\s*,.*writability_coverage(?![A-Za-z0-9_]).*\)\s*$'
                }, $true)) {
            [void]$coverageExtractionVars.Add([string]$node.Left.VariablePath.UserPath)
        }

        $hasCoverageInvalidFallback = $false
        if ($coverageExtractionVars.Count -gt 0) {
            $coverageValidationPattern = '(?is)^\s*if\s*\(\s*\$(?<coverageVar>[A-Za-z_][A-Za-z0-9_]*)\.Success\s+-and\s+\$\k<coverageVar>\.Groups\[''value''\]\.Value\s+-in\s+@\(\s*''complete-in-model''\s*,\s*''partial''\s*,\s*''invalid''\s*\)\s*\)\s*\{.*?\}\s*else\s*\{.*\}\s*$'
            foreach ($node in $ast.FindAll({
                        param($n) $n -is [System.Management.Automation.Language.IfStatementAst]
                    }, $true)) {
                $validationMatch = [regex]::Match($node.Extent.Text, $coverageValidationPattern)
                if (-not $validationMatch.Success -or $null -eq $node.ElseClause) { continue }
                $hasPendingAssignment = $false
                foreach ($stmt in $node.ElseClause.FindAll({
                            param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                            $x.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                            $x.Left.VariablePath.UserPath -ieq 'gateStatus' -and
                            $x.Right -is [System.Management.Automation.Language.CommandExpressionAst] -and
                            $x.Right.Expression -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                            $x.Right.Expression.Value -eq 'PENDENTE'
                        }, $true)) {
                    $hasPendingAssignment = $true
                    break
                }
                if ($hasPendingAssignment -and
                    $coverageExtractionVars.Contains($validationMatch.Groups['coverageVar'].Value)) {
                    $hasCoverageInvalidFallback = $true
                    break
                }
            }
        }
        $hasCoverageBehavior = $coverageExtractionVars.Count -gt 0 -and $hasCoverageInvalidFallback

        if ($hasGateRaw -and $hasGateOk) {
            $hasCoverageContract = $localText -match 'WRITABILITY_COVERAGE_CONTRACT_V1' -and
                $localText -match 'writability_coverage'
            if ($hasCoverageContract) {
                if ($hasCoverageBehavior) {
                    return New-Result -Classification 'direct-compliant' -Channel 'none' `
                        -Reason $null -Detail $null -EmitFinding $false
                }
                return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                    -Reason 'writability_consumer_contract_unclassified' -Detail 'direct-coverage-behavior-unproven' -EmitFinding $true
            }
            return New-Result -Classification 'direct-stale' -Channel 'customized' `
                -Reason 'WRITABILITY_CONSUMER_CONTRACT_STALE' -Detail $null -EmitFinding $true
        }

        # Consumidor parcial (so $gateRaw ou so GATE_OK) nao e direto nem delegador puro.
        if ($hasGateRaw -or $hasGateOk) {
            return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                -Reason 'writability_consumer_contract_unclassified' -Detail 'partial-gate-consumer' -EmitFinding $true
        }

        $callSites = @($ast.FindAll({
                    param($n) $n -is [System.Management.Automation.Language.CommandAst] -and
                    $n.InvocationOperator -in @(
                        [System.Management.Automation.Language.TokenKind]::Ampersand,
                        [System.Management.Automation.Language.TokenKind]::Dot)
                }, $true))

        $setupSites = [System.Collections.Generic.List[object]]::new()
        $hasUnresolvedSetupCall = $false
        $hasDotSourcedSetupCall = $false
        foreach ($site in $callSites) {
            $elements = @($site.CommandElements)
            if ($elements.Count -lt 1) { continue }
            $target = Resolve-XpzEngineTarget -TargetAst $elements[0] -RootAst $ast
            if ($site.InvocationOperator -eq [System.Management.Automation.Language.TokenKind]::Dot) {
                if (($null -ne $target.Leaf -and $target.Leaf -ieq 'Test-XpzSetupAudit.ps1') -or
                    ($target.Kind -eq 'unresolved' -and $site.Extent.Text -match 'Test-XpzSetupAudit\.ps1')) {
                    $hasDotSourcedSetupCall = $true
                }
                continue
            }
            if ($target.Kind -eq 'shared' -and $target.Leaf -ieq 'Test-XpzSetupAudit.ps1') {
                $setupSites.Add([pscustomobject]@{ Site = $site; Target = $target })
            } elseif ($target.Kind -eq 'unresolved' -and
                $site.Extent.Text -match 'Test-XpzSetupAudit\.ps1') {
                # Chamada ao motor por caminho interpolado/dinamico: nao e delegador
                # reconhecido, mas tambem nao pode sair como not-consumer sem finding.
                $hasUnresolvedSetupCall = $true
            }
        }

        if ($hasDotSourcedSetupCall) {
            return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                -Reason 'writability_consumer_contract_unclassified' -Detail 'dot-sourced-setup-call' -EmitFinding $true
        }

        if ($hasUnresolvedSetupCall) {
            return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                -Reason 'writability_consumer_contract_unclassified' -Detail 'unresolved-setup-call' -EmitFinding $true
        }

        if ($setupSites.Count -gt 0) {
            $invalidSetupSite = $false
            foreach ($entry in $setupSites) {
                $site = $entry.Site
                $target = $entry.Target

                if ($target.RootVariable -ine 'SharedSkillsRoot') {
                    $invalidSetupSite = $true
                    continue
                }

                $ancestor = $site.Parent
                while ($null -ne $ancestor) {
                    if ($ancestor -is [System.Management.Automation.Language.AssignmentStatementAst]) {
                        $invalidSetupSite = $true
                        break
                    }
                    $ancestor = $ancestor.Parent
                }
                if ($invalidSetupSite) { continue }

                if ($site.Parent -is [System.Management.Automation.Language.PipelineAst] -and
                    @($site.Parent.PipelineElements).Count -gt 1) {
                    $invalidSetupSite = $true
                    continue
                }

                foreach ($redirection in @($site.Redirections)) {
                    if ($redirection -is [System.Management.Automation.Language.FileRedirectionAst] -and
                        ($redirection.FromStream -eq 'Output' -or $redirection.FromStream -eq 'All')) {
                        $invalidSetupSite = $true
                        break
                    }
                    if ($redirection -is [System.Management.Automation.Language.MergingRedirectionAst] -and
                        $redirection.FromStream -eq 'Output') {
                        $invalidSetupSite = $true
                        break
                    }
                }
                if ($invalidSetupSite) { continue }
            }

            $wrapperDir = Split-Path -Parent $WrapperPath
            if (Test-Path -LiteralPath (Join-Path $wrapperDir 'Test-XpzSetupAudit.ps1') -PathType Leaf) {
                return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                    -Reason 'writability_consumer_contract_unclassified' -Detail 'local-engine-copy' -EmitFinding $true
            }

            if ($invalidSetupSite) {
                return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                    -Reason 'writability_consumer_contract_unclassified' -Detail 'setup-call-invalid' -EmitFinding $true
            }

            $enginePath = Join-Path $EnginesRoot 'Test-XpzSetupAudit.ps1'
            if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
                return New-Result -Classification 'engine-unavailable' -Channel 'engine-diagnostic' `
                    -Reason 'writability_consumer_contract_engine_unavailable' -Detail 'absent' -EmitFinding $true
            }

            $engineErrors = $null
            $engineAst = [System.Management.Automation.Language.Parser]::ParseFile($enginePath, [ref]$null, [ref]$engineErrors)
            if ($null -eq $engineAst -or @($engineErrors).Count -gt 0) {
                return New-Result -Classification 'engine-unavailable' -Channel 'engine-diagnostic' `
                    -Reason 'writability_consumer_contract_engine_unavailable' -Detail 'parse-error' -EmitFinding $true
            }

            try {
                $engineText = [System.IO.File]::ReadAllText($enginePath)
            } catch {
                return New-Result -Classification 'engine-unavailable' -Channel 'engine-diagnostic' `
                    -Reason 'writability_consumer_contract_engine_unavailable' -Detail 'unreadable' -EmitFinding $true
            }

            if ($engineText -match 'WRITABILITY_COVERAGE_CONTRACT_V1' -and
                $engineText -match 'writability_coverage') {
                return New-Result -Classification 'delegated-compliant' -Channel 'none' `
                    -Reason $null -Detail $null -EmitFinding $false
            }
            return New-Result -Classification 'delegated-engine-without-contract' -Channel 'engine-diagnostic' `
                -Reason 'writability_consumer_contract_engine_without_contract' -Detail 'engine-contract-missing' -EmitFinding $true
        }

        if ($hasGateRaw -or $hasGateOk -or $hasGateWrapperPath) {
            return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
                -Reason 'writability_consumer_contract_unclassified' -Detail 'consumer-unclassified' -EmitFinding $true
        }

        return New-Result -Classification 'not-consumer' -Channel 'none' `
            -Reason $null -Detail $null -EmitFinding $false
    } catch {
        return New-Result -Classification 'unclassified' -Channel 'engine-diagnostic' `
            -Reason 'writability_consumer_contract_unclassified' -Detail ('helper-error: ' + $_.Exception.Message) -EmitFinding $true
    }
}

function Test-XpzWritabilityEngineSignalForSetup {
    <#
      Indica se o resultado de Get-XpzWrapperEngineParamFinding ja contem um sinal
      de infraestrutura para o motor de setup Test-XpzSetupAudit.ps1. Usado para
      deduplicar writability_consumer_contract_engine_unavailable sem deixar que
      um sinal de OUTRO motor suprima o diagnostico do motor de setup.

      Quando o sinal generico shared_engine_unresolved do setup existe, ele
      prevalece no inventario como INVENTORY_CUSTOMIZED (bloqueante) e suprime o
      diagnostico writability_consumer_contract_engine_unavailable.
    #>
    param(
        $EngineParamFinding,
        [string]$SetupLeaf = 'Test-XpzSetupAudit.ps1'
    )

    if ($null -eq $EngineParamFinding) { return $false }
    try {
        foreach ($signal in @($EngineParamFinding.Signals)) {
            if ($signal.Reason -eq 'shared_engine_unresolved' -and
                [string]$signal.Detail -like "*$SetupLeaf*") {
                return $true
            }
        }
        foreach ($diagnostic in @($EngineParamFinding.EngineDiagnostics)) {
            if ($diagnostic.Reason -eq 'engine_unresolved_or_unparseable' -and
                [string]$diagnostic.Detail -like "*$SetupLeaf*") {
                return $true
            }
        }
    } catch {
        return $false
    }
    return $false
}

function Get-XpzHelpSurfaceFinding {
    <#
      Ponto de entrada. Audita o comment-based help do wrapper LOCAL contra o molde opcional.
        [pscustomobject]@{
          Blocking          = @( @{ Reason; Detail } )  # -> INVENTORY_CUSTOMIZED(reason=...)
          Advisory          = @( @{ Reason; Detail } )  # -> INVENTORY_HELP_ADVISORY(reason=...)
          EngineDiagnostics = @( @{ Reason; Detail } )  # -> INVENTORY_ENGINE_DIAGNOSTIC(reason=...)
        }
      AlternateSelfLeaf = nomes alternativos que contam como "o proprio script" (ex.: nome-base
      do molde). MoldePath habilita paridade (suprime bloqueio identico achado no molde).
    #>
    param(
        [Parameter(Mandatory)][string]$WrapperPath,
        [string[]]$AlternateSelfLeaf = @(),
        [string]$MoldePath
    )

    $blocking = [System.Collections.Generic.List[object]]::new()
    $advisory = [System.Collections.Generic.List[object]]::new()
    $diagnostics = [System.Collections.Generic.List[object]]::new()

    $wrapperLeaf = [System.IO.Path]::GetFileName($WrapperPath)
    $local = Get-XpzHelpSurfaceForFile -Path $WrapperPath -SelfLeaves @($wrapperLeaf) -AlternateSelfLeaf $AlternateSelfLeaf

    $moldeBlockingKeys = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $moldeSuppress = $false
    if ($MoldePath -and (Test-Path -LiteralPath $MoldePath -PathType Leaf)) {
        $moldeLeaf = [System.IO.Path]::GetFileName($MoldePath)
        $moldeAlt = $moldeLeaf -replace '\.example\.ps1$', '.ps1'
        $molde = Get-XpzHelpSurfaceForFile -Path $MoldePath -SelfLeaves @($moldeLeaf) -AlternateSelfLeaf @($moldeAlt)
        $moldeUnhealthy = @($molde.Advisory | Where-Object { $_.Reason -eq 'help_invisible' }).Count -gt 0 -or
                          @($molde.EngineDiagnostics | Where-Object { $_.Reason -eq 'help_query_failed' }).Count -gt 0
        if (-not $moldeUnhealthy) {
            $moldeSuppress = $true
            foreach ($b in $molde.Blocking) { [void]$moldeBlockingKeys.Add([string]$b.Reason) }
        }
        foreach ($b in $molde.Blocking) { $diagnostics.Add(@{ Reason = ('help_molde_{0}' -f $b.Reason); Detail = '' }) }
        foreach ($a in $molde.Advisory) { $diagnostics.Add(@{ Reason = ('help_molde_{0}' -f $a.Reason); Detail = '' }) }
        foreach ($d in $molde.EngineDiagnostics) { $diagnostics.Add(@{ Reason = ('help_molde_{0}' -f $d.Reason); Detail = '' }) }
    }

    foreach ($b in $local.Blocking) {
        if ($moldeSuppress -and $moldeBlockingKeys.Contains([string]$b.Reason)) { continue }
        $blocking.Add($b)
    }
    foreach ($a in $local.Advisory) { $advisory.Add($a) }
    foreach ($d in $local.EngineDiagnostics) { $diagnostics.Add($d) }

    return [pscustomobject]@{
        Blocking          = @(Select-XpzHelpUnique -Items $blocking)
        Advisory          = @(Select-XpzHelpUnique -Items $advisory)
        EngineDiagnostics = @(Select-XpzHelpUnique -Items $diagnostics)
    }
}
