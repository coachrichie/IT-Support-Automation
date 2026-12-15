#Requires -Version 5.1
<#
.SYNOPSIS
    Reports local WinRM service Basic and AllowUnencrypted settings.
.DESCRIPTION
    Reads the WSMan service configuration or an offline JSON fixture. It never
    changes the WinRM service, listeners, firewall, or authentication settings.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'WinRmServiceAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-FixtureBoolean {
    param([object]$Object, [string]$Name)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property -or $property.Value -isnot [bool]) {
        throw "Input JSON requires Boolean property $Name."
    }
    return [bool]$property.Value
}

function Get-WsManBoolean {
    param([string]$Path)
    $entry = Get-Item -LiteralPath $Path -ErrorAction Stop
    if ($null -eq $entry -or $null -eq $entry.Value) {
        throw "Missing WSMan value at $Path."
    }
    $text = ([string]$entry.Value).Trim()
    if ($text -notin @('true', 'false')) {
        throw "Unexpected WSMan Boolean at $Path."
    }
    return ($text -eq 'true')
}

try {
    if ($InputJson) {
        $inputData = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $inputData.PSObject.Properties['Service'] -or $null -eq $inputData.Service) {
            throw 'Input JSON must contain a Service object.'
        }
        $allowUnencrypted = Get-FixtureBoolean -Object $inputData.Service -Name 'AllowUnencrypted'
        $basic = Get-FixtureBoolean -Object $inputData.Service -Name 'Basic'
        $computer = 'OfflineFixture'
    }
    else {
        if (-not (Get-PSDrive -Name WSMan -ErrorAction SilentlyContinue)) {
            throw 'WSMan drive unavailable. Run with Windows PowerShell on the target server or use -InputJson.'
        }
        $allowUnencrypted = Get-WsManBoolean -Path 'WSMan:\localhost\Service\AllowUnencrypted'
        $basic = Get-WsManBoolean -Path 'WSMan:\localhost\Service\Auth\Basic'
        $computer = $env:COMPUTERNAME
    }

    $status = if ($allowUnencrypted) { 'CriticalReview' }
              elseif ($basic) { 'Review' }
              else { 'OK' }
    $timestamp = (Get-Date).ToUniversalTime().ToString('o')
    $result = [pscustomobject]@{
        Computer = $computer; AllowUnencrypted = $allowUnencrypted
        Basic = $basic; Status = $status; CheckedAtUtc = $timestamp
    }
    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
    $base = Join-Path $OutputDirectory "WinRmServiceAudit-$stamp"
    $csvOptions = @{ LiteralPath = "$base.csv"; Encoding = 'UTF8'; ErrorAction = 'Stop' }
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        $result | Export-Csv @csvOptions -NoTypeInformation
    }
    else {
        $result | Export-Csv @csvOptions
    }
    $result | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$timestamp] Local WinRM service authentication audit; source=$(if ($InputJson) { 'OfflineFixture' } else { 'LocalHost' })",
        "[$timestamp] Status=$status; AllowUnencrypted=$allowUnencrypted; Basic=$basic",
        "[$timestamp] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $result
}
catch {
    Write-Error -Message "WinRM service audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
