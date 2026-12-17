#Requires -Version 5.1
<#
.SYNOPSIS
    Inventories local SMB share encryption requirements without changing settings.
.DESCRIPTION
    Reads SMB server and share configuration or an offline JSON fixture. Reports
    only configuration, never live session encryption or share paths.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'SmbShareEncryptionAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson,
    [switch]$IncludeSpecialShares
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-RequiredBoolean {
    param([object]$Object, [string]$Name)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property -or $property.Value -isnot [bool]) {
        throw "Missing or non-Boolean property: $Name"
    }
    return [bool]$property.Value
}

try {
    if ($InputJson) {
        $data = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $data -or $null -eq $data.Server -or $null -eq $data.PSObject.Properties['Shares'] -or
            $null -eq $data.Shares -or $data.Shares -isnot [array]) {
            throw 'Fixture requires Server and Shares (array).'
        }
        $server = $data.Server
        $shares = @($data.Shares)
        $computer = 'OfflineFixture'
        $source = 'OfflineFixture'
    }
    else {
        if (-not (Get-Command Get-SmbServerConfiguration -ErrorAction SilentlyContinue) -or
            -not (Get-Command Get-SmbShare -ErrorAction SilentlyContinue)) {
            throw 'SmbShare read cmdlets are unavailable. Use a supported Windows host or -InputJson.'
        }
        $server = Get-SmbServerConfiguration -ErrorAction Stop
        $shares = @(Get-SmbShare -ErrorAction Stop)
        $computer = $env:COMPUTERNAME
        $source = 'LocalHost'
    }

    $serverEncrypt = Get-RequiredBoolean $server 'EncryptData'
    $rejectPlain = Get-RequiredBoolean $server 'RejectUnencryptedAccess'
    $seen = @{}
    $results = @()
    $checked = (Get-Date).ToUniversalTime().ToString('o')
    foreach ($share in $shares) {
        if ($null -eq $share -or $null -eq $share.PSObject.Properties['Name'] -or
            $share.Name -isnot [string] -or [string]::IsNullOrWhiteSpace($share.Name)) {
            throw 'Every share needs a nonempty string Name.'
        }
        $name = [string]$share.Name
        $key = $name.ToUpperInvariant()
        if ($seen.ContainsKey($key)) { throw "Duplicate share Name: $name" }
        $seen[$key] = $true
        $special = Get-RequiredBoolean $share 'Special'
        $shareEncrypt = Get-RequiredBoolean $share 'EncryptData'
        if ($special -and -not $IncludeSpecialShares) { continue }
        $required = $rejectPlain -and ($serverEncrypt -or $shareEncrypt)
        $status = if ($required) { 'Required' } else { 'Review' }
        $reason = if ($required -and $serverEncrypt) { 'Server encryption required' }
                  elseif ($required) { 'Share encryption required' }
                  elseif (($serverEncrypt -or $shareEncrypt) -and -not $rejectPlain) { 'Encryption selected; plaintext not rejected' }
                  else { 'Encryption not required by these settings' }
        $results += [pscustomobject]@{
            Computer = $computer; ShareName = $name; Special = $special
            ServerEncryptData = $serverEncrypt; ShareEncryptData = $shareEncrypt
            RejectUnencryptedAccess = $rejectPlain; EncryptionRequired = $required
            Status = $status; Reason = $reason; CheckedAtUtc = $checked
        }
    }
    if ($results.Count -eq 0) {
        $results = @([pscustomobject]@{
            Computer = $computer; ShareName = ''; Special = $false
            ServerEncryptData = $serverEncrypt; ShareEncryptData = $false
            RejectUnencryptedAccess = $rejectPlain; EncryptionRequired = $false
            Status = 'NoShares'; Reason = 'No shares selected'; CheckedAtUtc = $checked
        })
    }
    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssfffZ')
    $base = Join-Path $OutputDirectory "SmbShareEncryptionAudit-$stamp"
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        $results | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    }
    else {
        $results | Export-Csv -LiteralPath "$base.csv" -Encoding UTF8 -ErrorAction Stop
    }
    $results | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$checked] Source=$source; Computer=$computer; Rows=$($results.Count)",
        "[$checked] Required=$(@($results | Where-Object Status -eq 'Required').Count); Review=$(@($results | Where-Object Status -eq 'Review').Count)",
        "[$checked] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $results
}
catch {
    Write-Error -Message "SMB share encryption audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
