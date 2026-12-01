#Requires -Version 5.1
<#
.SYNOPSIS
    Inventories local Windows Event Log configuration without changing it.
.DESCRIPTION
    Reads selected log configurations with Get-WinEvent -ListLog. Reports
    maximum configured size and retention mode. It does not estimate current
    usage or assert how long events will remain available.
.PARAMETER LogName
    Names of classic event logs to inspect. Defaults to Application, System,
    and Security.
.PARAMETER MinimumSizeMB
    Review threshold for configured maximum size. Default: 64 MiB.
.PARAMETER OutputDirectory
    Parent folder for a unique CSV, JSON, and log report folder.
#>
[CmdletBinding()]
param(
    [ValidateSet('Application', 'System', 'Security')][string[]]$LogName = @('Application', 'System', 'Security'),
    [ValidateRange(1, 1048576)][int]$MinimumSizeMB = 64,
    [ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path (Get-Location).Path 'reports')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This audit requires Windows.' }

$now = [DateTimeOffset]::UtcNow
$minimumBytes = [long]$MinimumSizeMB * 1MB
$rows = @(foreach ($name in ($LogName | Select-Object -Unique)) {
    try {
        $log = Get-WinEvent -ListLog $name -ErrorAction Stop
        if ($null -eq $log) { throw 'No log configuration returned.' }
        $maxBytes = [long]$log.MaximumSizeInBytes
        $assessment = if ($log.IsEnabled -eq $false) {
            'DisabledReview'
        } elseif ($maxBytes -le 0) {
            'UnknownMaximumReview'
        } elseif ($maxBytes -lt $minimumBytes) {
            'BelowThresholdReview'
        } else {
            'ConfigurationRecorded'
        }
        [pscustomobject]@{
            ComputerName = [Environment]::MachineName
            LogName = $name
            IsEnabled = $log.IsEnabled
            LogMode = [string]$log.LogMode
            MaximumSizeInBytes = $maxBytes
            RecordCount = $log.RecordCount
            Assessment = $assessment
            Error = ''
            AuditedAtUtc = $now.ToString('o')
        }
    } catch {
        [pscustomobject]@{
            ComputerName = [Environment]::MachineName
            LogName = $name
            IsEnabled = $null
            LogMode = ''
            MaximumSizeInBytes = $null
            RecordCount = $null
            Assessment = 'ReadFailedReview'
            Error = $_.Exception.Message
            AuditedAtUtc = $now.ToString('o')
        }
    }
})
if ($rows.Count -eq 0) { throw 'No log names were supplied; no report was written.' }

$parent = [System.IO.Path]::GetFullPath($OutputDirectory)
$runId = '{0}-{1}' -f $now.ToString('yyyyMMddTHHmmssZ'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $parent $runId
$null = New-Item -Path $runDirectory -ItemType Directory -ErrorAction Stop
$csvPath = Join-Path $runDirectory 'event-log-capacity.csv'
$jsonPath = Join-Path $runDirectory 'event-log-capacity.json'
$logPath = Join-Path $runDirectory 'audit.log'
try {
    $rows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    [pscustomobject]@{
        ComputerName = [Environment]::MachineName
        AuditedAtUtc = $now.ToString('o')
        MinimumSizeMB = $MinimumSizeMB
        Logs = $rows
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding UTF8 -ErrorAction Stop
    @(
        "TimestampUtc=$($now.ToString('o'))"
        "ComputerName=$([Environment]::MachineName)"
        "LogCount=$($rows.Count)"
        "ReviewCount=$(@($rows | Where-Object Assessment -ne 'ConfigurationRecorded').Count)"
    ) | Set-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
} catch {
    throw "Report writing failed in '$runDirectory': $($_.Exception.Message)"
}
[pscustomobject]@{
    LogCount = $rows.Count
    ReviewCount = @($rows | Where-Object Assessment -ne 'ConfigurationRecorded').Count
    RunDirectory = $runDirectory
    CsvPath = $csvPath
    JsonPath = $jsonPath
    LogPath = $logPath
}
