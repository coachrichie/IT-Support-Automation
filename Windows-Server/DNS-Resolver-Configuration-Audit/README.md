# Windows Server DNS Resolver Configuration Audit

## Zweck

Dieser lesende Audit inventarisiert die auf sichtbaren, aktiven Netzwerkadaptern eines Windows Servers konfigurierten DNS-Resolver. Mit einer optionalen Liste erlaubter IP-Adressen erkennt er Resolver außerhalb der betrieblichen Vorgabe. Das ist hilfreich bei Anmeldeproblemen, Namensauflösung und Fehlkonfigurationen nach einem Netzwerk-Change. Er testet **keine** DNS-Antworten oder Erreichbarkeit.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- Windows Server mit Windows PowerShell 5.1 oder PowerShell 7 auf Windows.
- Windows-Bordmodule `NetAdapter` (`Get-NetAdapter`) und `DnsClient` (`Get-DnsClientServerAddress`); keine zusätzlichen Installationen.
- Lokales Konto mit Leserechten für Adapter- und DNS-Client-Konfiguration und Schreibrechten für den Ausgabeordner. Administratorrechte sind nicht grundsätzlich erforderlich, können aber durch lokale Richtlinien nötig sein.
- Keine Cloud-Rollen, Tokens oder Remoteberechtigungen. Für mehrere Server separat in einer autorisierten Remotesitzung ausführen.

## Parameter und Beispiele

| Parameter | Standard | Bedeutung |
|---|---|---|
| `-AllowedDnsServer` | leer | Optional erlaubte Resolver als IPv4- oder IPv6-Adressen. Leer bedeutet Inventur ohne Soll-Abgleich. |
| `-OutputDirectory` | `./reports` | Übergeordneter Ordner für einen eindeutigen Laufordner. |

```powershell
.\Get-DnsResolverConfigurationAudit.ps1
.\Get-DnsResolverConfigurationAudit.ps1 -AllowedDnsServer '192.0.2.53','2001:db8::53' -OutputDirectory 'C:\AuditReports'
```

Die Beispieladressen stammen aus Dokumentationsbereichen und müssen durch freigegebene Sollwerte der eigenen Umgebung ersetzt werden. Die erlaubte Liste bedeutet: Jeder konfigurierte Resolver muss darin enthalten sein; nicht jeder erlaubte Resolver muss auf jedem Adapter stehen.

## Ausgabe, Logging, Fehlerbehandlung und Validierung

Jeder Lauf legt einen eindeutigen Ordner mit `dns-resolver-configuration.csv`, `dns-resolver-configuration.json` und `audit.log` an. Pro aktivem Adapter werden Index, Name, DNS-Adressen und Bewertung erfasst. `InventoryOnly` bedeutet, dass ohne Soll-Liste nur inventarisiert wurde. `AllowedResolversRecorded` bestätigt nur den Listenabgleich, keine tatsächliche DNS-Funktion. `NoResolverReview`, `UnexpectedResolverReview` und `ReadFailedReview` erfordern Prüfung.

Ungültige Soll-IP-Adressen und fehlende Module brechen vor der Berichtserstellung ab. Lesefehler einzelner Adapter werden pro Zeile festgehalten; andere Adapter werden weiter geprüft. Fehlender Schreibzugriff auf den Ausgabeort bricht mit Fehler ab. Zur Validierung die CSV/JSON-Ausgaben mit `Get-NetAdapter` und `Get-DnsClientServerAddress -InterfaceIndex <Index>` vergleichen und DNS-Auflösung separat nach Betriebsverfahren testen.

## Sicherheit und Einschränkungen

Das Skript führt nur `Get-*`-Abfragen aus, ändert keine Netzwerkparameter und startet keine DNS-Tests gegen fremde Systeme. Bericht und Log können Rechnername, Adaptername und interne Resolver enthalten und gehören in einen geschützten Ordner. Der Audit betrachtet nur sichtbare Adapter mit Status `Up`; verborgene und inaktive Adapter sowie Richtlinienkonflikte und DNS-Suchlisten bleiben außerhalb des Umfangs. Mehrere Resolver werden als Liste erfasst; Reihenfolge und Failover-Verhalten werden nicht bewertet.

## Rollback

Keine Systemänderung. Nur der erzeugte Berichtsordner kann gemäß lokaler Aufbewahrungsregel entfernt werden.

## Microsoft-Dokumentation

- [Get-NetAdapter](https://learn.microsoft.com/en-us/powershell/module/netadapter/get-netadapter?view=windowsserver2025-ps)
- [Get-DnsClientServerAddress](https://learn.microsoft.com/en-us/powershell/module/dnsclient/get-dnsclientserveraddress)
