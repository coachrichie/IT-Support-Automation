#Requires -Version 5.1
<#
.SYNOPSIS
    Inventories transfer settings of local primary DNS zones without changes.
.DESCRIPTION
    Reads Get-DnsServerZone or an offline JSON fixture. Reports configuration
    and permitted-secondary count, never zone records or secondary addresses.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'DnsZoneTransferAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-PropertyValue {
    param([object]$Object, [string]$Name)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    return $property.Value
}

try {
    if ($InputJson) {
        $data = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $data -or $null -eq $data.PSObject.Properties['Zones'] -or
            $data.Zones -isnot [array]) {
            throw 'Fixture requires a Zones array.'
        }
        $zones = @($data.Zones)
        $source = 'OfflineFixture'
        $computer = 'OfflineFixture'
    }
    else {
        if (-not (Get-Command Get-DnsServerZone -ErrorAction SilentlyContinue)) {
            throw 'DnsServer read cmdlet unavailable. Run on a DNS server or use -InputJson.'
        }
        $zones = @(Get-DnsServerZone -ErrorAction Stop)
        $source = 'LocalHost'
        $computer = $env:COMPUTERNAME
    }

    $seen = @{}
    $checked = (Get-Date).ToUniversalTime().ToString('o')
    $results = @()
    foreach ($zone in $zones) {
        if ($null -eq $zone) { throw 'Zone entry cannot be null.' }
        $name = Get-PropertyValue $zone 'ZoneName'
        $type = Get-PropertyValue $zone 'ZoneType'
        if ($name -isnot [string] -or [string]::IsNullOrWhiteSpace($name)) {
            throw 'Every zone requires a nonempty string ZoneName.'
        }
        if ($null -eq $type -or [string]::IsNullOrWhiteSpace([string]$type)) {
            throw "ZoneType missing for $name."
        }
        if ([string]$type -ne 'Primary') { continue }
        $key = $name.ToUpperInvariant()
        if ($seen.ContainsKey($key)) { throw "Duplicate primary zone: $name" }
        $seen[$key] = $true
        $mode = Get-PropertyValue $zone 'SecureSecondaries'
        if ($null -ne $mode -and [string]$mode -notin @('NoTransfer','TransferAnyServer','TransferToZoneNameServer','TransferToSecureServers')) {
            throw "Unsupported SecureSecondaries value for $name."
        }
        $serverProperty = $zone.PSObject.Properties['SecondaryServers']
        $servers = $null
        if ($null -ne $serverProperty) { $servers = $serverProperty.Value }
        if ($null -ne $servers -and $servers -isnot [array]) {
            throw "SecondaryServers must be an array for $name."
        }
        $count = @($servers).Count
        if ($null -eq $servers) { $count = 0 }
        $status = switch ([string]$mode) {
            'NoTransfer' { 'Disabled' }
            'TransferAnyServer' { 'ReviewOpen' }
            'TransferToZoneNameServer' { 'ReviewNsList' }
            'TransferToSecureServers' { if ($count -gt 0) { 'Restricted' } else { 'ReviewMissingList' } }
            default { 'Unknown' }
        }
        $reason = switch ($status) {
            'Disabled' { 'Zone transfers disabled by configuration' }
            'ReviewOpen' { 'Transfers allowed to any server' }
            'ReviewNsList' { 'Transfers limited to zone NS records; validate NS list' }
            'Restricted' { 'Transfers limited to configured secondary servers; validate list' }
            'ReviewMissingList' { 'Restricted mode but no secondary server list visible' }
            default { 'Transfer mode not available; manual review required' }
        }
        $results += [pscustomobject]@{
            Computer = $computer; ZoneName = $name; TransferMode = [string]$mode
            SecondaryServerCount = $count; Status = $status; Reason = $reason
            CheckedAtUtc = $checked
        }
    }
    if ($results.Count -eq 0) {
        $results = @([pscustomobject]@{
            Computer = $computer; ZoneName = ''; TransferMode = ''
            SecondaryServerCount = 0; Status = 'NoPrimaryZones'
            Reason = 'No primary DNS zones selected'; CheckedAtUtc = $checked
        })
    }
    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssfffZ')
    $base = Join-Path $OutputDirectory "DnsZoneTransferAudit-$stamp"
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        $results | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    }
    else {
        $results | Export-Csv -LiteralPath "$base.csv" -Encoding UTF8 -ErrorAction Stop
    }
    $results | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$checked] Source=$source; Computer=$computer; Rows=$($results.Count)",
        "[$checked] Review=$(@($results | Where-Object { $_.Status -like 'Review*' }).Count); Unknown=$(@($results | Where-Object Status -eq 'Unknown').Count)",
        "[$checked] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $results
}
catch {
    Write-Error -Message "DNS zone transfer audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
