# Microsoft Defender Antivirus Signature Freshness Audit

Read-only PowerShell audit for the age of Microsoft Defender Antivirus security intelligence on a local Windows host. It checks whether the age reported by Defender exceeds a threshold in whole days. The result is a freshness signal for support triage, not a verdict on protection, device health, or update-channel compliance.

## Requirements

- Verified with PowerShell 7 on Windows. The script targets Windows PowerShell 5.1 syntax as well, but local execution policy prevented runtime verification under 5.1.
- Live mode requires the Windows Defender PowerShell module and permission to read local status.
- Snapshot mode and the offline tests require no Defender module, elevated access, or network connection.

## Run

```powershell
.\Get-DefenderSignatureFreshnessAudit.ps1
.\Get-DefenderSignatureFreshnessAudit.ps1 -MaxSignatureAgeDays 1
.\Get-DefenderSignatureFreshnessAudit.ps1 -StatusSnapshot ([pscustomobject]@{
    AntivirusSignatureAge = 3
    AntivirusSignatureVersion = '1.2.3.4'
})
```

`MaxSignatureAgeDays` defaults to 2 and accepts 0–365. Equality is within the threshold. `StatusSnapshot` accepts an object with `AntivirusSignatureAge` and an optional `AntivirusSignatureVersion`; results from provided data are marked `ProvidedSnapshot`.

| Result | Meaning |
|---|---|
| `WithinThreshold` | Reported signature age does not exceed the threshold. |
| `Stale` | Reported signature age exceeds the threshold. Review the intended update policy and recent update failures. |
| `Unknown` | Age is missing, invalid, or the maximum unsigned 32-bit value. |
| `Unavailable` | Local Defender status could not be read. Inspect `ErrorId`. |

Results are emitted as objects to the pipeline. Automation callers should inspect `SignatureStatus` explicitly. A stale or inaccessible result does not terminate the script. No settings, signatures, or services are changed, and the script creates no files. No rollback is needed. Handle any downstream logs under local retention rules.

## Verify offline

```powershell
.\Test-DefenderSignatureFreshnessAudit.ps1
```

Source: [Microsoft Learn – Get-MpComputerStatus](https://learn.microsoft.com/en-us/powershell/module/defender/get-mpcomputerstatus?view=windowsserver2025-ps).
