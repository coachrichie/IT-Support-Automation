# SMB Share Encryption Audit

## Zweck

Dieses lokale, lesende Audit inventarisiert die **konfigurierte** SMB-Verschlüsselungspflicht je Freigabe. Es erleichtert die Prüfung vor einer Änderung, etwa wenn ältere Clients oder Medizingeräte beteiligt sind. Es ermittelt weder den Verschlüsselungszustand aktiver Sitzungen noch Dateiinhalte, Freigabepfade oder Benutzer. `Review` ist ein Prüfsignal und kein Nachweis eines Klartexttransfers.

## Voraussetzungen, Modul und minimale Berechtigungen

- Windows PowerShell 5.1 oder PowerShell 7 auf einem unterstützten Windows-Server mit dem integrierten Modul `SmbShare`; für Offline-Tests genügt PowerShell mit `-InputJson`.
- Lokale Leseberechtigung für `Get-SmbServerConfiguration` und `Get-SmbShare`, Schreibrecht nur für den gewählten Ausgabeordner. Kein Microsoft-365-/Azure-Rollenrecht, kein Tenant-Zugriff und kein administratives Schreibrecht erforderlich. Die tatsächlich nötige lokale Leseberechtigung hängt von Host-Richtlinien ab.
- Auf einem Dateiserver ausführen; das Skript verbindet sich mit keinem anderen Host.

## Parameter

| Parameter | Bedeutung |
|---|---|
| `-OutputDirectory` | Ziel für CSV, JSON und Log; Standard: `SmbShareEncryptionAudit` im aktuellen Verzeichnis. |
| `-InputJson` | Lokale Testdatei statt Live-Abfrage. Schema siehe unten. |
| `-IncludeSpecialShares` | Nimmt administrative/Spezialfreigaben hinzu; standardmäßig ausgeschlossen. |

## Beispiele

```powershell
.\Get-SmbShareEncryptionAudit.ps1 -OutputDirectory C:\Audit\SmbEncryption
.\Get-SmbShareEncryptionAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\audit
.\Get-SmbShareEncryptionAudit.ps1 -IncludeSpecialShares
```

Offline-Fixture ohne reale Namen:

```json
{
  "Server": { "EncryptData": false, "RejectUnencryptedAccess": true },
  "Shares": [
    { "Name": "ExampleShare", "EncryptData": true, "Special": false }
  ]
}
```

## Bewertung und Validierung

`Required` bedeutet: `RejectUnencryptedAccess` ist wahr und `EncryptData` ist auf Server **oder** Freigabe wahr. `Review` bedeutet, dass diese kombinierte Pflicht nicht belegt ist. Ist Verschlüsselung ausgewählt, aber unverschlüsselter Zugriff nicht zurückgewiesen, weist `Reason` ausdrücklich darauf hin. `NoShares` ist eine einzelne Kennzeile, wenn nach dem Filter keine Freigaben übrig sind. Die Ausgabe enthält nur Rechner- und Freigabenamen und Boolean-Konfiguration; diese Namen können intern sensibel sein.

Die Eingabe wird auf erforderliche Boolean-Felder, eindeutige nichtleere Freigabenamen und Array-Struktur geprüft. Vergleichen Sie CSV/JSON manuell mit `Get-SmbServerConfiguration | Select-Object EncryptData,RejectUnencryptedAccess` und `Get-SmbShare | Select-Object Name,EncryptData,Special`. Prüfen Sie Client-Kompatibilität vor jeder Änderung. SMB 3 oder neuer ist für Verschlüsselung nötig.

## Logging, Fehler und Sicherheit

Der Zeitstempel im Dateinamen ist UTC. CSV, JSON und Log liegen im Ausgabeordner; das Log enthält Quelle, Zeilenzahl und Review-Zahl. Abfrage-, Eingabe- und Schreibfehler beenden mit Exitcode 1; es wird kein unvollständiger Befund als Erfolg gemeldet. Die Ausgabe kann Freigabennamen offenlegen: geschützten Ordner wählen, Retention festlegen und Berichte nicht öffentlich hochladen. Skript und Beispiele enthalten keine Zugangsdaten, Tokens oder Tenant-IDs.

## Einschränkungen und Rollback

Das Audit prüft keine Sitzungen, ausgehandelte Cipher, Client-Unterstützung, Vererbung aus Richtlinien, SMB over QUIC oder die Vertraulichkeit anderer Protokolle. `Required` beschreibt ausschließlich die hier gelesene Konfiguration. Spezialfreigaben sind standardmäßig ausgefiltert. Das Skript verändert keine SMB-Einstellung; ein Konfigurations-Rollback ist daher nicht nötig. Für Rückbau der Ausgaben die erzeugten CSV-, JSON- und Logdateien nach lokaler Aufbewahrungsregel entfernen.

## Quellen

- [Microsoft Learn: Get-SmbServerConfiguration](https://learn.microsoft.com/en-us/powershell/module/smbshare/get-smbserverconfiguration)
- [Microsoft Learn: Get-SmbShare](https://learn.microsoft.com/en-us/powershell/module/smbshare/get-smbshare)
- [Microsoft Learn: SMB-Verbindungsfehler und Verschlüsselungspflicht](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/negotiate-session-setup-tree-connect-fails)
