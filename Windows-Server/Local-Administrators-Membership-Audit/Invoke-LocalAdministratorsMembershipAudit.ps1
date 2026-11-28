#Requires -Version 5.1
<#
.SYNOPSIS
    Reports direct members of the local Administrators group on a member server.
.DESCRIPTION
    Uses the well-known Administrators group SID. No accounts or memberships change.
    Domain controllers are rejected because they do not have this local group scope.
#>
[CmdletBinding()]
param([ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path (Get-Location).Path 'reports'))

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    throw 'Use 64-bit PowerShell; Microsoft.PowerShell.LocalAccounts is unavailable in 32-bit PowerShell on 64-bit Windows.'
}
foreach ($commandName in @('Get-CimInstance', 'Get-LocalGroupMember')) {
    if (-not (Get-Command $commandName -ErrorAction SilentlyContinue)) { throw "Required command $commandName is unavailable." }
}

$computer = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
if ($null -eq $computer -or $null -eq $computer.DomainRole) { throw 'Computer role could not be determined.' }
if ([int]$computer.DomainRole -in @(4, 5)) { throw 'Domain controller detected. This audit supports only member or standalone servers.' }
$computerName = [string]$computer.Name
if ([string]::IsNullOrWhiteSpace($computerName)) { throw 'Computer name is unavailable.' }

$adminSid = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')
$members = @(Get-LocalGroupMember -SID $adminSid -ErrorAction Stop)
$now = [DateTimeOffset]::UtcNow
$rows = @(foreach ($member in $members) {
    $sid = if ($null -ne $member.SID) { [string]$member.SID.Value } else { '' }
    if ([string]::IsNullOrWhiteSpace($sid)) { throw 'A member has no resolvable SID; audit stopped.' }
    [pscustomobject]@{
        ComputerName = $computerName
        GroupSid = 'S-1-5-32-544'
        PrincipalName = [string]$member.Name
        PrincipalSid = $sid
        ObjectClass = [string]$member.ObjectClass
        PrincipalSource = [string]$member.PrincipalSource
        Assessment = 'ReviewDirectMembership'
        AuditedAtUtc = $now.ToString('o')
    }
})
if ($rows.Count -gt 0 -and @($rows.PrincipalSid | Select-Object -Unique).Count -ne $rows.Count) {
    throw 'Duplicate principal SIDs returned; audit stopped.'
}

$parent = [System.IO.Path]::GetFullPath($OutputDirectory)
$runId = '{0}-{1}' -f $now.ToString('yyyyMMddTHHmmssZ'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $parent $runId
$null = New-Item -ItemType Directory -Path $runDirectory -ErrorAction Stop
$csvPath = Join-Path $runDirectory 'local-administrators.csv'
$jsonPath = Join-Path $runDirectory 'local-administrators.json'
$logPath = Join-Path $runDirectory 'audit.log'
try {
    if ($rows.Count -gt 0) {
        $rows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    } else {
        '"ComputerName","GroupSid","PrincipalName","PrincipalSid","ObjectClass","PrincipalSource","Assessment","AuditedAtUtc"' |
            Set-Content -LiteralPath $csvPath -Encoding UTF8 -ErrorAction Stop
    }
    [pscustomobject]@{ComputerName=$computerName;AuditedAtUtc=$now.ToString('o');DirectMemberCount=$rows.Count;Members=$rows} |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding UTF8 -ErrorAction Stop
    @("TimestampUtc=$($now.ToString('o'))", "ComputerName=$computerName", "DirectMemberCount=$($rows.Count)", 'Result=Success') |
        Set-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
} catch {
    throw "Report writing failed in '$runDirectory': $($_.Exception.Message)"
}

[pscustomobject]@{ComputerName=$computerName;DirectMemberCount=$rows.Count;RunDirectory=$runDirectory;CsvPath=$csvPath;JsonPath=$jsonPath;LogPath=$logPath}
