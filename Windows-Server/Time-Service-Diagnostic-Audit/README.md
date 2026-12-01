# Windows Time Service Diagnostic Audit

## Zweck

Dieser lesende Audit sammelt den Status des lokalen Windows-Zeitdienstes und die Ausgaben von `w32tm /query /source`, `/status`, `/peers` und `/configuration`. Er unterstützt die Eingrenzung von Zeitproblemen bei Domänenanmeldung, Kerberos und Zertifikaten. Er misst **keinen** unabhängigen Zeitversatz und bestätigt keine korrekte Synchronisierung.

## Voraussetzungen, Module und Berechtigungen

- Windows Server mit Windows PowerShell 5.1 oder PowerShell 7 auf Windows; `w32tm.exe` und der Dienst `W32Time` müssen vorhanden sein.
- Keine zusätzlichen PowerShell-Module. Verwendet `Microsoft.PowerShell.Management` (`Get-Service`) und das Windows-Bordmittel `w32tm.exe`.
- Ein lokales Konto mit Leserechten für Dienststatus und Zeitdienst-Abfragen genügt, sofern die lokale Richtlinie diese Abfragen zulässt. Administratorrechte sind nicht grundsätzlich erforderlich. Für einen geschützten Ausgabeordner werden entsprechende Schreibrechte benötigt.
- Es findet keine Remote-Verbindung statt; auf jedem Zielsystem lokal oder in einer separat autorisierten Remotesitzung ausführen.

## Parameter und Beispiele

| Parameter | Standard | Bedeutung |
|---|---|---|
| `-OutputDirectory` | `./reports` | Übergeordneter Ordner für einen neuen, eindeutigen Laufordner. |

```powershell
.\Get-TimeServiceDiagnosticAudit.ps1
.\Get-TimeServiceDiagnosticAudit.ps1 -OutputDirectory 'C:\AuditReports'
```

## Ausgabe, Logging und Validierung

Der Lauf erzeugt einen eindeutigen Unterordner mit `time-service-diagnostic.json` und `audit.log` und gibt die Pfade als Objekt zurück. JSON enthält die vollständigen lokalen Abfrageausgaben und Exitcodes. Das Log enthält nur Metadaten und Exitcodes. `QueriesSucceededReviewOutput` bedeutet nur, dass die Abfragen erfolgreich waren; die Werte sind manuell gegen Domänenrolle, vorgesehene Quelle und Standortvorgaben zu bewerten. `ServiceNotRunning` und `QueryFailedReviewRequired` erfordern Nachprüfung.

Validierung: JSON öffnen, Exitcodes prüfen, Dienststatus und Zeitquelle mit der dokumentierten Sollkonfiguration vergleichen. Bei Bedarf die Abfragen einzeln mit `w32tm /query /status /verbose` nachvollziehen. Das Skript parst die sprachabhängige Konsolenausgabe bewusst nicht.

## Fehlerbehandlung und Sicherheit

Fehlendes `w32tm.exe`, fehlender Dienst und unbeschreibbarer Ausgabeort führen zu einem Fehler. Fehlgeschlagene `w32tm`-Abfragen werden mit Exitcode und Ausgabe protokolliert, ohne einen gesunden Zeitdienst zu behaupten. Es werden ausschließlich `/query`-Aufrufe ausgeführt, keine Konfiguration, kein Resync und kein Dienstneustart. Bericht und Log können interne Rechnernamen, Peers und Zeitquellen enthalten; nur geschützt speichern und vor Weitergabe prüfen. Das Repository enthält keine produktiven Umgebungsdaten.

## Einschränkungen und Rollback

Die Abfragen zeigen eine Momentaufnahme. Sie prüfen keinen End-to-End-Zeitversatz und keine Kerberos-Funktion. Je nach Berechtigung oder Richtlinie können einzelne Abfragen fehlschlagen. Es gibt keine Konfigurationsänderung zurückzunehmen; zur Entfernung des Berichts den erzeugten Laufordner nach lokaler Aufbewahrungsregel löschen.

## Microsoft-Dokumentation

- [Windows Time Service Tools and Settings](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings)
