#Requires -Version 5.1
<#
.SYNOPSIS
    Inventories DNS resolver addresses on active local Windows adapters.
.DESCRIPTION
    Reads visible, Up network adapters and their configured DNS servers.
    Optionally flags addresses outside an explicitly supplied allowlist.
    Does not perform DNS queries or change network settings.
.PARAMETER AllowedDnsServer
    Optional allowed IP addresses. If omitted, the audit is inventory-only.
.PARAMETER OutputDirectory
    Parent directory for a unique CSV, JSON, and log report folder.
#>
[CmdletBinding()]
param(
    [string[]]$AllowedDnsServer = @(),
    [ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path (Get-Location).Path 'reports')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This audit requires Windows.' }
foreach ($command in @('Get-NetAdapter', 'Get-DnsClientServerAddress')) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "$command is unavailable. Install the Windows networking modules on a supported host."
    }
}

$allowed = @($AllowedDnsServer | ForEach-Object {
    $parsed = $null
    if (-not [System.Net.IPAddress]::TryParse($_, [ref]$parsed)) {
        throw "AllowedDnsServer contains an invalid IP address: '$_'."
    }
    $parsed.ToString()
} | Select-Object -Unique)
$now = [DateTimeOffset]::UtcNow
$adapters = @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' })
if ($adapters.Count -eq 0) { throw 'No visible Up adapters were returned; no report was written.' }

$rows = @(foreach ($adapter in $adapters) {
    $addresses = @()
    $assessment = 'InventoryOnly'
    $readError = ''
    try {
        $settings = @(Get-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex -ErrorAction Stop)
        $addresses = @($settings | ForEach-Object { $_.ServerAddresses } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
            ForEach-Object {
                $parsed = $null
                if (-not [System.Net.IPAddress]::TryParse([string]$_, [ref]$parsed)) {
                    throw "Resolver value is not an IP address: '$_'."
                }
                $parsed.ToString()
            } | Select-Object -Unique)
        if ($addresses.Count -eq 0) {
            $assessment = 'NoResolverReview'
        } elseif ($allowed.Count -gt 0 -and @($addresses | Where-Object { $_ -notin $allowed }).Count -gt 0) {
            $assessment = 'UnexpectedResolverReview'
        } elseif ($allowed.Count -gt 0) {
            $assessment = 'AllowedResolversRecorded'
        }
    } catch {
        $assessment = 'ReadFailedReview'
        $readError = $_.Exception.Message
    }
    [pscustomobject]@{
        ComputerName = [Environment]::MachineName
        InterfaceIndex = [uint32]$adapter.InterfaceIndex
        InterfaceAlias = [string]$adapter.Name
        AdapterStatus = [string]$adapter.Status
        DnsServers = $addresses -join ';'
        Assessment = $assessment
        Error = $readError
        AuditedAtUtc = $now.ToString('o')
    }
})

$parent = [System.IO.Path]::GetFullPath($OutputDirectory)
$runId = '{0}-{1}' -f $now.ToString('yyyyMMddTHHmmssZ'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $parent $runId
$null = New-Item -Path $runDirectory -ItemType Directory -ErrorAction Stop
$csvPath = Join-Path $runDirectory 'dns-resolver-configuration.csv'
$jsonPath = Join-Path $runDirectory 'dns-resolver-configuration.json'
$logPath = Join-Path $runDirectory 'audit.log'
try {
    $rows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    [pscustomobject]@{
        ComputerName = [Environment]::MachineName
        AuditedAtUtc = $now.ToString('o')
        AllowedDnsServer = $allowed
        Adapters = $rows
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding UTF8 -ErrorAction Stop
    @(
        "TimestampUtc=$($now.ToString('o'))"
        "ComputerName=$([Environment]::MachineName)"
        "AdapterCount=$($rows.Count)"
        "ReviewCount=$(@($rows | Where-Object { $_.Assessment -like '*Review' }).Count)"
    ) | Set-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
} catch {
    throw "Report writing failed in '$runDirectory': $($_.Exception.Message)"
}
[pscustomobject]@{
    AdapterCount = $rows.Count
    ReviewCount = @($rows | Where-Object { $_.Assessment -like '*Review' }).Count
    RunDirectory = $runDirectory
    CsvPath = $csvPath
    JsonPath = $jsonPath
    LogPath = $logPath
}
