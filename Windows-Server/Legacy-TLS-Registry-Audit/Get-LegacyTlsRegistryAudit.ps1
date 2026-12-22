#Requires -Version 5.1
<#
.SYNOPSIS
    Reports explicit local Schannel TLS 1.0/1.1 registry settings.
.DESCRIPTION
    Reads Client and Server settings only. Missing settings remain Unspecified;
    the script does not infer actual protocol negotiation or alter the registry.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'LegacyTlsRegistryAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-OptionalDword {
    param([object]$Value, [string]$Label)
    if ($null -eq $Value) { return }
    if (($Value -isnot [int] -and $Value -isnot [long]) -or ($Value -ne 0 -and $Value -ne 1)) {
        throw "$Label must be 0, 1, or null."
    }
}

function Get-OptionalValue {
    param([object]$Object, [string]$Name)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    return $property.Value
}

try {
    $records = @()
    if ($InputJson) {
        $data = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $data -or $null -eq $data.PSObject.Properties['Protocols'] -or
            $data.Protocols -isnot [array] -or @($data.Protocols).Count -ne 4) {
            throw 'Fixture requires Protocols array with four Client/Server records.'
        }
        $records = @($data.Protocols)
        $computer = 'OfflineFixture'
        $source = 'OfflineFixture'
    }
    else {
        if (-not (Get-PSDrive -Name HKLM -PSProvider Registry -ErrorAction SilentlyContinue)) {
            throw 'Local Windows registry is unavailable. Use -InputJson for an offline test.'
        }
        $root = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols'
        foreach ($version in @('TLS 1.0', 'TLS 1.1')) {
            foreach ($role in @('Server', 'Client')) {
                $path = Join-Path (Join-Path $root $version) $role
                $enabled = $null
                $disabledDefault = $null
                if (Test-Path -LiteralPath $path -ErrorAction Stop) {
                    $properties = Get-ItemProperty -LiteralPath $path -ErrorAction Stop
                    $enabled = Get-OptionalValue $properties 'Enabled'
                    $disabledDefault = Get-OptionalValue $properties 'DisabledByDefault'
                }
                $records += [pscustomobject]@{
                    Version = $version; Role = $role
                    Enabled = $enabled; DisabledByDefault = $disabledDefault
                }
            }
        }
        $computer = $env:COMPUTERNAME
        $source = 'LocalHost'
    }

    $seen = @{}
    $checked = (Get-Date).ToUniversalTime().ToString('o')
    $results = @()
    foreach ($record in $records) {
        if ($null -eq $record) { throw 'Protocol record cannot be null.' }
        $version = Get-OptionalValue $record 'Version'
        $role = Get-OptionalValue $record 'Role'
        if ($version -cnotin @('TLS 1.0', 'TLS 1.1') -or $role -cnotin @('Server', 'Client')) {
            throw 'Version must be TLS 1.0 or TLS 1.1; Role must be Server or Client.'
        }
        $key = "$version/$role"
        if ($seen.ContainsKey($key)) { throw "Duplicate protocol record: $key" }
        $seen[$key] = $true
        $enabled = Get-OptionalValue $record 'Enabled'
        $disabledDefault = Get-OptionalValue $record 'DisabledByDefault'
        Test-OptionalDword $enabled "$key Enabled"
        Test-OptionalDword $disabledDefault "$key DisabledByDefault"
        $status = if ($null -eq $enabled) { 'Unspecified' }
                  elseif ($enabled -eq 0) { 'ExplicitlyDisabled' }
                  else { 'ReviewEnabled' }
        $reason = if ($status -eq 'Unspecified') { 'Enabled not explicitly set; OS default requires separate review' }
                  elseif ($status -eq 'ExplicitlyDisabled') { 'Enabled=0 explicitly disables this Schannel role' }
                  else { 'Enabled=1 explicitly enables this Schannel role' }
        if ($null -ne $disabledDefault -and
            (($enabled -eq 0 -and $disabledDefault -eq 0) -or ($enabled -eq 1 -and $disabledDefault -eq 1))) {
            $reason += '; DisabledByDefault differs from common paired setting'
        }
        $results += [pscustomobject]@{
            Computer = $computer; Version = $version; Role = $role
            Enabled = $enabled; DisabledByDefault = $disabledDefault
            Status = $status; Reason = $reason; CheckedAtUtc = $checked
        }
    }
    if ($seen.Count -ne 4) { throw 'Fixture must cover all four TLS 1.0/1.1 Client/Server combinations.' }

    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssfffZ')
    $base = Join-Path $OutputDirectory "LegacyTlsRegistryAudit-$stamp"
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        $results | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    }
    else {
        $results | Export-Csv -LiteralPath "$base.csv" -Encoding UTF8 -ErrorAction Stop
    }
    $results | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$checked] Source=$source; Computer=$computer; Rows=$($results.Count)",
        "[$checked] ExplicitlyDisabled=$(@($results | Where-Object Status -eq 'ExplicitlyDisabled').Count); ReviewEnabled=$(@($results | Where-Object Status -eq 'ReviewEnabled').Count); Unspecified=$(@($results | Where-Object Status -eq 'Unspecified').Count)",
        "[$checked] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $results
}
catch {
    Write-Error -Message "Legacy TLS registry audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
