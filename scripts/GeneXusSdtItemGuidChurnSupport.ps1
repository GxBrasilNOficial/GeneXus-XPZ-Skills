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
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [pscustomobject]@{ valid = $false; approvals = @(); reason = 'arquivo de autorizacoes nao encontrado' }
    }

    $document = $null
    try {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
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
