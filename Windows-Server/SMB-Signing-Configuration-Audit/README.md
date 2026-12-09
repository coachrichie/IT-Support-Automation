# SMB Signing Configuration Audit

## Zweck

Der Audit liest auf **dem lokalen Windows-Server** aus, ob SMB-Signierung für eingehende Server- und ausgehende Client-Verbindungen erforderlich ist. Er meldet zusätzlich, ob der SMB1-Server aktiviert ist. `Review` ist ein Prüfhinweis, keine automatische Änderung oder Aussage über tatsächlich ausgehandelte Verbindungen. Geeignet für Second-Level-Support und Systems Engineering bei Dateifreigabe- oder Hardening-Tickets.

## Voraussetzungen, Module, Rollen und Berechtigungen

- Windows Server mit Windows PowerShell 5.1 oder neuer und dem integrierten Modul `SmbShare`; die beiden `Get-Smb*Configuration`-Cmdlets müssen verfügbar sein.
- Lokale Anmeldung mit Leserechten für die SMB-Konfiguration und Schreibrecht **nur** auf das gewählte Ausgabeverzeichnis. Bei Berechtigungsfehlern PowerShell mit einem dafür freigegebenen Administratorkonto ausführen; keine Domänen- oder Tenant-Rolle wird benötigt.
- Offline-Testmodus: PowerShell 5.1+ ohne `SmbShare`, keine Anmeldung und keine Netzwerkverbindung.
- Keine Installation zusätzlicher Module, keine Credentials, keine Remoting-Konfiguration.

## Parameter

| Parameter | Bedeutung |
| --- | --- |
| `-OutputDirectory` | Ziel für CSV, JSON und Log; Standard: `SmbSigningAudit` im aktuellen Verzeichnis. |
| `-InputJson` | Lokale JSON-Testdaten statt Live-Abfrage. Erfordert `Server.RequireSecuritySignature`, `Server.EnableSMB1Protocol` und `Client.RequireSecuritySignature` als echte JSON-Booleans. |

## Beispiele

```powershell
.\Get-SmbSigningConfigurationAudit.ps1 -OutputDirectory C:\AuditOutput
```

```powershell
@'
{"Server":{"RequireSecuritySignature":true,"EnableSMB1Protocol":false},"Client":{"RequireSecuritySignature":false}}
'@ | Set-Content .\fixture.json -Encoding UTF8
.\Get-SmbSigningConfigurationAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\AuditOutput
```

## Logging, Fehlerbehandlung und Validierung

Jeder Lauf erzeugt drei Dateien mit UTC-Zeitstempel: `.csv` und `.json` mit drei Prüfreihen sowie `.log` mit Quelle und Anzahl der `Review`-Hinweise. Fehler bei Eingabe, Cmdlets oder Ausgabe werden gemeldet; der Prozess endet mit Code 1. Das Skript verlangt die erwarteten Boolean-Felder explizit und wertet fehlende oder textuelle Werte nicht als `false` um. Im Offline-Modus steht als Rechnername `OfflineFixture`; es werden keine echten Hostdaten übernommen.

Prüfen Sie die Werte gegen `Get-SmbServerConfiguration | Select-Object RequireSecuritySignature,EnableSMB1Protocol` und `Get-SmbClientConfiguration | Select-Object RequireSecuritySignature`. Microsoft beschreibt die Signierungsprüfung mit diesen Cmdlets in [Control SMB signing behavior](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing).

## Sicherheit und Einschränkungen

Das Skript führt ausschließlich `Get`-Cmdlets aus und ändert weder SMB, Firewall noch Gruppenrichtlinien. Die Ausgaben enthalten Rechnername, Boolean-Konfigurationswerte und Zeit, aber keine Freigabenamen, Zugangsdaten oder Schlüssel. Behandeln Sie Berichte dennoch als interne Konfigurationsdaten und wählen Sie ein geschütztes Ausgabeverzeichnis. Der Offline-Modus validiert nur Skriptlogik und Dateiausgabe, nicht die tatsächliche SMB-Konfiguration. Der Audit liest lokale Einstellungen; er prüft keine Aushandlung einzelner SMB-Sitzungen, keine GPO-Ursache und keine entfernten Server. Eine Signierungspflicht kann je nach Windows-Version und Umgebung bereits Standard sein; `Review` erfordert fachliche Bewertung.

## Rollback

Es gibt keine Systemänderung und daher keinen technischen Rollback. Bei Bedarf ausschließlich die erzeugten Auditdateien nach den lokalen Aufbewahrungsregeln löschen. Änderungen an SMB-Einstellungen sind ein separater, genehmigter Change und gehören nicht zu diesem Skript.
