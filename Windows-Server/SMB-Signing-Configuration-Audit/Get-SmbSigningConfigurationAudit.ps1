#Requires -Version 5.1
<#
.SYNOPSIS
    Reports local SMB signing requirements without changing configuration.
.DESCRIPTION
    Reads Get-SmbServerConfiguration and Get-SmbClientConfiguration, or a small
    offline JSON fixture, and exports a reviewable CSV, JSON, and log file.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'SmbSigningAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-BooleanProperty {
    param([object]$Object, [string]$Name)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property -or $property.Value -isnot [bool]) {
        throw "Expected Boolean property '$Name' in configuration input."
    }
    return [bool]$property.Value
}

try {
    if ($InputJson) {
        $inputData = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $inputData.Server -or $null -eq $inputData.Client) {
            throw 'Input JSON must contain Server and Client objects.'
        }
        $server = $inputData.Server
        $client = $inputData.Client
        $computer = 'OfflineFixture'
    }
    else {
        if (-not (Get-Command Get-SmbServerConfiguration -ErrorAction SilentlyContinue) -or
            -not (Get-Command Get-SmbClientConfiguration -ErrorAction SilentlyContinue)) {
            throw 'SMBShare read cmdlets are unavailable. Run on a supported Windows host or use -InputJson.'
        }
        $server = Get-SmbServerConfiguration -ErrorAction Stop
        $client = Get-SmbClientConfiguration -ErrorAction Stop
        $computer = $env:COMPUTERNAME
    }

    $serverRequired = Get-BooleanProperty -Object $server -Name RequireSecuritySignature
    $clientRequired = Get-BooleanProperty -Object $client -Name RequireSecuritySignature
    $smb1Enabled = Get-BooleanProperty -Object $server -Name EnableSMB1Protocol
    $timestamp = (Get-Date).ToUniversalTime().ToString('o')
    $results = @(
        [pscustomobject]@{ Computer = $computer; Check = 'SMB server signing required'; Value = $serverRequired; Status = $(if ($serverRequired) { 'OK' } else { 'Review' }); CheckedAtUtc = $timestamp },
        [pscustomobject]@{ Computer = $computer; Check = 'SMB client signing required'; Value = $clientRequired; Status = $(if ($clientRequired) { 'OK' } else { 'Review' }); CheckedAtUtc = $timestamp },
        [pscustomobject]@{ Computer = $computer; Check = 'SMB1 server protocol enabled'; Value = $smb1Enabled; Status = $(if ($smb1Enabled) { 'Review' } else { 'OK' }); CheckedAtUtc = $timestamp }
    )

    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
    $base = Join-Path $OutputDirectory "SmbSigningAudit-$stamp"
    $results | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    $results | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$timestamp] SMB signing configuration audit; source=$(if ($InputJson) { 'OfflineFixture' } else { 'LocalHost' })",
        "[$timestamp] Checks=$($results.Count); Review=$(@($results | Where-Object Status -eq 'Review').Count)",
        "[$timestamp] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $results
}
catch {
    Write-Error -Message "SMB signing audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
