#Requires -Version 7.2
<#
.SYNOPSIS
    Audits expiry metadata of current Key Vault secret versions in one named vault.
.DESCRIPTION
    Lists secret metadata only. Never requests secret values, specific versions,
    or recovery data, and does not modify the vault.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z][A-Za-z0-9-]{1,22}[A-Za-z0-9]$')]
    [string]$VaultName,
    [ValidateRange(1, 365)]
    [int]$WarningDays = 30,
    [ValidateNotNullOrEmpty()]
    [string]$OutputDirectory = (Join-Path (Get-Location).Path 'reports')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
foreach ($commandName in @('Get-AzContext', 'Get-AzKeyVault', 'Get-AzKeyVaultSecret')) {
    if (-not (Get-Command $commandName -ErrorAction SilentlyContinue)) { throw "Required command $commandName is unavailable. Install Az.Accounts and Az.KeyVault." }
}
$context = Get-AzContext
if ($null -eq $context -or $null -eq $context.Subscription -or [string]::IsNullOrWhiteSpace([string]$context.Subscription.Id)) {
    throw 'No Azure subscription is selected. Run Connect-AzAccount and Set-AzContext first.'
}
$subscriptionId = [string]$context.Subscription.Id
$vault = Get-AzKeyVault -VaultName $VaultName -DefaultProfile $context -ErrorAction Stop
if ($null -eq $vault -or [string]::IsNullOrWhiteSpace([string]$vault.ResourceId)) { throw 'Vault could not be resolved in the selected subscription.' }
$expectedPrefix = "/subscriptions/$subscriptionId/"
if (-not ([string]$vault.ResourceId).StartsWith($expectedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Vault is not in the selected subscription; no report was written.'
}

# No -Name and no -AsPlainText: this invocation lists current-version metadata.
$secrets = @(Get-AzKeyVaultSecret -VaultName $VaultName -DefaultProfile $context -ErrorAction Stop)
$now = [DateTimeOffset]::UtcNow
$rows = @(foreach ($secret in $secrets) {
    $name = [string]$secret.Name
    if ([string]::IsNullOrWhiteSpace($name)) { throw 'A secret metadata item has no name; audit stopped.' }
    $expires = $null
    if ($null -ne $secret.Expires) { $expires = ([DateTimeOffset]$secret.Expires).ToUniversalTime() }
    $enabled = [string]$secret.Enabled
    $daysRemaining = $null
    if ($null -ne $expires) { $daysRemaining = [int][Math]::Floor(($expires - $now).TotalDays) }
    $assessment = if ($null -eq $expires) {
        'NoExpiryReview'
    } elseif ($expires -le $now) {
        'Expired'
    } elseif ($expires -le $now.AddDays($WarningDays)) {
        'ExpiringSoon'
    } elseif ($enabled -eq 'False') {
        'DisabledReview'
    } elseif ($enabled -eq 'True') {
        'FutureExpiry'
    } else {
        'UnknownReviewRequired'
    }
    [pscustomobject]@{
        SubscriptionId = $subscriptionId
        VaultName = $VaultName
        SecretName = $name
        Enabled = $enabled
        ExpiresAtUtc = if ($null -ne $expires) { $expires.ToString('o') } else { '' }
        DaysRemaining = $daysRemaining
        Assessment = $assessment
        AuditedAtUtc = $now.ToString('o')
    }
})
if ($rows.Count -gt 0 -and @($rows.SecretName | Select-Object -Unique).Count -ne $rows.Count) {
    throw 'Duplicate secret names returned; no report was written.'
}

$parent = [System.IO.Path]::GetFullPath($OutputDirectory)
$runId = '{0}-{1}' -f $now.ToString('yyyyMMddTHHmmssZ'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $parent $runId
$null = New-Item -Path $runDirectory -ItemType Directory -ErrorAction Stop
$csvPath = Join-Path $runDirectory 'secret-expiry-metadata.csv'
$jsonPath = Join-Path $runDirectory 'secret-expiry-metadata.json'
$logPath = Join-Path $runDirectory 'audit.log'
try {
    if ($rows.Count -gt 0) {
        $rows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
    } else {
        '"SubscriptionId","VaultName","SecretName","Enabled","ExpiresAtUtc","DaysRemaining","Assessment","AuditedAtUtc"' |
            Set-Content -LiteralPath $csvPath -Encoding UTF8 -ErrorAction Stop
    }
    [pscustomobject]@{SubscriptionId=$subscriptionId;VaultName=$VaultName;AuditedAtUtc=$now.ToString('o');WarningDays=$WarningDays;SecretCount=$rows.Count;Secrets=$rows} |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding UTF8 -ErrorAction Stop
    @("TimestampUtc=$($now.ToString('o'))", "SubscriptionId=$subscriptionId", "VaultName=$VaultName", "SecretCount=$($rows.Count)", 'Result=Success') |
        Set-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
} catch {
    throw "Report writing failed in '$runDirectory': $($_.Exception.Message)"
}

[pscustomobject]@{VaultName=$VaultName;SecretCount=$rows.Count;RunDirectory=$runDirectory;CsvPath=$csvPath;JsonPath=$jsonPath;LogPath=$logPath}
