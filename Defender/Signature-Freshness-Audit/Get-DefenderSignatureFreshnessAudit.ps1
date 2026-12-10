#requires -Version 5.1
[CmdletBinding(DefaultParameterSetName = 'Live')]
param(
    [ValidateRange(0, 365)]
    [int]$MaxSignatureAgeDays = 2,

    [Parameter(Mandatory, ParameterSetName = 'Snapshot')]
    [ValidateNotNull()]
    [psobject]$StatusSnapshot
)

$source = 'ProvidedSnapshot'
$readError = $null
if ($PSCmdlet.ParameterSetName -eq 'Live') {
    $source = 'LocalDefender'
    try {
        $StatusSnapshot = Defender\Get-MpComputerStatus -ErrorAction Stop
    }
    catch {
        $readError = $_.FullyQualifiedErrorId
    }
}

$status = 'Unknown'
$ageDays = $null
$signatureVersion = $null
if ($null -ne $readError) {
    $status = 'Unavailable'
}
elseif ($null -ne $StatusSnapshot) {
    $ageProperty = $StatusSnapshot.PSObject.Properties['AntivirusSignatureAge']
    $versionProperty = $StatusSnapshot.PSObject.Properties['AntivirusSignatureVersion']
    if ($null -ne $versionProperty) {
        $signatureVersion = $versionProperty.Value
    }

    $parsedAge = [uint32]0
    if ($null -ne $ageProperty -and
        [uint32]::TryParse([string]$ageProperty.Value, [ref]$parsedAge) -and
        $parsedAge -lt [uint32]::MaxValue) {
        $ageDays = $parsedAge
        $status = if ($ageDays -gt $MaxSignatureAgeDays) { 'Stale' } else { 'WithinThreshold' }
    }
}

[pscustomobject]@{
    Source = $source
    SignatureStatus = $status
    SignatureAgeDays = $ageDays
    SignatureVersion = $signatureVersion
    MaxSignatureAgeDays = $MaxSignatureAgeDays
    ErrorId = $readError
}
