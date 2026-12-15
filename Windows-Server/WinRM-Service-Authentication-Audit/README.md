# WinRM Service Authentication Audit

## Zweck

Der Audit liest auf dem **lokalen Windows Server** zwei WinRM-Dienstwerte: `AllowUnencrypted` und die Annahme von `Basic`-Authentifizierung. `CriticalReview` bedeutet, dass der Dienst unverschlüsselte Nachrichten zulässt; `Review` bedeutet, dass Basic aktiviert ist. Die Einstufung ist ein Konfigurationshinweis und keine Behauptung, dass ein Listener erreichbar ist oder Anmeldedaten tatsächlich unverschlüsselt übertragen wurden. Für Systems Engineering und Second-Level-Support bei Remoting- und Hardening-Tickets.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- Live-Modus: Windows PowerShell 5.1 auf dem Zielserver und der integrierte WSMan-Provider (`WSMan:`-Laufwerk). Der WinRM-Dienst muss für die Provider-Abfrage verfügbar sein.
- Ein lokal angemeldetes Konto mit Leserechten auf die WinRM-Dienstkonfiguration und Schreibrechten im gewählten Ausgabeverzeichnis. Wenn die lokale Konfiguration den Lesezugriff einschränkt, Rechte gezielt prüfen; keine Domänen- oder Tenant-Rolle ist erforderlich.
- Offline-Modus: PowerShell 5.1 oder neuer ohne WinRM-Verbindung, Zusatzmodule oder Credentials.

## Parameter

| Parameter | Standard | Bedeutung |
| --- | --- | --- |
| `-OutputDirectory` | `WinRmServiceAudit` im aktuellen Verzeichnis | Ziel für CSV, JSON und Log. |
| `-InputJson` | leer | Lokale JSON-Testdatei statt Live-Abfrage. |

## Beispiele

```powershell
.\Get-WinRmServiceAuthenticationAudit.ps1 -OutputDirectory C:\AuditOutput
```

```powershell
@'
{"Service":{"AllowUnencrypted":false,"Basic":true}}
'@ | Set-Content .\fixture.json -Encoding UTF8
.\Get-WinRmServiceAuthenticationAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\AuditOutput
```

## Logging, Fehlerbehandlung und Validierung

Jeder Lauf erzeugt UTC-benannte Dateien `.csv`, `.json` und `.log` mit den zwei Boolean-Werten und dem Status. Fehler bei Eingabe, WSMan-Abfrage oder Ausgabe beenden das Skript mit Exitcode 1. Der Offline-Modus verlangt echte JSON-Booleans, keine Strings; fehlende Werte führen zu einem Fehler. Live-Werte werden nur als `true` oder `false` angenommen. Für einen manuellen Abgleich: `Get-Item WSMan:\localhost\Service\AllowUnencrypted` und `Get-Item WSMan:\localhost\Service\Auth\Basic`.

Microsoft dokumentiert die Bedeutung und Standardwerte der [WinRM-Dienstkonfiguration](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management) sowie den [WSMan-Provider](https://learn.microsoft.com/en-us/powershell/module/microsoft.wsman.management/about/about_wsman_provider).

## Sicherheit und Einschränkungen

Es werden keine WinRM-Einstellungen, Listener, Zertifikate, Firewall-Regeln oder Authentifizierungsverfahren geändert. Das Skript liest nur **Dienst**-Werte; es prüft weder Client-Einstellungen noch Listener, TLS-Zertifikate, Netzwerk-Erreichbarkeit, tatsächlich verwendete Authentifizierung oder Gruppenrichtlinienursache. Ein HTTP-Listener ist allein kein Nachweis für unverschlüsselten PowerShell-Verkehr. Der Bericht enthält den lokalen Rechnernamen und interne Konfigurationswerte; legen Sie ihn geschützt ab. `CriticalReview` und `Review` verlangen eine manuelle Bewertung im jeweiligen Betriebs- und Change-Kontext.

## Rollback

Kein System-Rollback nötig, da der Audit nur liest. Bei Bedarf ausschließlich die erzeugten Berichte nach lokaler Aufbewahrungsrichtlinie entfernen. Änderungen am WinRM-Dienst gehören in einen separaten genehmigten Change.
