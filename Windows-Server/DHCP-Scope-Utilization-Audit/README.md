# DHCP Scope Utilization Audit

## Zweck

Dieser lesende Audit priorisiert knappe IPv4-Adresspools auf einem Windows-DHCP-Server. Er verwendet die vom DHCP-Dienst gemeldete Belegungsquote (`PercentageInUse`) und zeigt belegte und freie Adressen je Scope. Das Ergebnis hilft First-/Second-Level-Support und Administration bei Tickets zu fehlgeschlagenen DHCP-Leases; es nimmt keine Änderungen vor.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- Windows PowerShell 5.1 oder neuer und das Windows-Modul `DhcpServer` (DHCP-Serverrolle oder RSAT-DHCP-Tools) für Live-Abfragen.
- Leseberechtigung für die DHCP-Statistiken des angegebenen Servers; in vielen Umgebungen wird dafür die Gruppe **DHCP Users** auf dem Zielserver verwendet. Vergeben Sie keine DHCP-Administratorenrechte, wenn die lokale Berechtigungsprüfung lesenden Zugriff erlaubt.
- Schreibberechtigung auf das gewählte lokale Ausgabeverzeichnis. Keine Tenant-Rolle, kein API-Token, keine gespeicherten Credentials.
- Für den Offline-Testmodus mit `-InputJson` sind weder DHCP-Modul noch Serverzugriff nötig.

## Parameter

| Parameter | Standard | Bedeutung |
| --- | --- | --- |
| `-ComputerName` | lokaler Rechnername | DHCP-Zielserver im Live-Modus; im Offline-Modus ignoriert. |
| `-WarningPercent` | `80` | Warnung ab dieser Belegungsquote. Bereich 1–99. |
| `-CriticalPercent` | `95` | Kritisch ab dieser Quote; muss größer als der Warnwert sein. Bereich 1–100. |
| `-OutputDirectory` | `DhcpScopeAudit` im aktuellen Verzeichnis | Ziel für CSV, JSON und Log. |
| `-InputJson` | leer | JSON-Datei mit `Scopes`-Array für Offline-Prüfung. |

## Beispiele

```powershell
.\Get-DhcpScopeUtilizationAudit.ps1 -ComputerName dhcp-server.example.invalid -OutputDirectory C:\AuditOutput
.\Get-DhcpScopeUtilizationAudit.ps1 -ComputerName dhcp-server.example.invalid -WarningPercent 75 -CriticalPercent 90
```

```powershell
@'
{"Scopes":[{"ScopeId":"192.0.2.0","AddressesInUse":82,"AddressesFree":18,"PercentageInUse":82}]}
'@ | Set-Content .\fixture.json -Encoding UTF8
.\Get-DhcpScopeUtilizationAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\AuditOutput
```

## Logging, Fehlerbehandlung und Validierung

Jeder Lauf erzeugt UTC-benannte Dateien `.csv`, `.json` und `.log`. Der Log enthält Quelle, Scope-Anzahl und Warn-/Kritisch-Zähler. Ungültige Schwellen, leere Ergebnisse, fehlende Felder, falsche IPv4-Scope-IDs, negative Zahlen, ungültige Prozentwerte sowie Abfrage- und Schreibfehler beenden den Lauf mit Exitcode 1. Die Eingabewerte müssen echte JSON-Zahlen sein. Im Offline-Modus wird nur `OfflineFixture` als Quelle ausgegeben.

Vergleichen Sie Stichproben mit `Get-DhcpServerv4ScopeStatistics -ComputerName <Server>`; Microsoft dokumentiert Cmdlet, Parameter und `PercentageInUse` in [Get-DhcpServerv4ScopeStatistics](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/get-dhcpserverv4scopestatistics?view=windowsserver2025-ps).

## Sicherheit und Einschränkungen

Das Skript verwendet nur `Get-DhcpServerv4ScopeStatistics` und erstellt lokale Berichte. Es ändert keine Leases, Scopes oder Failover-Beziehungen. Die Berichte enthalten Servername, Scope-ID und Auslastung; behandeln Sie sie als interne Netzdaten. Die Prüfung deckt IPv4 ab und verwendet die vom befragten Server gelieferten Zahlen; ein Failover-Partner, Reservierungen, Exclusions, Trends und tatsächliche Client-Fehler werden nicht gesondert bewertet. Prozentwerte können sich nach dem Abruf ändern. Die Offline-Prüfung validiert die Auswertung, nicht die Erreichbarkeit oder Live-Berechtigungen.

## Rollback

Es gibt keinen System-Rollback, da der Audit keine DHCP-Konfiguration ändert. Bei Bedarf die erzeugten Dateien nach lokaler Aufbewahrungsrichtlinie entfernen. Eine Erweiterung eines Adresspools oder andere Remediation ist ein separater Change.
