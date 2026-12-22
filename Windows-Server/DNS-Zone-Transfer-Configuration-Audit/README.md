# DNS Zone Transfer Configuration Audit

## Zweck

Der lokale, lesende Audit inventarisiert die Zonentransfer-Einstellung (`SecureSecondaries`) primärer Windows-DNS-Zonen. Er hilft beim Support und bei der Vorbereitung einer Härtung: Freigaben an beliebige Server werden als Review-Fall sichtbar. Er liest weder Zoneninhalte noch überträgt er Zonen; die Adressen berechtigter Sekundärserver erscheinen nicht im Report.

## Voraussetzungen, Modul, Rollen und minimale Berechtigungen

- Windows PowerShell 5.1 oder PowerShell 7 auf einem Windows-DNS-Server mit dem integrierten Modul `DnsServer`; Offline-Tests funktionieren mit `-InputJson` ohne DNS-Rolle.
- Lokale Leseberechtigung für `Get-DnsServerZone`, Schreibrecht nur für den gewählten Ausgabeordner. Auf gehärteten Servern kann eine zugewiesene DNS-Leserolle nötig sein. Keine Microsoft-365-/Azure-Rolle und kein DNS-Schreibrecht erforderlich.
- Das Skript fragt ausschließlich den lokalen DNS-Server ab und verwendet keine Remote-CIM-Sitzung.

## Parameter

| Parameter | Zweck |
|---|---|
| `-OutputDirectory` | Ordner für CSV, JSON und Log; Standard `DnsZoneTransferAudit` im aktuellen Verzeichnis. |
| `-InputJson` | Lokale synthetische Fixture statt Live-Abfrage. |

## Beispiele

```powershell
.\Get-DnsZoneTransferConfigurationAudit.ps1 -OutputDirectory C:\Audit\DnsTransfers
.\Get-DnsZoneTransferConfigurationAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\audit
```

Synthetische Offline-Fixture (Dokumentationsadressen, keine Kundendaten):

```json
{
  "Zones": [
    { "ZoneName": "example.test", "ZoneType": "Primary", "SecureSecondaries": "NoTransfer", "SecondaryServers": [] },
    { "ZoneName": "example.invalid", "ZoneType": "Primary", "SecureSecondaries": "TransferToSecureServers", "SecondaryServers": ["192.0.2.53"] }
  ]
}
```

## Bewertung und Validierung

| Status | Bedeutung |
|---|---|
| `Disabled` | `NoTransfer`: Zonentransfer laut Einstellung ausgeschaltet. |
| `ReviewOpen` | `TransferAnyServer`: Übertragung an beliebige Server konfiguriert. |
| `ReviewNsList` | `TransferToZoneNameServer`: nur NS-Server; NS-Einträge fachlich prüfen. |
| `Restricted` | `TransferToSecureServers` und mindestens ein Sekundärserver sichtbar; Liste separat prüfen. |
| `ReviewMissingList` | Eingeschränkter Modus, aber keine Serverliste sichtbar. |
| `Unknown` | Transfermodus nicht lesbar; manuelle Prüfung nötig. |
| `NoPrimaryZones` | Keine primäre Zone in der Abfrage. |

Sekundäre und Stub-Zonen werden nicht bewertet. Die Fixture muss ein `Zones`-Array mit eindeutigen Namen primärer Zonen enthalten. Vergleichen Sie die Befunde bei Bedarf manuell mit `Get-DnsServerZone | Select-Object ZoneName,ZoneType,SecureSecondaries,SecondaryServers`. Prüfen Sie Zonen-NS-Einträge und eventuelle Server-/Zonen-Transfer-Policies gesondert. Ein `Restricted`-Befund ist keine vollständige Sicherheitsfreigabe.

## Logging, Fehlerbehandlung und Sicherheit

Die Dateien erhalten einen UTC-Zeitstempel. Das Log enthält Quelle, Zeilenzahl und Review-Zahl. Lese-, Eingabe- und Schreibfehler beenden mit Exitcode 1. Das Skript enthält ausschließlich lesende DNS-Cmdlets; es startet keinen Zonentransfer und verändert keine Einstellungen. Zonennamen können intern sensibel sein: Ausgaben schützen und nicht öffentlich hochladen. Beispiele enthalten keine Zugangsdaten, Tokens oder Tenant-IDs.

## Einschränkungen und Rollback

Der Audit misst keinen tatsächlichen Zonentransfer, keine Netzfilter, keine Transfer-Policies und keine externen DNS-Implementierungen. Er interpretiert die sichtbaren Zoneneinstellungen, nicht die gesamte effektive Zugriffskette. Keine Konfiguration wird verändert; ein Konfigurations-Rollback ist nicht erforderlich. Erzeugte CSV-, JSON- und Logdateien nach lokaler Aufbewahrungsregel entfernen.

## Quellen

- [Microsoft Learn: Get-DnsServerZone](https://learn.microsoft.com/en-us/powershell/module/dnsserver/get-dnsserverzone)
- [Microsoft Learn: Set-DnsServerPrimaryZone und SecureSecondaries-Werte](https://learn.microsoft.com/en-us/powershell/module/dnsserver/set-dnsserverprimaryzone)
- [Microsoft Learn: Get-DnsServerZoneTransferPolicy](https://learn.microsoft.com/en-us/powershell/module/dnsserver/get-dnsserverzonetransferpolicy)
