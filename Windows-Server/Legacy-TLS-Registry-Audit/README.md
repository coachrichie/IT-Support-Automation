# Legacy TLS Registry Audit

## Zweck

Der Audit liest auf dem lokalen Windows-Server die Schannel-Registry-Werte für **TLS 1.0 und TLS 1.1**, jeweils für `Server` und `Client`. Er macht ausdrücklich gesetzte Altprotokoll-Konfigurationen für Second-Level-Support und Change-Vorbereitung sichtbar. Er prüft keine tatsächlich ausgehandelten Verbindungen und verändert keine Einstellungen.

## Voraussetzungen, Modul, Rollen und minimale Berechtigungen

- Windows PowerShell 5.1 oder PowerShell 7 auf Windows Server; kein Zusatzmodul. Die integrierte Registry-Provider-Funktion wird verwendet. Für Offline-Tests genügt PowerShell ohne Windows-Registry.
- Ein lokales Konto mit **Leseberechtigung** auf `HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols` und Schreibrecht auf den gewählten Ausgabeordner. Keine Tenant-Rollen, keine Microsoft-Graph-Berechtigungen und kein Registry-Schreibrecht erforderlich.
- Auf dem zu prüfenden Host ausführen; das Skript baut keine Remote-Verbindung auf.

## Parameter

| Parameter | Zweck |
|---|---|
| `-OutputDirectory` | Ordner für CSV, JSON und Log; Standard `LegacyTlsRegistryAudit` im aktuellen Verzeichnis. |
| `-InputJson` | Lokale Offline-Fixture statt Registry-Abfrage. |

## Beispiele

```powershell
.\Get-LegacyTlsRegistryAudit.ps1 -OutputDirectory C:\Audit\Tls
.\Get-LegacyTlsRegistryAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\audit
```

Vollständige synthetische Fixture:

```json
{
  "Protocols": [
    { "Version": "TLS 1.0", "Role": "Server", "Enabled": 0, "DisabledByDefault": 1 },
    { "Version": "TLS 1.0", "Role": "Client", "Enabled": 0, "DisabledByDefault": 1 },
    { "Version": "TLS 1.1", "Role": "Server", "Enabled": null, "DisabledByDefault": null },
    { "Version": "TLS 1.1", "Role": "Client", "Enabled": 1, "DisabledByDefault": 0 }
  ]
}
```

## Bewertung und Validierung

- `ExplicitlyDisabled`: `Enabled=0` für diese Schannel-Rolle.
- `ReviewEnabled`: `Enabled=1`; Altprotokoll ausdrücklich aktiviert.
- `Unspecified`: `Enabled` fehlt. Der Audit deutet das **nicht** als aktiv oder deaktiviert; Betriebssystemversion und Anwendung müssen gesondert geprüft werden.

`DisabledByDefault` wird als Kontext ausgegeben. Ein ungewöhnliches Wertepaar wird in `Reason` kenntlich gemacht; maßgeblich für die obige Einordnung ist allein `Enabled`. Die Offline-Fixture muss alle vier Rollen/Versionen einmalig enthalten. Zulässige Werte sind 0, 1 oder `null`. Vergleichen Sie einen Live-Befund bei Bedarf manuell mit den vier Schannel-Registry-Schlüsseln und testen Sie betroffene Anwendungen sowie Gegenstellen vor einem Change.

## Logging, Fehlerbehandlung und Sicherheit

CSV, JSON und Log erhalten UTC-Zeitstempel. Das Log enthält Quelle und Statuszahlen. Fehler beim Lesen, bei ungültiger Fixture oder beim Schreiben führen zu Exitcode 1. Der Audit liest nur die genannten Schlüssel und schreibt ausschließlich die Ausgabedateien. Rechnernamen im Bericht können interne Informationen sein: Ausgaben geschützt ablegen und nicht öffentlich hochladen. Skript und Beispiele enthalten keine Zugangsdaten, Tokens oder Tenant-IDs.

## Einschränkungen und Rollback

Die Registry-Werte belegen keine tatsächliche TLS-Nutzung, keine Unterstützung durch alle Anwendungen und keinen Neustart-/Policy-Zustand. Schannel-fremde TLS-Stacks sind nicht abgedeckt. Fehlende Werte hängen von Windows-Version und Standardeinstellungen ab. Der Audit selbst ändert keine Konfiguration; ein Konfigurations-Rollback ist nicht erforderlich. Erzeugte CSV-, JSON- und Logdateien nach lokaler Aufbewahrungsregel entfernen.

## Quellen

- [Microsoft Learn: Transport Layer Security registry settings](https://learn.microsoft.com/en-us/windows-server/security/tls/tls-registry-settings)
- [Microsoft Learn: Manage SSL/TLS protocols and cipher suites for AD FS](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/manage-ssl-protocols-in-ad-fs)
- [Microsoft Learn: TLS 1.0 and TLS 1.1 deprecation in Windows](https://learn.microsoft.com/en-us/windows/win32/secauthn/tls-10-11-deprecation-in-windows)
