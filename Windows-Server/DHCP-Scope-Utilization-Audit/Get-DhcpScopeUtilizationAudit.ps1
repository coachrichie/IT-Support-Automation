#Requires -Version 5.1
<#
.SYNOPSIS
    Reports IPv4 DHCP scope utilization without modifying the server.
.DESCRIPTION
    Reads Get-DhcpServerv4ScopeStatistics or an offline JSON fixture, validates
    each scope and exports CSV, JSON, and a short operational log.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$ComputerName = $env:COMPUTERNAME,
    [Parameter()][ValidateRange(1,99)][int]$WarningPercent = 80,
    [Parameter()][ValidateRange(1,100)][int]$CriticalPercent = 95,
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'DhcpScopeAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-Number {
    param([object]$Row, [string]$Name)
    $property = $Row.PSObject.Properties[$Name]
    if ($null -eq $property -or $null -eq $property.Value -or
        $property.Value -is [string] -or $property.Value -is [bool]) {
        throw "Missing or nonnumeric $Name."
    }
    try { return [double]$property.Value }
    catch { throw "Invalid numeric $Name." }
}

try {
    if ($CriticalPercent -le $WarningPercent) {
        throw 'CriticalPercent must be greater than WarningPercent.'
    }
    if ($InputJson) {
        $inputData = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $inputData.Scopes) { throw 'Input JSON must contain a Scopes array.' }
        $scopes = @($inputData.Scopes)
        $source = 'OfflineFixture'
    }
    else {
        if (-not (Get-Command Get-DhcpServerv4ScopeStatistics -ErrorAction SilentlyContinue)) {
            throw 'DhcpServer module read cmdlet unavailable. Install the DHCP tools or use -InputJson.'
        }
        $scopes = @(Get-DhcpServerv4ScopeStatistics -ComputerName $ComputerName -ErrorAction Stop)
        $source = $ComputerName
    }
    if ($scopes.Count -eq 0) { throw 'No IPv4 scope statistics returned.' }

    $timestamp = (Get-Date).ToUniversalTime().ToString('o')
    $results = foreach ($scope in $scopes) {
        if ($null -eq $scope -or $null -eq $scope.PSObject.Properties['ScopeId']) {
            throw 'A scope is missing ScopeId.'
        }
        $scopeId = [string]$scope.ScopeId
        $ip = $null
        if (-not [System.Net.IPAddress]::TryParse($scopeId, [ref]$ip) -or
            $ip.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) {
            throw "Invalid IPv4 ScopeId: $scopeId"
        }
        $used = Get-Number -Row $scope -Name 'AddressesInUse'
        $free = Get-Number -Row $scope -Name 'AddressesFree'
        $percent = Get-Number -Row $scope -Name 'PercentageInUse'
        if ($used -lt 0 -or $free -lt 0 -or $percent -lt 0 -or $percent -gt 100 -or
            $used % 1 -ne 0 -or $free % 1 -ne 0) {
            throw "Invalid DHCP statistics for scope $scopeId."
        }
        $status = if ($percent -ge $CriticalPercent) { 'Critical' }
                  elseif ($percent -ge $WarningPercent) { 'Warning' }
                  else { 'OK' }
        [pscustomobject]@{
            Source = $source; ScopeId = $scopeId; AddressesInUse = [long]$used
            AddressesFree = [long]$free; PercentageInUse = [math]::Round($percent, 2)
            Status = $status; CheckedAtUtc = $timestamp
        }
    }

    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
    $base = Join-Path $OutputDirectory "DhcpScopeAudit-$stamp"
    $results | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    $results | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$timestamp] DHCP IPv4 scope utilization audit; source=$source",
        "[$timestamp] Scopes=$(@($results).Count); Warning=$(@($results | Where-Object Status -eq 'Warning').Count); Critical=$(@($results | Where-Object Status -eq 'Critical').Count)",
        "[$timestamp] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $results
}
catch {
    Write-Error -Message "DHCP scope audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
