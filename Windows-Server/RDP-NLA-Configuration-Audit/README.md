# RDP NLA Configuration Audit

## Zweck

Der Audit liest auf dem **lokalen Windows Server**, ob Remote Desktop per Konfiguration deaktiviert ist und ob bei aktiviertem RDP Network Level Authentication (NLA) verlangt wird. Er berücksichtigt vorhandene Policy-Werte vor den lokalen Werten. `Review` bedeutet: RDP laut erfasster Einstellung aktiv, NLA nicht gefordert. `Unknown` verlangt manuelle Klärung. Gedacht für Second-Level-Support und Server-Hardening-Prüfungen.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- Windows PowerShell 5.1 oder neuer auf dem zu prüfenden Windows-Server; nur eingebaute Registry-Cmdlets, keine Zusatzmodule.
- Leserechte für die genannten HKLM-Registry-Pfade und Schreibrecht auf das gewählte Ausgabeverzeichnis. In der Regel genügt ein lokal angemeldetes Konto mit diesen Leserechten; eine Domänen- oder Tenant-Rolle ist nicht nötig. Bei Zugriffssperren soll die Berechtigung gezielt geprüft werden.
- Offline-Modus mit `-InputJson`: PowerShell 5.1+, keine Registry- oder Netzwerkberechtigung.

## Parameter

| Parameter | Standard | Bedeutung |
| --- | --- | --- |
| `-OutputDirectory` | `RdpNlaAudit` im aktuellen Verzeichnis | Ziel für CSV, JSON und Log. |
| `-InputJson` | leer | Lokale JSON-Testdatei statt Registry-Abfrage. |

## Beispiele

```powershell
.\Get-RdpNlaConfigurationAudit.ps1 -OutputDirectory C:\AuditOutput
```

```powershell
@'
{"Local":{"RdpDisabled":false,"NlaRequired":false},"Policy":{"NlaRequired":true}}
'@ | Set-Content .\fixture.json -Encoding UTF8
.\Get-RdpNlaConfigurationAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\AuditOutput
```

## Logging, Fehlerbehandlung und Validierung

Ein Lauf erzeugt `.csv`, `.json` und `.log` mit UTC-Zeitstempel. Die Ausgabe enthält den Status und ob der RDP- bzw. NLA-Wert aus `Policy` oder `Local` stammt. Fehler bei JSON, Registry oder Ausgabe führen zu Exitcode 1. Der Offline-Modus akzeptiert für `Local.RdpDisabled` und `Local.NlaRequired` nur echte JSON-Booleans; Policy-Werte dürfen fehlen oder `null` sein. Live-Werte werden nur als `0` oder `1` akzeptiert. Fehlende Live-Werte führen zu `Unknown` statt zu einer stillen Annahme.

Die ausgelesenen Pfade sind `HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server` (`fDenyTSConnections`), `...\WinStations\RDP-Tcp` (`UserAuthentication`) sowie `HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services`. Microsoft beschreibt [RDP-Einstellungen und GPO-Übersteuerung](https://learn.microsoft.com/en-US/troubleshoot/windows-server/remote/rdp-error-general-troubleshooting) und [NLA als Sicherheitseinstellung](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remotepc/remote-desktop-allow-access).

## Sicherheit und Einschränkungen

Das Skript liest nur Konfigurationswerte und ändert weder RDP, NLA, Firewall noch Gruppenrichtlinien. Der Bericht enthält den lokalen Rechnernamen und Boolean-Werte; behandeln Sie ihn als interne Konfigurationsinformation. Es prüft keinen tatsächlichen Listener, keine Firewall-Regel, keine Erreichbarkeit, keine RDP-Berechtigungsgruppe und keine wirksame Richtlinie außerhalb der genannten Registry-Werte. Bei `Review` oder `Unknown` die Einstellungen und Richtlinien im Change-Prozess prüfen; kein automatisches Abschalten von RDP oder NLA.

## Rollback

Kein System-Rollback nötig, weil nur gelesen wird. Falls nicht mehr benötigt, die erzeugten Dateien nach lokaler Aufbewahrungsrichtlinie entfernen. Änderungen an RDP oder NLA gehören in einen separaten genehmigten Change.
