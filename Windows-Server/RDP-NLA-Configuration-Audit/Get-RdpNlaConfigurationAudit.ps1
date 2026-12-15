#Requires -Version 5.1
<#
.SYNOPSIS
    Reports local Remote Desktop and Network Level Authentication settings.
.DESCRIPTION
    Reads local and policy registry values without changing Windows settings.
    An offline JSON fixture can be used to validate the evaluation logic.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'RdpNlaAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-OptionalBoolean {
    param([object]$Object, [string]$Name, [bool]$Required = $false)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) {
        if ($Required) { throw "Missing required Boolean property $Name." }
        return $null
    }
    if ($null -eq $property.Value -and -not $Required) { return $null }
    if ($property.Value -isnot [bool]) { throw "Property $Name must be a JSON Boolean or null." }
    return [bool]$property.Value
}

function Get-RegistryBoolean {
    param([string]$Path, [string]$Name)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $key = Get-Item -LiteralPath $Path -ErrorAction Stop
    $value = $key.GetValue($Name, $null)
    if ($null -eq $value) { return $null }
    if ($value -notin @(0, 1)) { throw "Unexpected registry value $Name at $Path." }
    return [bool]$value
}

try {
    if ($InputJson) {
        $data = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $data.PSObject.Properties['Local'] -or $null -eq $data.Local) {
            throw 'Input JSON must contain a Local object.'
        }
        $localRdpDisabled = Get-OptionalBoolean -Object $data.Local -Name 'RdpDisabled' -Required $true
        $localNlaRequired = Get-OptionalBoolean -Object $data.Local -Name 'NlaRequired' -Required $true
        $policyRdpDisabled = $null
        $policyNlaRequired = $null
        $policyProperty = $data.PSObject.Properties['Policy']
        if ($null -ne $policyProperty -and $null -ne $policyProperty.Value) {
            $policyRdpDisabled = Get-OptionalBoolean -Object $policyProperty.Value -Name 'RdpDisabled'
            $policyNlaRequired = Get-OptionalBoolean -Object $policyProperty.Value -Name 'NlaRequired'
        }
        $computer = 'OfflineFixture'
    }
    else {
        if ($PSVersionTable.PSVersion.Major -ge 6 -and -not $IsWindows) {
            throw 'Live registry audit requires Windows; use -InputJson for offline validation.'
        }
        $terminal = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
        $rdpTcp = Join-Path $terminal 'WinStations\RDP-Tcp'
        $policy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
        $localRdpDisabled = Get-RegistryBoolean -Path $terminal -Name 'fDenyTSConnections'
        $localNlaRequired = Get-RegistryBoolean -Path $rdpTcp -Name 'UserAuthentication'
        $policyRdpDisabled = Get-RegistryBoolean -Path $policy -Name 'fDenyTSConnections'
        $policyNlaRequired = Get-RegistryBoolean -Path $policy -Name 'UserAuthentication'
        $computer = $env:COMPUTERNAME
    }

    $rdpSource = if ($null -ne $policyRdpDisabled) { 'Policy' } else { 'Local' }
    $nlaSource = if ($null -ne $policyNlaRequired) { 'Policy' } else { 'Local' }
    $rdpDisabled = if ($rdpSource -eq 'Policy') { $policyRdpDisabled } else { $localRdpDisabled }
    $nlaRequired = if ($nlaSource -eq 'Policy') { $policyNlaRequired } else { $localNlaRequired }
    $status = if ($null -eq $rdpDisabled) { 'Unknown' }
              elseif ($rdpDisabled) { 'RdpDisabled' }
              elseif ($null -eq $nlaRequired) { 'Unknown' }
              elseif ($nlaRequired) { 'OK' }
              else { 'Review' }
    $timestamp = (Get-Date).ToUniversalTime().ToString('o')
    $result = [pscustomobject]@{
        Computer = $computer; RdpDisabled = $rdpDisabled; RdpSource = $rdpSource
        NlaRequired = $nlaRequired; NlaSource = $nlaSource; Status = $status
        CheckedAtUtc = $timestamp
    }

    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
    $base = Join-Path $OutputDirectory "RdpNlaAudit-$stamp"
    $csvOptions = @{ LiteralPath = "$base.csv"; Encoding = 'UTF8'; ErrorAction = 'Stop' }
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        $result | Export-Csv @csvOptions -NoTypeInformation
    }
    else {
        $result | Export-Csv @csvOptions
    }
    $result | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$timestamp] Local RDP/NLA configuration audit; source=$(if ($InputJson) { 'OfflineFixture' } else { 'LocalHost' })",
        "[$timestamp] Status=$status; RdpSource=$rdpSource; NlaSource=$nlaSource",
        "[$timestamp] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $result
}
catch {
    Write-Error -Message "RDP/NLA audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
