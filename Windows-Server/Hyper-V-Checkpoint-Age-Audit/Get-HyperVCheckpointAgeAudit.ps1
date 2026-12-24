#Requires -Version 5.1
<#
.SYNOPSIS
    Inventories local Hyper-V checkpoints and flags old or future timestamps.
.DESCRIPTION
    Reads Get-VM and Get-VMSnapshot, or an offline JSON fixture. Never removes,
    applies, or creates checkpoints. Exports CSV, JSON, and a short log.
#>
[CmdletBinding()]
param(
    [Parameter()][ValidateRange(1,3650)][int]$MaxAgeDays = 14,
    [Parameter()][ValidateNotNullOrEmpty()][string]$OutputDirectory = (Join-Path $PWD 'HyperVCheckpointAudit'),
    [Parameter()][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$InputJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Convert-ToUtcTimestamp {
    param([object]$Value)
    if ($Value -is [datetime]) { return $Value.ToUniversalTime() }
    if ($Value -isnot [string] -or $Value -notmatch '(Z|[+-][0-9]{2}:[0-9]{2})$') {
        throw 'CreationTimeUtc must be a timestamp with an explicit UTC offset.'
    }
    $parsed = [datetimeoffset]::MinValue
    if (-not [datetimeoffset]::TryParse(
        $Value, [cultureinfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::None, [ref]$parsed)) {
        throw 'CreationTimeUtc is not a valid timestamp.'
    }
    return $parsed.UtcDateTime
}

try {
    $source = 'LocalHost'
    $computer = $env:COMPUTERNAME
    if ($InputJson) {
        $data = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $data -or $null -eq $data.PSObject.Properties['VirtualMachines'] -or
            $data.VirtualMachines -isnot [array]) {
            throw 'Fixture requires a VirtualMachines array.'
        }
        $virtualMachines = @($data.VirtualMachines)
        $source = 'OfflineFixture'
        $computer = 'OfflineFixture'
    }
    else {
        if (-not (Get-Command Get-VM -ErrorAction SilentlyContinue) -or
            -not (Get-Command Get-VMSnapshot -ErrorAction SilentlyContinue)) {
            throw 'Hyper-V read cmdlets unavailable. Run on a Hyper-V host or use -InputJson.'
        }
        $virtualMachines = @(Get-VM -ErrorAction Stop)
    }

    $now = (Get-Date).ToUniversalTime()
    $checked = $now.ToString('o')
    $seenVMs = @{}
    $results = New-Object 'System.Collections.Generic.List[object]'
    foreach ($vm in $virtualMachines) {
        if ($null -eq $vm -or $null -eq $vm.PSObject.Properties['Name'] -or
            $vm.Name -isnot [string] -or [string]::IsNullOrWhiteSpace($vm.Name)) {
            throw 'Every virtual machine needs a nonempty string Name.'
        }
        $name = [string]$vm.Name
        $key = $name.ToUpperInvariant()
        if ($seenVMs.ContainsKey($key)) { throw "Duplicate VM Name: $name" }
        $seenVMs[$key] = $true
        if ($InputJson) {
            $checkpointsProperty = $vm.PSObject.Properties['Checkpoints']
            if ($null -eq $checkpointsProperty -or $checkpointsProperty.Value -isnot [array]) {
                throw "Checkpoints must be an array for VM $name."
            }
            $checkpoints = @($checkpointsProperty.Value)
        }
        else {
            $checkpoints = @(Get-VMSnapshot -VM $vm -ErrorAction Stop)
        }
        if ($checkpoints.Count -eq 0) {
            $results.Add([pscustomobject]@{
                Computer = $computer; VMName = $name; CheckpointName = ''
                SnapshotType = ''; CreatedAtUtc = ''; AgeDays = $null
                MaxAgeDays = $MaxAgeDays; Status = 'NoCheckpoints'; CheckedAtUtc = $checked
            })
            continue
        }
        foreach ($checkpoint in $checkpoints) {
            if ($null -eq $checkpoint -or $null -eq $checkpoint.PSObject.Properties['Name'] -or
                $checkpoint.Name -isnot [string] -or [string]::IsNullOrWhiteSpace($checkpoint.Name)) {
                throw "Checkpoint Name missing for VM $name."
            }
            if ($InputJson) {
                $creation = $checkpoint.PSObject.Properties['CreationTimeUtc']
                if ($null -eq $creation) { throw "CreationTimeUtc missing for VM $name." }
                $created = Convert-ToUtcTimestamp $creation.Value
            }
            else {
                $creation = $checkpoint.PSObject.Properties['CreationTime']
                if ($null -eq $creation -or $null -eq $creation.Value) {
                    throw "CreationTime missing for VM $name."
                }
                $created = Convert-ToUtcTimestamp $creation.Value
            }
            $typeProperty = $checkpoint.PSObject.Properties['SnapshotType']
            $type = if ($null -eq $typeProperty -or $null -eq $typeProperty.Value) {
                'Unknown'
            } else { [string]$typeProperty.Value }
            $ageRaw = ($now - $created).TotalDays
            $age = [math]::Round($ageRaw, 2)
            $status = if ($created -gt $now.AddMinutes(5)) { 'ReviewFuture' }
                      elseif ($ageRaw -gt $MaxAgeDays) { 'ReviewOld' }
                      else { 'Recent' }
            $results.Add([pscustomobject]@{
                Computer = $computer; VMName = $name
                CheckpointName = [string]$checkpoint.Name; SnapshotType = $type
                CreatedAtUtc = $created.ToString('o'); AgeDays = $age
                MaxAgeDays = $MaxAgeDays; Status = $status; CheckedAtUtc = $checked
            })
        }
    }
    if ($results.Count -eq 0) {
        $results.Add([pscustomobject]@{
            Computer = $computer; VMName = ''; CheckpointName = ''
            SnapshotType = ''; CreatedAtUtc = ''; AgeDays = $null
            MaxAgeDays = $MaxAgeDays; Status = 'NoVirtualMachines'; CheckedAtUtc = $checked
        })
    }

    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssfffZ')
    $base = Join-Path $OutputDirectory "HyperVCheckpointAudit-$stamp"
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        $results | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    }
    else {
        $results | Export-Csv -LiteralPath "$base.csv" -Encoding UTF8 -ErrorAction Stop
    }
    $results | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$base.json" -Encoding UTF8 -ErrorAction Stop
    @(
        "[$checked] Source=$source; Computer=$computer; Rows=$($results.Count); MaxAgeDays=$MaxAgeDays",
        "[$checked] ReviewOld=$(@($results | Where-Object Status -eq 'ReviewOld').Count); ReviewFuture=$(@($results | Where-Object Status -eq 'ReviewFuture').Count)",
        "[$checked] Output=$base"
    ) | Set-Content -LiteralPath "$base.log" -Encoding UTF8 -ErrorAction Stop
    $results
}
catch {
    Write-Error -Message "Hyper-V checkpoint audit failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
