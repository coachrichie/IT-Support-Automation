# Windows Server BitLocker Protection State Audit

## Zweck

Dieses lokale, lesende Audit hilft dem Second-Level-Support und der Serveradministration, Datenträger mit deaktivierter oder pausierter BitLocker-Absicherung zu finden. Es unterscheidet „vollständig verschlüsselt und Schutz aktiv“ von unverschlüsselten, ungeschützten, laufenden und unbekannten Zuständen. Es ist eine Prüfgrundlage, keine automatische Remediation.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- Unterstützter Windows Server mit Windows PowerShell 5.1 oder neuer und verfügbarem Modul **BitLocker** (`Get-BitLockerVolume`).
- Lokale administrative Leseberechtigung für zuverlässige Volumenabfrage und Schreibrecht im Ausgabeordner. Keine Domain-Admin-Rolle und keine Azure-/M365-Rechte nötig.
- Das Skript läuft auf dem betroffenen Server. Es baut keine Remoteverbindung auf.

Der Report enthält **keine** Recovery Passwords, Schlüssel, KeyProtector-Objekte oder Schlüssel-IDs. Diese dürfen auch bei einer manuellen Prüfung nicht in Tickets oder ungeschützte Reports kopiert werden.

## Parameter und Beispiele

| Parameter | Standard | Bedeutung |
|---|---|---|
| `-OutputDirectory` | `./reports` im aktuellen Arbeitsverzeichnis | Überordner für einen neuen Laufordner. |

```powershell
./Invoke-BitLockerProtectionStateAudit.ps1
./Invoke-BitLockerProtectionStateAudit.ps1 -OutputDirectory 'C:\Reports\BitLocker'
```

Es entstehen `bitlocker-protection.csv`, `bitlocker-protection.json` und `audit.log` in einem eindeutigen Unterordner. Der Rückgabewert zeigt alle Pfade. Das Log enthält nur Zeit, Hostname, Anzahl und Erfolg. CSV/JSON enthalten Mount Point, Volumentyp, Verschlüsselungs- und Schutzstatus, Prozentwert, Methode und Assessment.

## Bewertung

| Assessment | Bedeutung |
|---|---|
| `Protected` | `FullyEncrypted`, `ProtectionStatus=On` und 100 % gemeldet. |
| `ReviewUnencrypted` | Vollständig unverschlüsselt; Richtlinie und Ausnahmen prüfen. |
| `ReviewProtectionOff` | Vollständig verschlüsselt, aber Key Protection aus; mögliche Suspendierung prüfen. |
| `ReviewTransition` | Ver- oder Entschlüsselung läuft oder pausiert; Verlauf prüfen. |
| `UnknownReviewRequired` | Statuskombination nicht eindeutig; keine Entwarnung. |

BitLocker auf einem Volumen ersetzt weder Backup noch Schutz anderer Datenträger. Ob ein Volume verschlüsselt sein **muss**, hängt von der freigegebenen Server-Richtlinie ab. `Protected` bestätigt weder die Hinterlegung eines Recovery Keys noch dessen Wiederherstellbarkeit.

## Logging, Fehlerbehandlung und Validierung

- Fehlender Befehl, Abfragefehler, null Volumes, ungültige Prozentsätze, leere oder doppelte Mount Points: Abbruch ohne Bericht.
- Schreibfehler: Abbruch; ein eventuell angelegter unvollständiger Laufordner ist zu verwerfen.
- Zur Validierung `VolumeCount` mit CSV-Zeilen und JSON-Array vergleichen, dann einzelne Volumes per `Get-BitLockerVolume -MountPoint 'C:'` manuell gegenprüfen. Dabei keine KeyProtector-Daten exportieren.
- Unbekannte oder neue Statuswerte bleiben `UnknownReviewRequired`. Ergebnisse sind eine Momentaufnahme in UTC.

## Sicherheit, Einschränkungen und Rollback

Es werden keine Volume-Änderungen ausgeführt. Insbesondere gibt es kein `Enable-BitLocker`, `Disable-BitLocker`, `Suspend-BitLocker` oder `Backup-BitLockerKeyProtector`. Das Skript liest nur lokale, von `Get-BitLockerVolume` gemeldete Volumes und keine Remote- oder Offline-Datenträger.

Reports enthalten Hostname und Volume-Metadaten und gehören in einen geschützten Ablageort. **Azure-/Windows-Rollback ist nicht nötig.** Nach der internen Aufbewahrungsfrist nur den eindeutig benannten lokalen Laufordner entfernen. Jede spätere Schutzänderung ist ein separater genehmigter Change mit getesteter Recovery-Strategie.

## Quellen

- [Get-BitLockerVolume](https://learn.microsoft.com/en-us/powershell/module/bitlocker/get-bitlockervolume)
- [BitLocker operations guide](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/operations-guide)
