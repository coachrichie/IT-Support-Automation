#Requires -Version 5.1
<#
.SYNOPSIS
    Collects a read-only Windows Time service diagnostic snapshot.
.DESCRIPTION
    Reads the local W32Time service and runs only w32tm /query commands. The
    localized command output is retained as evidence rather than parsed into
    potentially misleading health claims. Writes a unique JSON and log folder.
.PARAMETER OutputDirectory
    Parent directory for the unique report folder. Defaults to ./reports.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path (Get-Location).Path 'reports')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
    throw 'This audit requires Windows.'
}
$tool = Get-Command w32tm.exe -ErrorAction SilentlyContinue
if (-not $tool) { throw 'w32tm.exe was not found. Run this audit on a supported Windows host.' }

$now = [DateTimeOffset]::UtcNow
$service = Get-Service -Name W32Time -ErrorAction Stop
$queries = [ordered]@{}
foreach ($query in @('source', 'status', 'peers', 'configuration')) {
    $output = @(& $tool.Source /query ("/$query") 2>&1 | ForEach-Object { [string]$_ })
    $code = $LASTEXITCODE
    $queries[$query] = [pscustomobject]@{
        ExitCode = $code
        Output = ($output -join [Environment]::NewLine)
    }
}

$assessment = if ($service.Status -ne 'Running') {
    'ServiceNotRunning'
} elseif (@($queries.Values | Where-Object { $_.ExitCode -ne 0 }).Count -gt 0) {
    'QueryFailedReviewRequired'
} else {
    'QueriesSucceededReviewOutput'
}

$result = [pscustomobject]@{
    ComputerName = [Environment]::MachineName
    AuditedAtUtc = $now.ToString('o')
    ServiceName = 'W32Time'
    ServiceStatus = [string]$service.Status
    Assessment = $assessment
    Queries = $queries
}
$parent = [System.IO.Path]::GetFullPath($OutputDirectory)
$runId = '{0}-{1}' -f $now.ToString('yyyyMMddTHHmmssZ'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $parent $runId
$null = New-Item -Path $runDirectory -ItemType Directory -ErrorAction Stop
$jsonPath = Join-Path $runDirectory 'time-service-diagnostic.json'
$logPath = Join-Path $runDirectory 'audit.log'
try {
    $result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $jsonPath -Encoding UTF8 -ErrorAction Stop
    @(
        "TimestampUtc=$($now.ToString('o'))"
        "ComputerName=$([Environment]::MachineName)"
        "ServiceStatus=$($service.Status)"
        "Assessment=$assessment"
        "QueryExitCodes=$((@($queries.GetEnumerator() | ForEach-Object { "$($_.Key):$($_.Value.ExitCode)" })) -join ',')"
    ) | Set-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
} catch {
    throw "Report writing failed in '$runDirectory': $($_.Exception.Message)"
}
[pscustomobject]@{
    Assessment = $assessment
    RunDirectory = $runDirectory
    JsonPath = $jsonPath
    LogPath = $logPath
}
