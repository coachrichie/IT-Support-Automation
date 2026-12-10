$ErrorActionPreference = 'Stop'
$audit = Join-Path $PSScriptRoot 'Get-DefenderSignatureFreshnessAudit.ps1'

$cases = @(
    @{ Name = 'age below the limit'; Input = @{ AntivirusSignatureAge = 1 }; Limit = 2; Expected = 'WithinThreshold' }
    @{ Name = 'age exactly at the limit'; Input = @{ AntivirusSignatureAge = 2 }; Limit = 2; Expected = 'WithinThreshold' }
    @{ Name = 'age above the limit'; Input = @{ AntivirusSignatureAge = 3 }; Limit = 2; Expected = 'Stale' }
    @{ Name = 'missing age'; Input = @{}; Limit = 2; Expected = 'Unknown' }
    @{ Name = 'negative age'; Input = @{ AntivirusSignatureAge = -1 }; Limit = 2; Expected = 'Unknown' }
    @{ Name = 'invalid text'; Input = @{ AntivirusSignatureAge = 'invalid' }; Limit = 2; Expected = 'Unknown' }
    @{ Name = 'unknown sentinel'; Input = @{ AntivirusSignatureAge = [uint32]::MaxValue }; Limit = 2; Expected = 'Unknown' }
    @{ Name = 'fractional age'; Input = @{ AntivirusSignatureAge = 2.5 }; Limit = 2; Expected = 'Unknown' }
    @{ Name = 'zero age with zero limit'; Input = @{ AntivirusSignatureAge = 0 }; Limit = 0; Expected = 'WithinThreshold' }
)

foreach ($case in $cases) {
    $result = & $audit -StatusSnapshot ([pscustomobject]$case.Input) -MaxSignatureAgeDays $case.Limit
    if ($result.SignatureStatus -ne $case.Expected -or $result.Source -ne 'ProvidedSnapshot') {
        throw "Failed: $($case.Name). Expected $($case.Expected); got $($result.SignatureStatus)."
    }
}
Write-Output "$($cases.Count) offline cases passed."
