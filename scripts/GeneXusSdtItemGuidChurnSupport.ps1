#requires -Version 7.4

Set-StrictMode -Version Latest

function ConvertTo-GeneXusSdtIdentityGuid {
    param([AllowNull()][string]$Value)

    if ([string]::IsNullOrWhiteSpace($Value)) { return '' }
    $parsed = [guid]::Empty
    if (-not [guid]::TryParse($Value.Trim(), [ref]$parsed) -or $parsed -eq [guid]::Empty) { return '' }
    return $parsed.ToString('D').ToLowerInvariant()
}

function Get-GeneXusSdtIdentityElementKey {
    param(
        [AllowEmptyString()][string]$GroupPath,
        [Parameter(Mandatory = $true)][string]$ElementKind,
        [Parameter(Mandatory = $true)][string]$ElementName
    )
    return ConvertTo-Json -InputObject @([string]$GroupPath, [string]$ElementKind, [string]$ElementName) -Compress
}

function Get-GeneXusSdtItemGuidChurnChangeKey {
    param(
        [Parameter(Mandatory = $true)][string]$ObjectGuid,
        [Parameter(Mandatory = $true)][string]$ElementKind,
        [AllowEmptyString()][string]$GroupPath,
        [Parameter(Mandatory = $true)][string]$ElementName,
        [Parameter(Mandatory = $true)][string]$OldGuid,
        [Parameter(Mandatory = $true)][string]$NewGuid
    )
    return ConvertTo-Json -InputObject @(
        [string]$ObjectGuid,
        [string]$ElementKind,
        [string]$GroupPath,
        [string]$ElementName,
        [string]$OldGuid,
        [string]$NewGuid
    ) -Compress
}

function Add-GeneXusSdtIdentityElement {
    param(
        [AllowEmptyString()][Parameter(Mandatory = $true)][string]$GroupPath,
        [Parameter(Mandatory = $true)][string]$ElementKind,
        [AllowNull()][string]$ElementName,
        [AllowNull()][string]$GuidRaw,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$Elements,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$InvalidElements,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$DuplicateKeys,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.Dictionary[string, object]]$ByKey
    )

    $name = if ($null -eq $ElementName) { '' } else { $ElementName }
    $displayPath = if ([string]::IsNullOrEmpty($GroupPath)) { $name } else { "$GroupPath/$name" }
    if ([string]::IsNullOrWhiteSpace($name)) {
        $InvalidElements.Add([pscustomobject]@{
            groupPath = $GroupPath
            elementKind = $ElementKind
            elementPath = $displayPath
            reason = 'elementName ausente'
        }) | Out-Null
        return
    }

    $guidNorm = ConvertTo-GeneXusSdtIdentityGuid -Value $GuidRaw
    if ([string]::IsNullOrWhiteSpace($guidNorm)) {
        $InvalidElements.Add([pscustomobject]@{
            groupPath = $GroupPath
            elementKind = $ElementKind
            elementName = $name
            elementPath = $displayPath
            reason = 'guid ausente, invalido ou zero'
        }) | Out-Null
        return
    }

    $entry = [pscustomobject]@{
        GroupPath = $GroupPath
        ElementKind = $ElementKind
        ElementName = $name
        ElementPath = $displayPath
        Guid = $guidNorm
    }
    $key = Get-GeneXusSdtIdentityElementKey -GroupPath $GroupPath -ElementKind $ElementKind -ElementName $name
    if ($ByKey.ContainsKey($key)) {
        $DuplicateKeys.Add([pscustomobject]@{
            groupPath = $GroupPath
            elementKind = $ElementKind
            elementName = $name
            elementPath = $displayPath
            firstGuid = [string]$ByKey[$key].Guid
            duplicateGuid = $guidNorm
        }) | Out-Null
        return
    }
    $ByKey.Add($key, $entry)
    $Elements.Add($entry) | Out-Null
}

function Add-GeneXusSdtLevelToIdentityMap {
    param(
        [Parameter(Mandatory = $true)][System.Xml.XmlElement]$LevelElement,
        [AllowEmptyCollection()][string[]]$GroupPathSegments = @(),
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$Elements,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$InvalidElements,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$DuplicateKeys,
        [AllowEmptyCollection()][Parameter(Mandatory = $true)][System.Collections.Generic.Dictionary[string, object]]$ByKey
    )

    $groupPath = (@($GroupPathSegments) -join '/')
    $levelName = [string]$LevelElement.GetAttribute('Name')
    if ([string]::IsNullOrWhiteSpace($levelName)) {
        $levelName = [string]$LevelElement.GetAttribute('name')
    }

    foreach ($childNode in $LevelElement.ChildNodes) {
        if ($childNode.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
        $child = [System.Xml.XmlElement]$childNode
        $localName = $child.LocalName
        if ($localName -ceq 'LevelInfo') {
            $name = [string]$child.GetAttribute('name')
            if ([string]::IsNullOrWhiteSpace($name)) { $name = $levelName }
            Add-GeneXusSdtIdentityElement `
                -GroupPath $groupPath `
                -ElementKind 'LevelInfo' `
                -ElementName $name `
                -GuidRaw ([string]$child.GetAttribute('guid')) `
                -Elements $Elements `
                -InvalidElements $InvalidElements `
                -DuplicateKeys $DuplicateKeys `
                -ByKey $ByKey
        } elseif ($localName -ceq 'Item') {
            Add-GeneXusSdtIdentityElement `
                -GroupPath $groupPath `
                -ElementKind 'Item' `
                -ElementName ([string]$child.GetAttribute('name')) `
                -GuidRaw ([string]$child.GetAttribute('guid')) `
                -Elements $Elements `
                -InvalidElements $InvalidElements `
                -DuplicateKeys $DuplicateKeys `
                -ByKey $ByKey
        } elseif ($localName -ceq 'Level') {
            $nestedName = [string]$child.GetAttribute('Name')
            if ([string]::IsNullOrWhiteSpace($nestedName)) {
                $nestedName = [string]$child.GetAttribute('name')
            }
            $nextSegments = @($GroupPathSegments) + @($nestedName)
            Add-GeneXusSdtLevelToIdentityMap `
                -LevelElement $child `
                -GroupPathSegments ([string[]]$nextSegments) `
                -Elements $Elements `
                -InvalidElements $InvalidElements `
                -DuplicateKeys $DuplicateKeys `
                -ByKey $ByKey
        }
    }
}

function Get-GeneXusSdtIdentityMapFromRootElement {
    param([Parameter(Mandatory = $true)][System.Xml.XmlElement]$Root)

    $elements = New-Object System.Collections.Generic.List[object]
    $invalidElements = New-Object System.Collections.Generic.List[object]
    $duplicateKeys = New-Object System.Collections.Generic.List[object]
    $byKey = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    $hasStructure = $false

    foreach ($partNode in $Root.ChildNodes) {
        if ($partNode.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
        $part = [System.Xml.XmlElement]$partNode
        if ($part.LocalName -cne 'Part') { continue }
        foreach ($levelNode in $part.ChildNodes) {
            if ($levelNode.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
            $level = [System.Xml.XmlElement]$levelNode
            if ($level.LocalName -cne 'Level') { continue }
            $hasStructure = $true
            Add-GeneXusSdtLevelToIdentityMap `
                -LevelElement $level `
                -GroupPathSegments @() `
                -Elements $elements `
                -InvalidElements $invalidElements `
                -DuplicateKeys $duplicateKeys `
                -ByKey $byKey
        }
    }

    return [pscustomobject]@{
        HasStructure = $hasStructure
        Elements = @($elements.ToArray())
        InvalidElements = @($invalidElements.ToArray())
        DuplicateKeys = @($duplicateKeys.ToArray())
        ByKey = $byKey
    }
}

function Get-GeneXusSdtIdentityMapFromFile {
    param([Parameter(Mandatory = $true)][string]$FilePath)

    $document = New-Object System.Xml.XmlDocument
    $document.PreserveWhitespace = $false
    $document.Load($FilePath)
    $root = $document.DocumentElement
    if ($null -eq $root -or $root.LocalName -cne 'Object') {
        throw "arquivo '$FilePath' nao tem elemento raiz Object"
    }
    return Get-GeneXusSdtIdentityMapFromRootElement -Root $root
}

function Compare-GeneXusSdtIdentityMaps {
    param(
        [Parameter(Mandatory = $true)]$BaselineMap,
        [Parameter(Mandatory = $true)]$IncomingMap,
        [Parameter(Mandatory = $true)][string]$ObjectGuid,
        [Parameter(Mandatory = $true)][string]$ObjectName,
        [AllowEmptyString()][string]$BaselineObjectName = '',
        [AllowEmptyString()][string]$BaselineFilePath = ''
    )

    $findings = New-Object System.Collections.Generic.List[object]
    $comparedElements = 0
    $newElements = 0
    $removedElements = 0

    foreach ($incomingElement in @($IncomingMap.Elements)) {
        $key = Get-GeneXusSdtIdentityElementKey `
            -GroupPath ([string]$incomingElement.GroupPath) `
            -ElementKind ([string]$incomingElement.ElementKind) `
            -ElementName ([string]$incomingElement.ElementName)
        if ($BaselineMap.ByKey.ContainsKey($key)) {
            $comparedElements++
            $baselineElement = $BaselineMap.ByKey[$key]
            if (-not [string]::Equals([string]$baselineElement.Guid, [string]$incomingElement.Guid, [System.StringComparison]::Ordinal)) {
                $findings.Add([pscustomobject]@{
                    Code = 'sdt-item-guid-churn'
                    FolderType = 'SDT'
                    ObjectGuid = $ObjectGuid
                    ObjectName = $ObjectName
                    BaselineObjectName = $BaselineObjectName
                    ElementKind = [string]$incomingElement.ElementKind
                    GroupPath = [string]$incomingElement.GroupPath
                    ElementName = [string]$incomingElement.ElementName
                    ElementPath = [string]$incomingElement.ElementPath
                    OldGuid = [string]$baselineElement.Guid
                    NewGuid = [string]$incomingElement.Guid
                    BaselineFilePath = $BaselineFilePath
                }) | Out-Null
            }
        } else {
            $newElements++
        }
    }

    foreach ($baselineElement in @($BaselineMap.Elements)) {
        $key = Get-GeneXusSdtIdentityElementKey `
            -GroupPath ([string]$baselineElement.GroupPath) `
            -ElementKind ([string]$baselineElement.ElementKind) `
            -ElementName ([string]$baselineElement.ElementName)
        if (-not $IncomingMap.ByKey.ContainsKey($key)) {
            $removedElements++
        }
    }

    return [pscustomobject]@{
        Findings = @($findings.ToArray())
        ComparedElements = $comparedElements
        NewElements = $newElements
        RemovedElements = $removedElements
    }
}

function Read-GeneXusSdtItemGuidChurnApprovals {
    param(
        [AllowNull()][string]$Path,
        [bool]$WasSupplied = $false
    )

    if (-not $WasSupplied) {
        return [pscustomobject]@{ valid = $true; approvals = @(); reason = '' }
    }
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'caminho de autorizacoes vazio' }
    }
    $resolvedPath = $Path
    try {
        # Resolve pela localização do PowerShell; Test-Path/ReadAllBytes
        # usam raízes diferentes quando CWD do processo diverge do PS.
        $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    } catch {
        return [pscustomobject]@{ valid = $false; approvals = @(); reason = "caminho de autorizacoes invalido: $($_.Exception.Message)" }
    }
    if (-not (Test-Path -LiteralPath $resolvedPath -PathType Leaf)) {
        return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'arquivo de autorizacoes nao encontrado' }
    }

    $document = $null
    try {
        $bytes = [System.IO.File]::ReadAllBytes($resolvedPath)
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'JSON de autorizacoes deve ser UTF-8 sem BOM' }
        }
        $text = [System.Text.UTF8Encoding]::new($false, $true).GetString($bytes)
        $document = [System.Text.Json.JsonDocument]::Parse($text)
    } catch {
        if ($null -ne $document) { $document.Dispose() }
        return [pscustomobject]@{ valid = $false; approvals = @(); reason = "JSON de autorizacoes ilegivel ou invalido: $($_.Exception.Message)" }
    }

    try {
        $root = $document.RootElement
        if ($root.ValueKind -ne [System.Text.Json.JsonValueKind]::Object) {
            return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'raiz do JSON de autorizacoes deve ser objeto' }
        }
        $rootProperties = [System.Collections.Generic.Dictionary[string, System.Text.Json.JsonElement]]::new([System.StringComparer]::Ordinal)
        foreach ($entry in $root.EnumerateObject()) {
            if ($rootProperties.ContainsKey($entry.Name)) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = "campo raiz duplicado: $($entry.Name)" }
            }
            $rootProperties.Add($entry.Name, $entry.Value)
        }
        $rootAllowed = @('kind', 'schemaVersion', 'changes')
        foreach ($key in $rootProperties.Keys) {
            if ($key -cnotin $rootAllowed) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = "campo raiz nao reconhecido: $key" }
            }
        }
        if (-not $rootProperties.ContainsKey('kind') -or $rootProperties['kind'].ValueKind -ne [System.Text.Json.JsonValueKind]::String -or $rootProperties['kind'].GetString() -cne 'sdt-item-guid-churn-approvals') {
            return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'kind deve ser sdt-item-guid-churn-approvals' }
        }
        $schemaVersion = 0
        if (-not $rootProperties.ContainsKey('schemaVersion') -or $rootProperties['schemaVersion'].ValueKind -ne [System.Text.Json.JsonValueKind]::Number -or -not $rootProperties['schemaVersion'].TryGetInt32([ref]$schemaVersion) -or $schemaVersion -ne 1) {
            return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'schemaVersion deve ser 1' }
        }
        if (-not $rootProperties.ContainsKey('changes') -or $rootProperties['changes'].ValueKind -ne [System.Text.Json.JsonValueKind]::Array) {
            return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'changes deve ser um array' }
        }

        $required = @('objectGuid', 'elementKind', 'groupPath', 'elementName', 'oldGuid', 'newGuid')
        $approvals = New-Object System.Collections.Generic.List[object]
        $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
        foreach ($item in $rootProperties['changes'].EnumerateArray()) {
            if ($item.ValueKind -ne [System.Text.Json.JsonValueKind]::Object) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'cada autorizacao deve ser objeto' }
            }
            $fields = [System.Collections.Generic.Dictionary[string, System.Text.Json.JsonElement]]::new([System.StringComparer]::Ordinal)
            foreach ($entry in $item.EnumerateObject()) {
                if ($fields.ContainsKey($entry.Name)) {
                    return [pscustomobject]@{ valid = $false; approvals = @(); reason = "campo de autorizacao duplicado: $($entry.Name)" }
                }
                if ($entry.Name -cnotin $required) {
                    return [pscustomobject]@{ valid = $false; approvals = @(); reason = "campo de autorizacao nao reconhecido: $($entry.Name)" }
                }
                $fields.Add($entry.Name, $entry.Value)
            }
            foreach ($name in $required) {
                if (-not $fields.ContainsKey($name)) {
                    return [pscustomobject]@{ valid = $false; approvals = @(); reason = "campo obrigatorio ausente: $name" }
                }
                if ($fields[$name].ValueKind -ne [System.Text.Json.JsonValueKind]::String) {
                    return [pscustomobject]@{ valid = $false; approvals = @(); reason = "$name deve ser string" }
                }
            }

            $objectGuid = ConvertTo-GeneXusSdtIdentityGuid -Value $fields['objectGuid'].GetString()
            if ([string]::IsNullOrWhiteSpace($objectGuid)) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'objectGuid invalido ou zero' }
            }
            $elementKind = [string]$fields['elementKind'].GetString()
            if ($elementKind -cnotin @('Item', 'LevelInfo')) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'elementKind deve ser Item ou LevelInfo' }
            }
            $groupPath = [string]$fields['groupPath'].GetString()
            $elementName = [string]$fields['elementName'].GetString()
            if ([string]::IsNullOrWhiteSpace($elementName)) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'elementName nao pode ser vazio' }
            }
            $oldGuid = ConvertTo-GeneXusSdtIdentityGuid -Value $fields['oldGuid'].GetString()
            $newGuid = ConvertTo-GeneXusSdtIdentityGuid -Value $fields['newGuid'].GetString()
            if ([string]::IsNullOrWhiteSpace($oldGuid) -or [string]::IsNullOrWhiteSpace($newGuid)) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'oldGuid e newGuid devem ser GUIDs validos e nao zero' }
            }
            if ([string]::Equals($oldGuid, $newGuid, [System.StringComparison]::Ordinal)) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'oldGuid e newGuid nao podem ser iguais' }
            }

            $approval = [pscustomobject]@{
                objectGuid = $objectGuid
                elementKind = $elementKind
                groupPath = $groupPath
                elementName = $elementName
                oldGuid = $oldGuid
                newGuid = $newGuid
            }
            $key = Get-GeneXusSdtItemGuidChurnChangeKey `
                -ObjectGuid $objectGuid `
                -ElementKind $elementKind `
                -GroupPath $groupPath `
                -ElementName $elementName `
                -OldGuid $oldGuid `
                -NewGuid $newGuid
            if (-not $seen.Add($key)) {
                return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'autorizacao duplicada' }
            }
            $approvals.Add($approval) | Out-Null
        }
        return [pscustomobject]@{ valid = $true; approvals = @($approvals.ToArray()); reason = '' }
    } catch {
        return [pscustomobject]@{ valid = $false; approvals = @(); reason = "estrutura do JSON de autorizacoes invalida: $($_.Exception.Message)" }
    } finally {
        if ($null -ne $document) { $document.Dispose() }
    }
}

function Compare-GeneXusSdtItemGuidChurnWithApprovals {
    param(
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [AllowEmptyCollection()][object[]]$Approvals = @()
    )

    $approved = New-Object System.Collections.Generic.List[object]
    $unapproved = New-Object System.Collections.Generic.List[object]
    $unmatched = New-Object System.Collections.Generic.List[object]
    $findingByKey = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    $findingKeys = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)

    foreach ($finding in @($Findings)) {
        $key = Get-GeneXusSdtItemGuidChurnChangeKey `
            -ObjectGuid ([string]$finding.ObjectGuid) `
            -ElementKind ([string]$finding.ElementKind) `
            -GroupPath ([string]$finding.GroupPath) `
            -ElementName ([string]$finding.ElementName) `
            -OldGuid ([string]$finding.OldGuid) `
            -NewGuid ([string]$finding.NewGuid)
        [void]$findingKeys.Add($key)
        if (-not $findingByKey.ContainsKey($key)) {
            $findingByKey.Add($key, $finding)
        }
    }

    $approvedKeys = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($approval in @($Approvals)) {
        $key = Get-GeneXusSdtItemGuidChurnChangeKey `
            -ObjectGuid ([string]$approval.objectGuid) `
            -ElementKind ([string]$approval.elementKind) `
            -GroupPath ([string]$approval.groupPath) `
            -ElementName ([string]$approval.elementName) `
            -OldGuid ([string]$approval.oldGuid) `
            -NewGuid ([string]$approval.newGuid)
        if (-not $findingKeys.Contains($key)) {
            $unmatched.Add($approval) | Out-Null
            continue
        }
        if ($approvedKeys.Add($key)) {
            $approved.Add($findingByKey[$key]) | Out-Null
        }
    }

    foreach ($finding in @($Findings)) {
        $key = Get-GeneXusSdtItemGuidChurnChangeKey `
            -ObjectGuid ([string]$finding.ObjectGuid) `
            -ElementKind ([string]$finding.ElementKind) `
            -GroupPath ([string]$finding.GroupPath) `
            -ElementName ([string]$finding.ElementName) `
            -OldGuid ([string]$finding.OldGuid) `
            -NewGuid ([string]$finding.NewGuid)
        if (-not $approvedKeys.Contains($key)) {
            $unapproved.Add($finding) | Out-Null
        }
    }

    return [pscustomobject]@{
        ApprovedFindings = @($approved.ToArray())
        UnapprovedFindings = @($unapproved.ToArray())
        UnmatchedApprovals = @($unmatched.ToArray())
    }
}

function Test-GeneXusSdtFrontAcervoIdentity {
    param(
        [AllowEmptyCollection()][string[]]$FrontXmlPaths = @(),
        [Parameter(Mandatory = $true)][string]$AcervoRootPath,
        [AllowNull()][string]$ApprovedSdtItemGuidChurnPath = $null,
        [bool]$ApprovalPathSupplied = $false
    )

    $sdtTypeGuid = '447527b5-9210-4523-898b-5dccb17be60a'
    $legacyDataSource = 'gx-legacy-export'
    $issues = New-Object System.Collections.Generic.List[object]
    $findings = New-Object System.Collections.Generic.List[object]
    $baselineEntries = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([System.StringComparer]::Ordinal)
    $baselineIndexBuilt = $false
    $evaluatedObjects = 0
    $comparedElements = 0
    $newElements = 0
    $removedElements = 0
    $seenObjectGuids = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)

    foreach ($frontPath in @($FrontXmlPaths)) {
        if ([string]::IsNullOrWhiteSpace([string]$frontPath)) { continue }
        $doc = $null
        try {
            $doc = New-Object System.Xml.XmlDocument
            $doc.PreserveWhitespace = $false
            # XmlDocument.Load resolve caminho relativo pelo diretório do
            # processo; os demais consumidores (Get-Content/Test-Path)
            # resolvem pela localização do PowerShell. Resolver pela sessão
            # mantém o mesmo arquivo nos dois mecanismos quando divergem.
            $resolvedFrontPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath([string]$frontPath)
            $doc.Load($resolvedFrontPath)
        } catch {
            # Arquivo ilegivel fica sob a validacao existente do gate/envelope; aqui nao ha SDT a comparar.
            continue
        }
        $root = $doc.DocumentElement
        if ($null -eq $root -or $root.LocalName -cne 'Object') { continue }

        $dataSource = [string]$root.GetAttribute('dataSource')
        $hasDirectLegacyPayload = $false
        foreach ($child in $root.ChildNodes) {
            if ($child.NodeType -eq [System.Xml.XmlNodeType]::Element -and $child.LocalName -eq 'GxLegacyPayload') {
                $hasDirectLegacyPayload = $true
                break
            }
        }
        if ([string]::Equals($dataSource, $legacyDataSource, [System.StringComparison]::Ordinal) -or
            ([string]::IsNullOrEmpty($dataSource) -and $hasDirectLegacyPayload)) {
            continue
        }

        $typeNorm = ConvertTo-GeneXusSdtIdentityGuid -Value ([string]$root.GetAttribute('type'))
        if (-not [string]::Equals($typeNorm, $sdtTypeGuid, [System.StringComparison]::Ordinal)) { continue }

        $objectName = [string]$root.GetAttribute('name')
        if ([string]::IsNullOrWhiteSpace($objectName)) { $objectName = [string]$root.GetAttribute('fullyQualifiedName') }
        $rawObjectGuid = [string]$root.GetAttribute('guid')
        $objectGuid = ConvertTo-GeneXusSdtIdentityGuid -Value $rawObjectGuid
        if ([string]::IsNullOrWhiteSpace($objectGuid)) {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-incoming-identity-invalid'
                objectName = $objectName
                objectGuid = ''
                objectFile = [string]$frontPath
                acervoFile = ''
                message = "SDT moderno na frente sem GUID de objeto valido (guid='$rawObjectGuid')"
            }) | Out-Null
            continue
        }
        if (-not $seenObjectGuids.Add($objectGuid)) {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-incoming-duplicate-object-guid'
                objectName = $objectName
                objectGuid = $objectGuid
                objectFile = [string]$frontPath
                acervoFile = ''
                message = "SDT '$objectName' repete o GUID de objeto '$objectGuid' em outra entrada da frente"
            }) | Out-Null
            continue
        }

        $incomingMap = $null
        try {
            $incomingMap = Get-GeneXusSdtIdentityMapFromRootElement -Root $root
        } catch {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-incoming-map-unreadable'
                objectName = $objectName
                objectGuid = $objectGuid
                objectFile = [string]$frontPath
                acervoFile = ''
                message = $_.Exception.Message
            }) | Out-Null
            continue
        }
        if (@($incomingMap.InvalidElements).Count -gt 0 -or @($incomingMap.DuplicateKeys).Count -gt 0) {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-incoming-map-invalid'
                objectName = $objectName
                objectGuid = $objectGuid
                objectFile = [string]$frontPath
                acervoFile = ''
                message = 'mapa de identidade SDT da frente contem elemento sem GUID valido ou chave duplicada'
                invalidElements = @($incomingMap.InvalidElements)
                duplicateKeys = @($incomingMap.DuplicateKeys)
            }) | Out-Null
            continue
        }

        if (-not $baselineIndexBuilt) {
            $baselineIndexBuilt = $true
            $sdtFolder = Join-Path $AcervoRootPath 'SDT'
            if (Test-Path -LiteralPath $sdtFolder -PathType Container) {
                $files = @(Get-ChildItem -LiteralPath $sdtFolder -File -Filter '*.xml' | Sort-Object Name)
                foreach ($file in $files) {
                    $rootTag = ''
                    $rootGuidRaw = ''
                    $rootName = ''
                    $rootDataSourceValue = ''
                    $hasLegacyPayload = $false
                    $reader = $null
                    try {
                        $settings = New-Object System.Xml.XmlReaderSettings
                        $settings.DtdProcessing = [System.Xml.DtdProcessing]::Ignore
                        $settings.IgnoreComments = $true
                        $settings.IgnoreWhitespace = $true
                        $reader = [System.Xml.XmlReader]::Create($file.FullName, $settings)
                        while ($reader.Read()) {
                            if ($reader.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
                            if ($reader.Depth -eq 0) {
                                $rootTag = [string]$reader.LocalName
                                $rootGuidRaw = [string]$reader.GetAttribute('guid')
                                $rootName = [string]$reader.GetAttribute('name')
                                $rootDataSourceValue = [string]$reader.GetAttribute('dataSource')
                            } elseif ($reader.Depth -eq 1 -and $reader.LocalName -ceq 'GxLegacyPayload') {
                                $hasLegacyPayload = $true
                            }
                        }
                    } catch {
                        $issues.Add([pscustomobject]@{
                            code = 'sdt-item-guid-churn-baseline-unreadable'
                            objectName = ''
                            objectGuid = ''
                            objectFile = ''
                            acervoFile = [string]$file.FullName
                            message = $_.Exception.Message
                        }) | Out-Null
                        continue
                    } finally {
                        if ($null -ne $reader) { $reader.Dispose() }
                    }
                    if ($rootTag -cne 'Object') {
                        $issues.Add([pscustomobject]@{
                            code = 'sdt-item-guid-churn-baseline-invalid-root'
                            objectName = ''
                            objectGuid = ''
                            objectFile = ''
                            acervoFile = [string]$file.FullName
                            message = "elemento raiz '$rootTag' nao e Object"
                        }) | Out-Null
                        continue
                    }
                    $isLegacyEnvelope = [string]::Equals($rootDataSourceValue, $legacyDataSource, [System.StringComparison]::Ordinal) -or
                        ([string]::IsNullOrEmpty($rootDataSourceValue) -and $hasLegacyPayload)
                    if ($isLegacyEnvelope) { continue }
                    $guidNorm = ConvertTo-GeneXusSdtIdentityGuid -Value $rootGuidRaw
                    if ([string]::IsNullOrWhiteSpace($guidNorm)) {
                        $issues.Add([pscustomobject]@{
                            code = 'sdt-item-guid-churn-baseline-invalid-identity'
                            objectName = $rootName
                            objectGuid = ''
                            objectFile = ''
                            acervoFile = [string]$file.FullName
                            message = "guid de raiz ausente, invalido ou zero em '$($file.Name)'"
                        }) | Out-Null
                        continue
                    }
                    $entry = [pscustomobject]@{
                        FilePath = $file.FullName
                        FileBaseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
                        Name = $rootName
                        Guid = $guidNorm
                    }
                    if (-not $baselineEntries.ContainsKey($guidNorm)) {
                        $baselineEntries[$guidNorm] = New-Object System.Collections.Generic.List[object]
                    }
                    $baselineEntries[$guidNorm].Add($entry) | Out-Null
                }
            }
        }

        $matches = @()
        if ($baselineEntries.ContainsKey($objectGuid)) { $matches = @($baselineEntries[$objectGuid]) }
        if ($matches.Count -eq 0) { continue }
        if ($matches.Count -gt 1) {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-baseline-ambiguous'
                objectName = $objectName
                objectGuid = $objectGuid
                objectFile = [string]$frontPath
                acervoFile = ''
                candidatePaths = @($matches | ForEach-Object { [string]$_.FilePath })
                message = "GUID '$objectGuid' presente em $($matches.Count) arquivos SDT do acervo sem alvo unico"
            }) | Out-Null
            continue
        }

        $baselineEntry = $matches[0]
        $baselineMap = $null
        try {
            $baselineMap = Get-GeneXusSdtIdentityMapFromFile -FilePath ([string]$baselineEntry.FilePath)
        } catch {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-baseline-unreadable'
                objectName = $objectName
                objectGuid = $objectGuid
                objectFile = [string]$frontPath
                acervoFile = [string]$baselineEntry.FilePath
                message = $_.Exception.Message
            }) | Out-Null
            continue
        }
        if (@($baselineMap.InvalidElements).Count -gt 0 -or @($baselineMap.DuplicateKeys).Count -gt 0) {
            $issues.Add([pscustomobject]@{
                code = 'sdt-item-guid-churn-baseline-map-invalid'
                objectName = $objectName
                objectGuid = $objectGuid
                objectFile = [string]$frontPath
                acervoFile = [string]$baselineEntry.FilePath
                message = 'mapa de identidade SDT do acervo contem elemento sem GUID valido ou chave duplicada'
                invalidElements = @($baselineMap.InvalidElements)
                duplicateKeys = @($baselineMap.DuplicateKeys)
            }) | Out-Null
            continue
        }

        $evaluatedObjects++
        $comparison = Compare-GeneXusSdtIdentityMaps `
            -BaselineMap $baselineMap `
            -IncomingMap $incomingMap `
            -ObjectGuid $objectGuid `
            -ObjectName $objectName `
            -BaselineObjectName ([string]$baselineEntry.Name) `
            -BaselineFilePath ([string]$baselineEntry.FilePath)
        $comparedElements += [int]$comparison.ComparedElements
        $newElements += [int]$comparison.NewElements
        $removedElements += [int]$comparison.RemovedElements
        foreach ($finding in @($comparison.Findings)) {
            $finding | Add-Member -NotePropertyName ObjectFile -NotePropertyValue ([string]$frontPath) -Force
            $findings.Add($finding) | Out-Null
        }
    }

    $approvalResult = [pscustomobject]@{ valid = $true; approvals = @(); reason = '' }
    if ($ApprovalPathSupplied) {
        $approvalResult = Read-GeneXusSdtItemGuidChurnApprovals -Path $ApprovedSdtItemGuidChurnPath -WasSupplied $true
    }

    $approvedFindings = @()
    $unapprovedFindings = @()
    $unmatchedApprovals = @()
    $approvalStatus = 'not-requested'
    $approvalReason = $null
    if ($ApprovalPathSupplied) {
        if (-not $approvalResult.valid) {
            $approvalStatus = 'invalid'
            $approvalReason = [string]$approvalResult.reason
            $unapprovedFindings = @($findings.ToArray())
        } else {
            $approvalMatch = Compare-GeneXusSdtItemGuidChurnWithApprovals -Findings @($findings.ToArray()) -Approvals @($approvalResult.approvals)
            $approvedFindings = @($approvalMatch.ApprovedFindings)
            $unapprovedFindings = @($approvalMatch.UnapprovedFindings)
            $unmatchedApprovals = @($approvalMatch.UnmatchedApprovals)
            if ($unapprovedFindings.Count -gt 0) {
                $approvalStatus = 'incomplete'
                $approvalReason = "autorizacao explicita nao cobre $($unapprovedFindings.Count) troca(s) detectada(s)"
            } elseif ($unmatchedApprovals.Count -gt 0) {
                $approvalStatus = 'unmatched'
                $approvalReason = "autorizacao explicita contem $($unmatchedApprovals.Count) entrada(s) sem troca correspondente nesta execucao"
            } elseif ($findings.Count -eq 0) {
                $approvalStatus = 'valid-empty'
            } else {
                $approvalStatus = 'valid-applied'
            }
        }
    } else {
        $unapprovedFindings = @($findings.ToArray())
    }

    $issueArray = @($issues.ToArray())
    $blockingReasons = New-Object System.Collections.Generic.List[string]
    if ($issueArray.Count -gt 0) {
        $blockingReasons.Add("foram encontrados $($issueArray.Count) problema(s) de baseline/estrutura SDT; a comparacao de identidade nao pode ser considerada confiavel") | Out-Null
    }
    if ($ApprovalPathSupplied -and -not $approvalResult.valid) {
        $blockingReasons.Add("autorizacao explicita invalida: $approvalReason") | Out-Null
    } elseif ($unapprovedFindings.Count -gt 0) {
        $blockingReasons.Add("$($unapprovedFindings.Count) troca(s) de GUID de item/LevelInfo SDT sem autorizacao explicita exata") | Out-Null
    } elseif ($unmatchedApprovals.Count -gt 0) {
        $blockingReasons.Add("$($unmatchedApprovals.Count) entrada(s) de autorizacao sem troca correspondente") | Out-Null
    }

    $blocked = $blockingReasons.Count -gt 0
    $status = if ($blocked) { 'fail' } else { 'pass' }
    $approvalPathValue = if ($ApprovalPathSupplied -and -not [string]::IsNullOrWhiteSpace($ApprovedSdtItemGuidChurnPath)) { $ApprovedSdtItemGuidChurnPath } else { $null }
    return [pscustomobject]@{
        Status = $status
        Blocked = $blocked
        ObjectsEvaluated = $evaluatedObjects
        ComparedElements = $comparedElements
        NewElements = $newElements
        RemovedElements = $removedElements
        Findings = @($findings.ToArray())
        ApprovedFindings = @($approvedFindings)
        UnapprovedFindings = @($unapprovedFindings)
        UnmatchedApprovals = @($unmatchedApprovals)
        ApprovalSupplied = $ApprovalPathSupplied
        ApprovalStatus = $approvalStatus
        ApprovalReason = $approvalReason
        ApprovalPath = $approvalPathValue
        Issues = @($issueArray)
        BlockingReasons = @($blockingReasons.ToArray())
    }
}
