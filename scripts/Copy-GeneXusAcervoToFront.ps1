#requires -Version 7.4

<#
.SYNOPSIS
    Copia XMLs do acervo para a frente, com bump de lastUpdate.

.DESCRIPTION
    Para cada XML `Object` ou `Attribute` top-level na pasta da frente com contraparte única por GUID no acervo
    e lastUpdate elegível, copia o arquivo do acervo sobre o da frente e bumpa lastUpdate para
    garantir que o novo arquivo fique estritamente mais novo que o acervo. Quando alvo
    explicito e informado (-ObjectList/-ObjectNames/-ObjectGuids), tambem permite
    reconstruir a copia a partir do acervo mesmo se a frente ja estiver mais nova; isso
    cobre a remediacao de front-textual-fidelity-trim-removal-churn. Excecao: quando o
    mesmo guid tem raiz ou Object/@type divergente, ou o Attribute diverge na assinatura
    de tipo, a copia automatica e bloqueada.

    Resolve o anti-padrao "editar acervo esperando que o pacote pegue": em vez de editar
    o acervo, o agente copia a versão mais recente do acervo para a frente e depois edita
    a copia. O gate 9-FD (Test-GeneXusFrontAcervoDrift.ps1) detecta o drift; este script
    resolve drift temporal e reconstrução textual explicita copiando e bumpando; drift
    de Object/@type por mesmo guid exige decisao humana antes de qualquer autocopia.

    Comportamento por finding do gate 9-FD:
      - front-older-than-acervo: copia do acervo e bumpa lastUpdate (ação primaria)
      - front-equals-acervo: copia do acervo e bumpa lastUpdate (conservative; o agente
        pode querer preservar, mas copiar e bumpar e o caminho seguro para edicoes futuras)
      - front-only-new-object: ignorado (objeto novo, sem homonimo no acervo)
      - front-newer-than-acervo: ignorado na varredura sem alvo explicito; com alvo
        explicito, copia do acervo e bumpa lastUpdate para reconstruir a frente
      - lastupdate-unparseable: ignorado (requer resolucao manual)
      - front-object-type-drift: ignorado (requer decisao humana; nao autocopiar)
      - front-textual-fidelity-trim-removal-churn: usar alvo explicito para reconstruir
        do acervo, bumpar lastUpdate e reaplicar apenas o delta funcional
      - front-textual-fidelity-info: informativo restrito a falha de leitura/decodificação
        UTF-8 comparável após baseline único por GUID; sem ação automatica

    Quando -ObjectList, -ObjectNames ou -ObjectGuids e fornecido, só os objetos listados
    são considerados para copia. Quando omitido, todos os objetos com drift são copiados.
    Se um objeto listado explicitamente ainda não existir na frente, o script faz seed
    inicial desse objeto a partir do acervo. Se o objeto já existir na frente e estiver
    mais novo que o acervo, alvo explicito autoriza reconstruir/sobrescrever a copia
    local para remediar bloqueio textual; use -DryRun quando houver dúvida. Seed nunca
    ocorre sem alvo explicito. Attribute já presente na frente é atualizado sem seletor;
    a seleção explícita, inclusive para seed, usa -ObjectList Attribute:Nome ou -ObjectGuids.

.PARAMETER FrontFolder
    Caminho da pasta da frente (ObjetosGeradosParaImportacaoNaKbNoGenexus/<NomeCurto_GUID_YYYYMMDD>).
    Pre-condicao: a frente deve ter sido aberta por New-GeneXusXpzFront.ps1 (wrapper local
    New-*KbFront.ps1, com -ReuseIfExists para retomar); este script apenas popula uma frente
    existente, nao a cria.

.PARAMETER AcervoFolder
    Caminho da pasta do acervo oficial (ObjetosDaKbEmXml).

.PARAMETER ObjectList
    Nome canonico do contrato de selecao de objeto por nome. Aceita nomes simples
    ou entradas `Tipo:Nome`; o tipo é resolvido no catálogo efetivo e conferido
    por Object/@type (Attribute:Nome seleciona pela raiz <Attribute>, sem @type), sem
    rótulos Export ou interpretação FQN. Nome simples só alcança Object. Quando omitido
    (junto com -ObjectNames/-ObjectGuids), copia todos com
    drift. Para seed inicial, deve identificar um único XML no acervo. Quando o
    objeto já existe na frente, alvo explicito pode sobrescrever a copia mais nova
    para reconstrução textual deliberada.

    Nome simples vazio ou composto apenas por espaços, ou tipo/nome vazio ou
    composto apenas por espaços em entrada tipada, gera selector-invalid/status=fail,
    com exit 0. O filtro permanece ativo e pedidos válidos continuam sendo processados;
    omissão e array vazio preservam a seleção normal, sem aparar nomes válidos.

.PARAMETER ObjectNames
    Seleção literal por nome simples, restrita a Object, sem interpretar Tipo:Nome; mantida
    por retrocompatibilidade. Itens informados por -ObjectNames e -ObjectList são
    combinados.
    Nome vazio ou composto apenas por espaços gera selector-invalid/status=fail,
    com exit 0. O filtro permanece ativo e pedidos válidos continuam sendo processados;
    omissão e array vazio preservam a seleção normal, sem aparar nomes válidos.

.PARAMETER ObjectGuids
    GUIDs de objetos a copiar (opcional). Quando omitido, copia todos com drift.
    Entrada fornecida mas vazia após normalização gera selector-invalid e mantém
    o filtro ativo; não equivale à omissão.
    Para seed inicial, deve identificar um único XML no acervo. Quando o objeto já
    existe na frente, alvo explicito pode sobrescrever a copia mais nova para
    reconstrução textual deliberada.

.PARAMETER FreshnessMarginSeconds
    Margem em segundos aplicada sobre o lastUpdate do acervo ao bumpar. Default: 60.

.PARAMETER ParallelKbRoot
    Raiz para derivar scripts/gx-object-type-catalog.override.json em pedidos tipados.
    Sem raiz/override explícito, somente o catálogo-base é usado.

.PARAMETER CatalogOverridePath
    Override explícito, com precedência sobre ParallelKbRoot. Nomes/GUIDs puros não
    carregam catálogo. Override bloqueado gera finding; falha da base é infraestrutura.

.PARAMETER DryRun
    Mostra o que seria copiado sem gravar. Útil para preview.

.EXAMPLE
    # Refresh por drift: copia do acervo todos os objetos da frente que estiverem mais antigos.
    .\Copy-GeneXusAcervoToFront.ps1 -FrontFolder C:\Kb\ObjetosGeradosParaImportacaoNaKbNoGenexus\GtaP3_c34f_20260528 -AcervoFolder C:\Kb\ObjetosDaKbEmXml

.EXAMPLE
    # Seed inicial: copia objetos específicos do acervo para uma frente em que eles ainda
    # não existem. Seed só ocorre com alvo explicito (-ObjectList/-ObjectNames/-ObjectGuids);
    # sem alvo, nada e semeado e o status pode vir 'not-applicable'/objectsScanned:0 — esperado, não erro.
    # Se um alvo explicito já existir e estiver mais novo na frente, o script pode
    # reconstruir/sobrescrever essa copia; use -DryRun para preview.
    .\Copy-GeneXusAcervoToFront.ps1 -FrontFolder C:\Kb\ObjetosGeradosParaImportacaoNaKbNoGenexus\GtaP3_c34f_20260528 -AcervoFolder C:\Kb\ObjetosDaKbEmXml -ObjectList 'Procedure:PReabastecerEstoque','SDT_Item'
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$FrontFolder,

    [Parameter(Mandatory = $true)]
    [string]$AcervoFolder,

    [string[]]$ObjectNames,

    [string[]]$ObjectList,

    [string[]]$ObjectGuids,

    [string]$ParallelKbRoot,

    [string]$CatalogOverridePath,

    [ValidateRange(1, 3600)]
    [int]$FreshnessMarginSeconds = 60,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$utf8NoBomEncodingSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'Utf8NoBomEncodingSupport.ps1'
if (-not (Test-Path -LiteralPath $utf8NoBomEncodingSupportPath -PathType Leaf)) {
    throw "UTF-8 no-BOM encoding support script not found: $utf8NoBomEncodingSupportPath"
}
. $utf8NoBomEncodingSupportPath

$objectTypeDriftSupportPath = Join-Path (Split-Path -Parent $PSCommandPath) 'GeneXusObjectTypeDriftSupport.ps1'
if (-not (Test-Path -LiteralPath $objectTypeDriftSupportPath -PathType Leaf)) {
    throw "Object type drift support script not found: $objectTypeDriftSupportPath"
}
. $objectTypeDriftSupportPath

function Format-GeneXusLastUpdate {
    param([Parameter(Mandatory = $true)][DateTime]$Value)
    return $Value.ToUniversalTime().ToString(
        "yyyy-MM-dd'T'HH:mm:ss'.0000000Z'",
        [System.Globalization.CultureInfo]::InvariantCulture
    )
}

function Read-ObjectLastUpdateSafe {
    param(
        [Parameter(Mandatory = $true)][System.Xml.XmlElement]$Root
    )
    $raw = $Root.GetAttribute("lastUpdate")
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return $null
    }
    $parsed = [DateTimeOffset]::MinValue
    $ok = [DateTimeOffset]::TryParse(
        $raw,
        [System.Globalization.CultureInfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::AssumeUniversal,
        [ref]$parsed
    )
    if (-not $ok) {
        return $null
    }
    return $parsed.UtcDateTime
}

function New-Finding {
    param(
        [string]$Severity,
        [string]$Code,
        [string]$Message,
        [string]$ObjectName,
        [string]$ObjectGuid,
        [string]$ObjectFile,
        [string]$AcervoFile,
        [string]$Action,
        [string]$FrontLastUpdateBefore,
        [string]$AcervoLastUpdate,
        [string]$FrontLastUpdateAfter
    )
    return [pscustomobject]@{
        severity             = $Severity
        code                 = $Code
        message              = $Message
        objectName           = $ObjectName
        objectGuid           = $ObjectGuid
        objectFile           = $ObjectFile
        acervoFile           = $AcervoFile
        action               = $Action
        frontLastUpdateBefore = $FrontLastUpdateBefore
        acervoLastUpdate     = $AcervoLastUpdate
        frontLastUpdateAfter = $FrontLastUpdateAfter
    }
}

function Get-ObjectMetadata {
    param([string]$XmlPath)
    try {
        [xml]$doc = Get-Content -LiteralPath $XmlPath -Raw -Encoding UTF8
    } catch {
        return $null
    }
    $root = $doc.DocumentElement
    if ($null -eq $root -or $root.LocalName -ne 'Object') { return $null }
    $objType = $root.GetAttribute('type')
    $objName = $root.GetAttribute('name')
    foreach ($prop in $doc.SelectNodes('/Object/Properties/Property')) {
        if ($prop.Name -eq 'Name') { $objName = $prop.Value; break }
    }
    $objGuid = $root.GetAttribute('guid')
    $objFqn = $root.GetAttribute('fullyQualifiedName')
    $lastUpdate = Read-ObjectLastUpdateSafe $root
    return [pscustomobject]@{
        Path          = $XmlPath
        Name          = $objName
        AttributeName = $root.GetAttribute('name')
        TypeGuid      = $objType
        Guid          = $objGuid
        Fqn           = $objFqn
        RootKind      = 'Object'
        LastUpdate    = $lastUpdate
    }
}

$copyAttributeSignaturePropertyNames = @(
    'ATTCUSTOMTYPE',
    'idBasedOn',
    'Length',
    'Decimals',
    'AttMaxLen',
    'AttAvgLen',
    'AttCollection',
    'Signed',
    'idDATEFORMAT'
)

function ConvertTo-CopyCanonicalGuid {
    param([AllowNull()][string]$Value)

    if ([string]::IsNullOrWhiteSpace($Value)) { return '' }
    $parsed = [guid]::Empty
    if ([guid]::TryParse($Value.Trim(), [ref]$parsed)) {
        return $parsed.ToString('D').ToLowerInvariant()
    }
    return (Normalize-GeneXusObjectTypeDriftValue $Value)
}

function Test-ValidNonZeroGuid {
    param([AllowNull()][string]$Value)

    if ([string]::IsNullOrWhiteSpace($Value)) { return $false }
    $parsed = [guid]::Empty
    if (-not [guid]::TryParse($Value.Trim(), [ref]$parsed)) { return $false }
    return ($parsed -ne [guid]::Empty)
}

function Get-CopyAttributeMetadata {
    param([string]$XmlPath)
    try {
        [xml]$doc = Get-Content -LiteralPath $XmlPath -Raw -Encoding UTF8
    } catch {
        return $null
    }
    $root = $doc.DocumentElement
    if ($null -eq $root -or $root.LocalName -ne 'Attribute') { return $null }
    $attrName = $root.GetAttribute('name')
    $attrGuid = $root.GetAttribute('guid')
    $attrFqn = $root.GetAttribute('fullyQualifiedName')
    $lastUpdate = Read-ObjectLastUpdateSafe $root
    return [pscustomobject]@{
        Path          = $XmlPath
        Name          = $attrName
        AttributeName = $attrName
        TypeGuid      = ''
        Guid          = $attrGuid
        Fqn           = $attrFqn
        RootKind      = 'Attribute'
        LastUpdate    = $lastUpdate
    }
}

function Get-CopyAttributeSignature {
    param([string]$XmlPath)
    try {
        [xml]$doc = Get-Content -LiteralPath $XmlPath -Raw -Encoding UTF8
    } catch {
        return $null
    }
    $root = $doc.DocumentElement
    if ($null -eq $root -or $root.LocalName -ne 'Attribute') { return $null }
    $valuesByName = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[string]]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )
    foreach ($property in $root.SelectNodes('./Properties/Property')) {
        $nameNode = $property.SelectSingleNode('./Name')
        if ($null -eq $nameNode) { continue }
        $propertyName = [string]$nameNode.InnerText
        if ($propertyName -notin $copyAttributeSignaturePropertyNames) { continue }
        $valueNode = $property.SelectSingleNode('./Value')
        $propertyValue = if ($null -eq $valueNode) { '' } else { [string]$valueNode.InnerText }
        if (-not $valuesByName.ContainsKey($propertyName)) {
            $valuesByName[$propertyName] = [System.Collections.Generic.List[string]]::new()
        }
        $valuesByName[$propertyName].Add($propertyValue) | Out-Null
    }
    $normalized = [ordered]@{}
    $duplicates = [System.Collections.Generic.List[string]]::new()
    foreach ($fieldName in $copyAttributeSignaturePropertyNames) {
        $rawValue = ''
        if ($valuesByName.ContainsKey($fieldName)) {
            if ($valuesByName[$fieldName].Count -gt 1) {
                $duplicates.Add($fieldName) | Out-Null
            }
            if ($valuesByName[$fieldName].Count -gt 0) {
                $rawValue = $valuesByName[$fieldName][0]
            }
        }
        $normalized[$fieldName] = $rawValue.Trim().ToLowerInvariant()
    }
    return [pscustomobject]@{
        Normalized = $normalized
        Duplicates = @($duplicates)
    }
}

function Get-CopyAttributeSignatureDifferences {
    param(
        [string]$FrontPath,
        [string]$AcervoPath
    )
    $fSig = Get-CopyAttributeSignature -XmlPath $FrontPath
    $aSig = Get-CopyAttributeSignature -XmlPath $AcervoPath
    if ($null -eq $fSig -or $null -eq $aSig) {
        return @('assinatura-ilegivel')
    }
    $diffs = [System.Collections.Generic.List[string]]::new()
    foreach ($dup in @($fSig.Duplicates)) { $diffs.Add("frente-duplicada:$dup") | Out-Null }
    foreach ($dup in @($aSig.Duplicates)) { $diffs.Add("acervo-duplicada:$dup") | Out-Null }
    foreach ($fieldName in $copyAttributeSignaturePropertyNames) {
        if ($fSig.Normalized[$fieldName] -ne $aSig.Normalized[$fieldName]) {
            $diffs.Add($fieldName) | Out-Null
        }
    }
    return @($diffs)
}

# Cache local por execução; nomes explícitos conservam o critério de arquivo-folha.
function Find-AcervoObjectXmlByExplicitTarget {
    param([string]$ObjectName, [string]$ObjectGuid, [string]$TypeGuid, [string]$RootKind = '')
    if (-not [string]::IsNullOrWhiteSpace($ObjectGuid)) {
        $guidMatches = @()
        if ($allAcervoByGuid.ContainsKey($ObjectGuid)) {
            $guidMatches = @($allAcervoByGuid[$ObjectGuid])
        }
        $state = 'not-found'
        $meta = $null
        if ($guidMatches.Count -eq 1) { $state = 'found'; $meta = $guidMatches[0] }
        if ($guidMatches.Count -gt 1) { $state = 'ambiguous' }
        return [pscustomobject]@{ Status = $state; Meta = $meta; Candidates = $guidMatches }
    }
    $sourcePool = if ($RootKind -eq 'Attribute') { $acervoAttrMetas } else { $acervoMetas }
    $matches = @($sourcePool | Where-Object {
        [System.IO.Path]::GetFileName($_.Path) -like "$ObjectName.xml" -and
            $_.Name -eq $ObjectName -and
            ($RootKind -eq 'Attribute' -or [string]::IsNullOrEmpty($TypeGuid) -or (Normalize-GeneXusObjectTypeDriftValue $_.TypeGuid) -eq $TypeGuid)
    })
    $state = 'not-found'
    $meta = $null
    if ($matches.Count -eq 1) { $state = 'found'; $meta = $matches[0] }
    if ($matches.Count -gt 1) { $state = 'ambiguous' }
    [pscustomobject]@{ Status = $state; Meta = $meta; Candidates = $matches }
}

# Contrato próprio do Copy mantido; migração dos campos comuns do 9-FD continua no 999.
function Add-CopyBlock {
    param([string]$Code, [string]$Message, [object]$Meta, [string]$Name = '', [string]$Guid = '', [object]$AcervoMeta)
    $file = ''
    if ($null -ne $Meta) { $Name = $Meta.Name; $Guid = $Meta.Guid; $file = [System.IO.Path]::GetFileName($Meta.Path) }
    $acervoFile = ''
    $frontDate = ''
    $acervoDate = ''
    if ($null -ne $Meta -and $null -ne $Meta.LastUpdate) { $frontDate = Format-GeneXusLastUpdate $Meta.LastUpdate }
    if ($null -ne $AcervoMeta) {
        $acervoFile = [IO.Path]::GetRelativePath($AcervoFolder, $AcervoMeta.Path)
        if ($null -ne $AcervoMeta.LastUpdate) { $acervoDate = Format-GeneXusLastUpdate $AcervoMeta.LastUpdate }
    }
    $script:findings += New-Finding -Severity 'fail' -Code $Code -Message $Message -ObjectName $Name -ObjectGuid $Guid -ObjectFile $file -AcervoFile $acervoFile -Action 'skip' -FrontLastUpdateBefore $frontDate -AcervoLastUpdate $acervoDate
}

function Test-CopyIdentity {
    param([object]$Meta)
    if ($Meta.RootKind -eq 'Attribute') {
        return (Test-ValidNonZeroGuid $Meta.Guid)
    }
    return (-not [string]::IsNullOrWhiteSpace($Meta.Guid) -and -not [string]::IsNullOrWhiteSpace($Meta.TypeGuid))
}

function Test-NameRequest {
    param([object]$Request, [object]$Meta, [switch]$IncludeType)
    if ($Request.RootKind -ne $Meta.RootKind) { return $false }
    return ($Request.Name -eq $Meta.Name -and
        (-not $IncludeType -or $Request.RootKind -eq 'Attribute' -or [string]::IsNullOrEmpty($Request.TypeGuid) -or
            $Request.TypeGuid -eq (Normalize-GeneXusObjectTypeDriftValue $Meta.TypeGuid)))
}

function Copy-AcervoMetaToFront {
    param(
        [Parameter(Mandatory = $true)][pscustomobject]$AcervoMeta,
        [Parameter(Mandatory = $true)][string]$DestinationPath,
        [Parameter(Mandatory = $true)][string]$ActionCode,
        [Parameter(Mandatory = $true)][string]$DryRunCode,
        [Parameter(Mandatory = $true)][string]$MessagePrefix,
        [string]$FrontLastUpdateBefore = ''
    )

    if ($null -eq $AcervoMeta.LastUpdate) {
        $script:findings += New-Finding -Severity 'warn' -Code 'lastupdate-unparseable-skip' `
            -Message "Objeto '$($AcervoMeta.Name)' com lastUpdate do acervo nao parseavel; copia manual necessaria." `
            -ObjectName $AcervoMeta.Name -ObjectGuid $AcervoMeta.Guid `
            -ObjectFile ([System.IO.Path]::GetFileName($DestinationPath)) `
            -AcervoFile ([System.IO.Path]::GetRelativePath($AcervoFolder, $AcervoMeta.Path)) `
            -Action 'skip' `
            -FrontLastUpdateBefore $FrontLastUpdateBefore `
            -AcervoLastUpdate '' `
            -FrontLastUpdateAfter ''
        return
    }

    $aLastStr = Format-GeneXusLastUpdate $AcervoMeta.LastUpdate
    $aRel = [System.IO.Path]::GetRelativePath($AcervoFolder, $AcervoMeta.Path)
    $fRel = [System.IO.Path]::GetRelativePath($FrontFolder, $DestinationPath)

    $utcNow = [DateTime]::UtcNow
    $baseCandidate = $utcNow.AddSeconds($FreshnessMarginSeconds)
    $baselineCandidate = $AcervoMeta.LastUpdate.AddSeconds($FreshnessMarginSeconds)
    if ($baselineCandidate -gt $baseCandidate) {
        $baseCandidate = $baselineCandidate
    }
    $newLastUpdate = Format-GeneXusLastUpdate -Value $baseCandidate

    $regressedVsFront = $false
    if (-not [string]::IsNullOrWhiteSpace($FrontLastUpdateBefore)) {
        $beforeParsed = [DateTimeOffset]::MinValue
        $afterParsed = [DateTimeOffset]::MinValue
        $beforeOk = [DateTimeOffset]::TryParse(
            $FrontLastUpdateBefore,
            [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::AssumeUniversal,
            [ref]$beforeParsed)
        $afterOk = [DateTimeOffset]::TryParse(
            $newLastUpdate,
            [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::AssumeUniversal,
            [ref]$afterParsed)
        if ($beforeOk -and $afterOk -and $afterParsed -lt $beforeParsed) {
            $regressedVsFront = $true
        }
    }

    if ($DryRun) {
        $script:findings += New-Finding -Severity 'info' -Code $DryRunCode `
            -Message "DRY RUN: $MessagePrefix '$($AcervoMeta.Path)' -> '$DestinationPath' e bump lastUpdate de $aLastStr para $newLastUpdate." `
            -ObjectName $AcervoMeta.Name -ObjectGuid $AcervoMeta.Guid `
            -ObjectFile $fRel -AcervoFile $aRel `
            -Action $DryRunCode `
            -FrontLastUpdateBefore $FrontLastUpdateBefore -AcervoLastUpdate $aLastStr -FrontLastUpdateAfter $newLastUpdate
        if ($regressedVsFront) {
            $script:findings += New-Finding -Severity 'warn' -Code 'front-lastupdate-regressed-on-copy' `
                -Message "DRY RUN: objeto '$($AcervoMeta.Name)' teria lastUpdate ($newLastUpdate) anterior ao da frente antes da copia ($FrontLastUpdateBefore)." `
                -ObjectName $AcervoMeta.Name -ObjectGuid $AcervoMeta.Guid `
                -ObjectFile $fRel -AcervoFile $aRel `
                -Action $DryRunCode `
                -FrontLastUpdateBefore $FrontLastUpdateBefore -AcervoLastUpdate $aLastStr -FrontLastUpdateAfter $newLastUpdate
        }
        return
    }

    Copy-Item -LiteralPath $AcervoMeta.Path -Destination $DestinationPath -Force

    $rawText = [System.IO.File]::ReadAllText($DestinationPath)
    $pattern = [regex]::new('lastUpdate="[^"]*"')
    $newText = $pattern.Replace($rawText, "lastUpdate=""$newLastUpdate""", 1)

    $utf8NoBom = (Get-Utf8NoBomEncoding)
    [System.IO.File]::WriteAllText($DestinationPath, $newText, $utf8NoBom)

    $script:findings += New-Finding -Severity 'info' -Code $ActionCode `
        -Message "Objeto '$($AcervoMeta.Name)' $MessagePrefix e bumpado: lastUpdate $aLastStr -> $newLastUpdate." `
        -ObjectName $AcervoMeta.Name -ObjectGuid $AcervoMeta.Guid `
        -ObjectFile $fRel -AcervoFile $aRel `
        -Action $ActionCode `
        -FrontLastUpdateBefore $FrontLastUpdateBefore -AcervoLastUpdate $aLastStr -FrontLastUpdateAfter $newLastUpdate
    if ($regressedVsFront) {
        $script:findings += New-Finding -Severity 'warn' -Code 'front-lastupdate-regressed-on-copy' `
            -Message "Objeto '$($AcervoMeta.Name)' ficou com lastUpdate ($newLastUpdate) anterior ao da frente antes da copia ($FrontLastUpdateBefore)." `
            -ObjectName $AcervoMeta.Name -ObjectGuid $AcervoMeta.Guid `
            -ObjectFile $fRel -AcervoFile $aRel `
            -Action $ActionCode `
            -FrontLastUpdateBefore $FrontLastUpdateBefore -AcervoLastUpdate $aLastStr -FrontLastUpdateAfter $newLastUpdate
    }
}

# Validar parâmetros sem criar uma frente.
if (-not (Test-Path -LiteralPath $FrontFolder -PathType Container)) {
    throw "FRENTE_NAO_ABERTA: FrontFolder nao encontrado ou nao e diretorio: $FrontFolder. A frente deve ser aberta/retomada por New-GeneXusXpzFront.ps1 (wrapper local New-*KbFront.ps1) com -ReuseIfExists antes de popular; nao crie a pasta manualmente."
}
if (-not (Test-Path -LiteralPath $AcervoFolder -PathType Container)) {
    throw "AcervoFolder nao encontrado ou nao e diretorio: $AcervoFolder"
}
$FrontFolder = (Resolve-Path -LiteralPath $FrontFolder).Path
$AcervoFolder = (Resolve-Path -LiteralPath $AcervoFolder).Path
$findings = @()
$nameRequestsProvided = ($null -ne $ObjectNames -and $ObjectNames.Count -gt 0) -or ($null -ne $ObjectList -and $ObjectList.Count -gt 0)
# Presença do filtro é independente da existência de pedidos normalizados válidos.
$guidRequestsProvided = ($null -ne $ObjectGuids -and $ObjectGuids.Count -gt 0)
$guidRequests = @()
foreach ($item in $ObjectGuids) {
    $guid = ConvertTo-CopyCanonicalGuid $item
    if (-not $guid) {
        Add-CopyBlock 'selector-invalid' 'Entrada de ObjectGuids vazia após normalização.'
        continue
    }
    $guidRequests += $guid
}
$explicitTargetsProvided = $nameRequestsProvided -or $guidRequestsProvided
$requests = @()
$catalog = $null
$catalogAttempted = $false
$catalogBlocked = $false
foreach ($source in @('ObjectNames', 'ObjectList')) {
    $items = $ObjectNames
    if ($source -eq 'ObjectList') { $items = $ObjectList }
    foreach ($item in $items) {
        $name = [string]$item
        $typeGuid = ''
        $requestRootKind = 'Object'
        if ($source -eq 'ObjectList' -and $name.Contains(':')) {
            $parts = $name.Split(':', 2)
            $typeName = $parts[0]
            $name = $parts[1]
            if ([string]::IsNullOrWhiteSpace($typeName) -or [string]::IsNullOrWhiteSpace($name)) {
                Add-CopyBlock 'selector-invalid' "Entrada tipada inválida: '$item'." -Name $name
                continue
            }
            if (-not $catalogAttempted) {
                $catalogAttempted = $true
                . (Join-Path $PSScriptRoot 'GeneXusObjectTypeCatalogSupport.ps1')
                # Falha da base é infraestrutura: não a mascarar como falha de override.
                $base = Read-GeneXusObjectTypeCatalogFile (Get-GeneXusObjectTypeCatalogDefaultBasePath)
                if ($base -isnot [pscustomobject] -or
                    $null -eq $base.PSObject.Properties['types'] -or
                    $base.types -isnot [pscustomobject]) {
                    throw 'CATALOGO_BASE_INVALIDO: a base e types devem ser objetos JSON.'
                }
                try {
                    $catalog = (Resolve-GeneXusObjectTypeCatalogPaths -ParallelKbRoot $ParallelKbRoot -CatalogOverridePath $CatalogOverridePath).MergedCatalog
                } catch {
                    if ($_.Exception.Message -notlike 'OVERRIDE_RESOLUTION_BLOCKED:*') { throw }
                    $catalogBlocked = $true
                    Add-CopyBlock 'selector-catalog-override-blocked' $_.Exception.Message
                }
            }
            if ($catalogBlocked) { continue }
            $entries = @($catalog.types.PSObject.Properties | Where-Object { $_.Name -eq $typeName })
            if ($entries.Count -eq 0) {
                $entries = @($catalog.types.PSObject.Properties | Where-Object {
                    (Get-GeneXusCatalogEntryValue $_.Value 'folderName') -eq $typeName
                })
            }
            if ($entries.Count -ne 1) {
                Add-CopyBlock 'selector-type-unknown' "Tipo desconhecido ou alias de pasta ambíguo: '$typeName'." -Name $name
                continue
            }
            $entry = $entries[0].Value
            $entryRootKind = [string](Get-GeneXusCatalogEntryValue $entry 'rootKind')
            if ($entryRootKind -eq 'Attribute') {
                $requestRootKind = 'Attribute'
                $typeGuid = ''
            } else {
                $typeGuid = Normalize-GeneXusObjectTypeDriftValue (Get-GeneXusCatalogEntryValue $entry 'objectTypeGuid')
                if (-not $typeGuid -or $entryRootKind -ne 'Object') {
                    Add-CopyBlock 'selector-type-unsupported' "Tipo não suportado pelo Copy: '$typeName'." -Name $name
                    continue
                }
            }
        }
        if ([string]::IsNullOrWhiteSpace($name)) {
            Add-CopyBlock 'selector-invalid' "Entrada de $source com nome vazio ou composto apenas por espaços." -Name $name
            continue
        }
        $requests += [pscustomobject]@{ Name = $name; TypeGuid = $typeGuid; RootKind = $requestRootKind }
    }
}

$frontXmls = @(Get-ChildItem -LiteralPath $FrontFolder -File -Filter '*.xml')
$frontMetas = @()
$frontAttrMetas = @()
foreach ($file in $frontXmls) {
    $objMeta = Get-ObjectMetadata $file.FullName
    if ($null -ne $objMeta) { $frontMetas += $objMeta; continue }
    $attrMeta = Get-CopyAttributeMetadata $file.FullName
    if ($null -ne $attrMeta) { $frontAttrMetas += $attrMeta }
}
$frontAllMetas = @($frontMetas) + @($frontAttrMetas)
# Ocupação física independe da leitura XML. Reserva em DryRun e execução é a mesma.
$reservedDestinations = [System.Collections.Generic.Dictionary[string,string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($file in $frontXmls) { $reservedDestinations[$file.FullName] = 'physical' }
$existingFrontByGuid = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([System.StringComparer]::Ordinal)
foreach ($meta in $frontAllMetas) {
    $key = ConvertTo-CopyCanonicalGuid $meta.Guid
    if ($key) {
        if (-not $existingFrontByGuid.ContainsKey($key)) {
            $existingFrontByGuid[$key] = [System.Collections.Generic.List[object]]::new()
        }
        $existingFrontByGuid[$key].Add($meta) | Out-Null
    }
}
$acervoMetas = @()
$acervoAttrMetas = @()
$allAcervoByGuid = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([System.StringComparer]::Ordinal)
if ((($frontMetas.Count -gt 0 -or $frontAttrMetas.Count -gt 0) -and -not $explicitTargetsProvided) -or $requests.Count -gt 0 -or $guidRequests.Count -gt 0) {
    foreach ($acervoFile in @(Get-ChildItem -LiteralPath $AcervoFolder -Recurse -File -Filter '*.xml' | Sort-Object FullName)) {
        $aObj = Get-ObjectMetadata $acervoFile.FullName
        if ($null -ne $aObj) {
            $acervoMetas += $aObj
            $aKey = ConvertTo-CopyCanonicalGuid $aObj.Guid
            if ($aKey) {
                if (-not $allAcervoByGuid.ContainsKey($aKey)) { $allAcervoByGuid[$aKey] = [System.Collections.Generic.List[object]]::new() }
                $allAcervoByGuid[$aKey].Add($aObj) | Out-Null
            }
            continue
        }
        $aAttr = Get-CopyAttributeMetadata $acervoFile.FullName
        if ($null -ne $aAttr) {
            $acervoAttrMetas += $aAttr
            $aKey = ConvertTo-CopyCanonicalGuid $aAttr.Guid
            if ($aKey) {
                if (-not $allAcervoByGuid.ContainsKey($aKey)) { $allAcervoByGuid[$aKey] = [System.Collections.Generic.List[object]]::new() }
                $allAcervoByGuid[$aKey].Add($aAttr) | Out-Null
            }
        }
    }
}

foreach ($fMeta in $frontAllMetas) {
    if ($nameRequestsProvided -and @($requests | Where-Object { Test-NameRequest $_ $fMeta }).Count -eq 0) { continue }
    $key = ConvertTo-CopyCanonicalGuid $fMeta.Guid
    if ($guidRequestsProvided -and $key -notin $guidRequests) { continue }
    if ($key -and $existingFrontByGuid.ContainsKey($key) -and $existingFrontByGuid[$key].Count -gt 1) {
        Add-CopyBlock 'front-acervo-guid-ambiguous-skip' "GUID duplicado na frente; nenhuma contraparte sobrescrita: '$key'." $fMeta
        continue
    }
    $matches = @()
    if ($key -and $allAcervoByGuid.ContainsKey($key)) { $matches = @($allAcervoByGuid[$key]) }
    if ($matches.Count -gt 1) {
        Add-CopyBlock 'front-acervo-guid-ambiguous-skip' "GUID duplicado no acervo; nenhuma contraparte escolhida: '$key'." $fMeta
        continue
    }
    $aMeta = $null
    if ($matches.Count -eq 1) {
        $aMeta = $matches[0]
        if (-not (Test-CopyIdentity $fMeta) -or -not (Test-CopyIdentity $aMeta)) {
            Add-CopyBlock 'copy-identity-incomplete-skip' 'Identidade incompleta impede sobrescrita.' $fMeta
            continue
        }
        if ($fMeta.RootKind -ne $aMeta.RootKind) {
            Add-CopyBlock 'front-object-type-drift-skip' "Mesmo GUID com RootKind divergente (frente='$($fMeta.RootKind)', acervo='$($aMeta.RootKind)'); decisão humana requerida." $fMeta -AcervoMeta $aMeta
            continue
        }
        if ($fMeta.RootKind -eq 'Object' -and (Normalize-GeneXusObjectTypeDriftValue $fMeta.TypeGuid) -ne (Normalize-GeneXusObjectTypeDriftValue $aMeta.TypeGuid)) {
            Add-CopyBlock 'front-object-type-drift-skip' "Mesmo GUID com Object/@type divergente (frente='$($fMeta.TypeGuid)', acervo='$($aMeta.TypeGuid)'); decisão humana requerida." $fMeta -AcervoMeta $aMeta
            continue
        }
    }
    # Tipo restringe TODOS os existentes, mas nunca apaga um bloqueio por identidade.
    if ($nameRequestsProvided -and @($requests | Where-Object { Test-NameRequest $_ $fMeta -IncludeType }).Count -eq 0) { continue }
    if ($null -eq $aMeta) {
        # Classificação legada: arquivo-folha + atributo name/FQN, no indice do mesmo RootKind.
        $homonymPool = if ($fMeta.RootKind -eq 'Attribute') { $acervoAttrMetas } else { $acervoMetas }
        $homonyms = @($homonymPool | Where-Object {
            ([System.IO.Path]::GetFileName($_.Path) -like "$($fMeta.Name).xml" -or
                ($fMeta.Fqn -and [System.IO.Path]::GetFileName($_.Path) -like "$($fMeta.Fqn).xml")) -and
            ($_.AttributeName -eq $fMeta.Name -or ($fMeta.Fqn -and $_.Fqn -eq $fMeta.Fqn))
        })
        if (-not (Test-CopyIdentity $fMeta)) {
            if ($explicitTargetsProvided -or $homonyms.Count -gt 0) { Add-CopyBlock 'copy-identity-incomplete-skip' 'Identidade da frente incompleta; preservar.' $fMeta }
            continue
        }
        if ($fMeta.RootKind -eq 'Attribute') {
            $sameType = @($homonyms)
        } else {
            $sameType = @($homonyms | Where-Object { (Normalize-GeneXusObjectTypeDriftValue $_.TypeGuid) -eq (Normalize-GeneXusObjectTypeDriftValue $fMeta.TypeGuid) })
        }
        if ($sameType.Count -gt 0) {
            Add-CopyBlock 'front-object-identity-conflict-skip' 'Homônimo do mesmo tipo com outro GUID; preservar.' $fMeta
        } elseif (@($homonyms | Where-Object { -not (Test-CopyIdentity $_) }).Count -gt 0) {
            Add-CopyBlock 'copy-identity-incomplete-skip' 'Homônimo com identidade incompleta; preservar.' $fMeta
        }
        continue
    }
    if ($null -eq $fMeta.LastUpdate -or $null -eq $aMeta.LastUpdate) {
        $findings += New-Finding -Severity 'warn' -Code 'lastupdate-unparseable-skip' -Message 'lastUpdate não parseável; cópia manual necessária.' -ObjectName $fMeta.Name -ObjectGuid $fMeta.Guid -Action 'skip'
        continue
    }
    if ($fMeta.LastUpdate -gt $aMeta.LastUpdate -and -not $explicitTargetsProvided) { continue }
    if ($fMeta.RootKind -eq 'Attribute') {
        $attrSigDiffs = @(Get-CopyAttributeSignatureDifferences -FrontPath $fMeta.Path -AcervoPath $aMeta.Path)
        if ($attrSigDiffs.Count -gt 0) {
            Add-CopyBlock 'front-attribute-type-signature-drift-skip' ("Attribute '{0}' com assinatura divergente do acervo ({1}); decisão humana requerida antes de copiar/bumpar." -f $fMeta.Name, ($attrSigDiffs -join ', ')) $fMeta -AcervoMeta $aMeta
            continue
        }
    }
    Copy-AcervoMetaToFront -AcervoMeta $aMeta -DestinationPath $fMeta.Path -ActionCode 'copied-and-bumped' -DryRunCode 'dry-run-copy' -MessagePrefix 'copiado do acervo' -FrontLastUpdateBefore (Format-GeneXusLastUpdate $fMeta.LastUpdate)
}

# Pedido simples atendido por nome efetivo; tipado atendido só por nome E tipo/RootKind.
# Atendimento precede interseção por GUID. Presença por GUID é independente do nome.
$seedRequests = @()
foreach ($request in $requests) {
    if (@($frontAllMetas | Where-Object { Test-NameRequest $request $_ -IncludeType }).Count -gt 0) { continue }
    $seedRequests += [pscustomobject]@{ Name = $request.Name; Guid = ''; TypeGuid = $request.TypeGuid; RootKind = $request.RootKind }
}
foreach ($guid in $guidRequests) {
    if ($existingFrontByGuid.ContainsKey($guid)) { continue }
    $seedRequests += [pscustomobject]@{ Name = ''; Guid = $guid; TypeGuid = ''; RootKind = '' }
}
$seededKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($request in $seedRequests) {
    $lookup = Find-AcervoObjectXmlByExplicitTarget -ObjectName $request.Name -ObjectGuid $request.Guid -TypeGuid $request.TypeGuid -RootKind $request.RootKind
    if ($lookup.Status -ne 'found') {
        $code = 'seed-target-not-found'
        if ($lookup.Status -eq 'ambiguous') { $code = 'seed-target-ambiguous' }
        $paths = @($lookup.Candidates | ForEach-Object { [System.IO.Path]::GetRelativePath($AcervoFolder, $_.Path) })
        Add-CopyBlock $code "Alvo '$($request.Name)$($request.Guid)': $($lookup.Status). $($paths -join ', ')" -Name $request.Name -Guid $request.Guid
        continue
    }
    $seedMeta = $lookup.Meta
    $key = ConvertTo-CopyCanonicalGuid $seedMeta.Guid
    if (-not (Test-CopyIdentity $seedMeta)) {
        Add-CopyBlock 'copy-identity-incomplete-skip' 'Identidade do acervo incompleta; seed bloqueado.' $seedMeta
        continue
    }
    if ($key -and $allAcervoByGuid.ContainsKey($key) -and $allAcervoByGuid[$key].Count -gt 1) {
        Add-CopyBlock 'seed-target-ambiguous' "GUID do alvo duplicado no acervo: '$key'." $seedMeta
        continue
    }
    if ($key -and $existingFrontByGuid.ContainsKey($key)) {
        $frontOccupants = @($existingFrontByGuid[$key])
        $mismatchOccupant = @($frontOccupants | Where-Object { $_.RootKind -ne $seedMeta.RootKind } | Select-Object -First 1)
        if ($mismatchOccupant.Count -gt 0) {
            Add-CopyBlock 'front-object-type-drift-skip' "Mesmo GUID com RootKind divergente (frente='$($mismatchOccupant[0].RootKind)', acervo='$($seedMeta.RootKind)'); decisão humana requerida." $mismatchOccupant[0] -AcervoMeta $seedMeta
        }
        continue
    }
    # Diagnósticos de cada pedido precedem deduplicação de ações.
    if ($seededKeys.Contains($key)) { continue }
    $destination = [System.IO.Path]::GetFullPath((Join-Path $FrontFolder ([System.IO.Path]::GetFileName($seedMeta.Path))))
    if ($reservedDestinations.ContainsKey($destination) -or (Test-Path -LiteralPath $destination)) {
        Add-CopyBlock 'seed-destination-exists' "Destino ocupado/reservado: '$destination'." $seedMeta
        continue
    }
    if ($null -ne $seedMeta.LastUpdate) {
        $reservedDestinations[$destination] = $key
        [void]$seededKeys.Add($key)
    }
    Copy-AcervoMetaToFront -AcervoMeta $seedMeta -DestinationPath $destination -ActionCode 'seeded-and-bumped' -DryRunCode 'dry-run-seed' -MessagePrefix 'semeado do acervo'
}

$status = 'pass'
if (@($findings | Where-Object { $_.severity -eq 'fail' }).Count -gt 0) { $status = 'fail' }
elseif ($frontXmls.Count -eq 0 -and -not $explicitTargetsProvided) { $status = 'not-applicable' }
[pscustomobject]@{
    status = $status
    frontFolder = $FrontFolder
    acervoFolder = $AcervoFolder
    dryRun = $DryRun.IsPresent
    objectsScanned = $frontMetas.Count
    attributesScanned = $frontAttrMetas.Count
    findings = @($findings)
} | ConvertTo-Json -Depth 10
