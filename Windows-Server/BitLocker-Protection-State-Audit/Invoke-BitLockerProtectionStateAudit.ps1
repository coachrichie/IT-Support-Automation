#Requires -Version 5.1
<#
.SYNOPSIS
    Read-only audit of local BitLocker-capable volumes.
.DESCRIPTION
    Reports encryption and protection state without exporting key protectors,
    recovery passwords, or changing any volume.
.PARAMETER OutputDirectory
    Parent folder for a unique CSV, JSON, and log report folder.
#>
[CmdletBinding()]
param([ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path (Get-Location).Path 'reports'))

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) {
    throw 'Get-BitLockerVolume is unavailable. Install the BitLocker feature/module on a supported Windows Server.'
}

$now = [DateTimeOffset]::UtcNow
$computerName = [Environment]::MachineName
$volumes = @(Get-BitLockerVolume -ErrorAction Stop)
if ($volumes.Count -eq 0) { throw 'No BitLocker-capable volumes were returned; no report was written.' }

$rows = @(foreach ($volume in $volumes) {
    $mountPoint = [string]$volume.MountPoint
    $status = [string]$volume.VolumeStatus
    $protection = [string]$volume.ProtectionStatus
    $percentage = $volume.EncryptionPercentage
    if ([string]::IsNullOrWhiteSpace($mountPoint)) { throw 'A volume has no mount point; audit stopped to avoid ambiguous output.' }
    if ($null -eq $percentage -or [double]$percentage -lt 0 -or [double]$percentage -gt 100) {
        throw "Invalid encryption percentage for $mountPoint."
    }
    $assessment = if ($status -eq 'FullyEncrypted' -and $protection -eq 'On' -and [double]$percentage -eq 100) {
        'Protected'
    } elseif ($status -eq 'FullyDecrypted') {
        'ReviewUnencrypted'
    } elseif ($protection -eq 'Off' -and $status -eq 'FullyEncrypted') {
        'ReviewProtectionOff'
    } elseif ($status -in @('EncryptionInProgress', 'DecryptionInProgress', 'EncryptionPaused', 'DecryptionPaused')) {
        'ReviewTransition'
    } else {
        'UnknownReviewRequired'
    }
    [pscustomobject]@{
        ComputerName = $computerName
        MountPoint = $mountPoint
        VolumeType = [string]$volume.VolumeType
        VolumeStatus = $status
        ProtectionStatus = $protection
        EncryptionPercentage = [double]$percentage
        EncryptionMethod = [string]$volume.EncryptionMethod
        Assessment = $assessment
        AuditedAtUtc = $now.ToString('o')
    }
})
if (@($rows.MountPoint | Select-Object -Unique).Count -ne $rows.Count) {
    throw 'Duplicate mount points returned; no report was written.'
}

$parent = [System.IO.Path]::GetFullPath($OutputDirectory)
$runId = '{0}-{1}' -f $now.ToString('yyyyMMddTHHmmssZ'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $parent $runId
$null = New-Item -Path $runDirectory -ItemType Directory -ErrorAction Stop
$csvPath = Join-Path $runDirectory 'bitlocker-protection.csv'
$jsonPath = Join-Path $runDirectory 'bitlocker-protection.json'
$logPath = Join-Path $runDirectory 'audit.log'
try {
    $rows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    [pscustomobject]@{ComputerName=$computerName;AuditedAtUtc=$now.ToString('o');VolumeCount=$rows.Count;Volumes=$rows} |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding UTF8 -ErrorAction Stop
    @("TimestampUtc=$($now.ToString('o'))", "ComputerName=$computerName", "VolumeCount=$($rows.Count)", 'Result=Success') |
        Set-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
} catch {
    throw "Report writing failed in '$runDirectory': $($_.Exception.Message)"
}

[pscustomobject]@{ComputerName=$computerName;VolumeCount=$rows.Count;RunDirectory=$runDirectory;CsvPath=$csvPath;JsonPath=$jsonPath;LogPath=$logPath}
