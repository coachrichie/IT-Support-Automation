# Windows Event Log Capacity Audit

## Zweck

Dieser lesende Audit inventarisiert auf dem lokalen Windows Server die **konfigurierte maximale Größe** von Application, System und Security Event Log. Er markiert deaktivierte Logs, fehlende Leserechte und Konfigurationen unter einem wählbaren Mindestwert als Review-Kandidaten. Der Wert von 64 MiB ist nur ein Beispielschwellenwert; die passende Größe hängt von Ereignisrate, Aufbewahrung und SIEM-Weiterleitung ab.

## Voraussetzungen, Module, Rollen und Berechtigungen

- Windows Server, Windows PowerShell 5.1 oder PowerShell 7 auf Windows.
- Keine Zusatzmodule; `Get-WinEvent` aus `Microsoft.PowerShell.Diagnostics` und Standard-Export-Cmdlets.
- Ein lokales Konto mit Leserechten für die gewählten Logkonfigurationen und Schreibrechten für den Ausgabeort. Security kann erhöhte Rechte erfordern; ein Lesefehler wird sichtbar dokumentiert. Keine Entra-, M365- oder Azure-Rolle erforderlich.
- Keine Remote-Abfrage; für mehrere Server separat in einer autorisierten Remotesitzung ausführen.

## Parameter und Beispiele

| Parameter | Standard | Bedeutung |
|---|---|---|
| `-LogName` | `Application,System,Security` | Auswahl aus diesen drei klassischen Logs. |
| `-MinimumSizeMB` | `64` | Review-Schwelle in MiB für die konfigurierte Maximalgröße. |
| `-OutputDirectory` | `./reports` | Übergeordneter Ordner für einen eindeutigen Laufordner. |

```powershell
.\Get-EventLogCapacityAudit.ps1
.\Get-EventLogCapacityAudit.ps1 -LogName System,Security -MinimumSizeMB 128 -OutputDirectory 'C:\AuditReports'
```

## Ausgabe, Logging, Fehlerbehandlung und Validierung

Jeder Lauf erzeugt einen neuen Ordner mit `event-log-capacity.csv`, `event-log-capacity.json` und `audit.log`. Die Ergebnisspalten enthalten Aktivierung, Retention-Modus, konfigurierte Maximalgröße, Event-Anzahl und Bewertung. Ein Lesefehler für ein einzelnes Log führt zu `ReadFailedReview` mit Fehlermeldung; die übrigen Logs werden weiter ausgewertet. Fehlender Ausgabezugriff bricht den Lauf mit Fehler ab.

Die CSV- und JSON-Werte können mit `Get-WinEvent -ListLog System | Format-List LogName,IsEnabled,LogMode,MaximumSizeInBytes,RecordCount` gegengeprüft werden. `ConfigurationRecorded` sagt nur aus, dass die Konfiguration lesbar ist und die gewählte Mindestgröße erreicht; es ist **keine** Aussage zur tatsächlichen Belegung oder zur Aufbewahrungsdauer. Null bei `RecordCount` ist möglich und wird nicht als 0 interpretiert.

## Sicherheit und Einschränkungen

Es werden keine Ereignisinhalte gelesen und keine Logs geleert oder verändert. Berichte enthalten Rechnernamen und Logkonfigurationen und gehören in einen geschützten Ordner. Der Audit misst nicht die aktuelle `.evtx`-Dateigröße, die Ereignisrate oder die Wirksamkeit einer SIEM-Weiterleitung. Die drei Lognamen sind absichtlich begrenzt; weitere Kanäle können in einer geprüften Erweiterung ergänzt werden.

## Rollback

Keine Systemänderung. Nur der erzeugte Berichtsordner kann gemäß lokaler Aufbewahrungsregel entfernt werden.

## Microsoft-Dokumentation

- [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-5.1)
