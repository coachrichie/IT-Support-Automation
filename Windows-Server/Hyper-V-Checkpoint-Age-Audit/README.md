# Hyper-V Checkpoint Age Audit

## Zweck

Der lokale, lesende Audit inventarisiert Checkpoints von Hyper-V-VMs und markiert alte oder zeitlich auffällige Einträge. Er unterstützt Second-Level-Support und Systems Engineering bei der Prüfung nach Wartungsfenstern. Checkpoints sind **keine Backups**. Das Skript löscht, erstellt oder wendet keinen Checkpoint an.

## Voraussetzungen, Modul, Rollen und minimale Berechtigungen

- Windows PowerShell 5.1 oder PowerShell 7 auf einem Hyper-V-Host mit dem integrierten Modul `Hyper-V`. Der Offline-Modus benötigt nur PowerShell.
- Ein Konto mit Leserechten für `Get-VM` und `Get-VMSnapshot`, etwa Mitglied der lokalen Gruppe **Hyper-V-Administratoren** oder eine passend delegierte Rolle, sowie Schreibrecht auf den Ausgabeordner. Die tatsächlich nötigen Hostrechte hängen von der lokalen Delegation ab. Keine Tenant-Rollen oder Cloud-Berechtigungen.
- Auf dem zu prüfenden Host ausführen. Das Skript nutzt keine Remote-Host-Parameter.

## Parameter

| Parameter | Zweck |
|---|---|
| `-MaxAgeDays` | Review-Grenze in Tagen, 1 bis 3650; Standard 14. |
| `-OutputDirectory` | Ziel für CSV, JSON und Log; Standard `HyperVCheckpointAudit` im aktuellen Verzeichnis. |
| `-InputJson` | Lokale synthetische Fixture statt Hyper-V-Abfrage. |

## Beispiele

```powershell
.\Get-HyperVCheckpointAgeAudit.ps1 -MaxAgeDays 7 -OutputDirectory C:\Audit\Checkpoints
.\Get-HyperVCheckpointAgeAudit.ps1 -InputJson .\fixture.json -OutputDirectory .\audit
```

Synthetische Offline-Fixture:

```json
{
  "VirtualMachines": [
    {
      "Name": "ExampleVM",
      "Checkpoints": [
        { "Name": "BeforeChange", "CreationTimeUtc": "2025-01-01T10:00:00Z", "SnapshotType": "Standard" }
      ]
    },
    { "Name": "EmptyExample", "Checkpoints": [] }
  ]
}
```

## Bewertung und Validierung

- `ReviewOld`: Alter über `MaxAgeDays`; manuell prüfen, ob der Checkpoint noch benötigt wird.
- `ReviewFuture`: Erstellzeit mehr als fünf Minuten in der Zukunft; Hostzeit oder Eingabedaten prüfen.
- `Recent`: innerhalb der Altersgrenze.
- `NoCheckpoints`: VM ohne vom Cmdlet zurückgegebene Checkpoints.
- `NoVirtualMachines`: keine VM im lokalen Bestand.

Die Eingabe verlangt eindeutige VM-Namen, eine Checkpoint-Liste je VM und Zeitstempel mit expliziter Zeitzone. Der Report enthält VM- und Checkpoint-Namen, Typ, UTC-Erstellzeit und Alter. Vergleichen Sie Live-Befunde mit `Get-VM` und `Get-VMSnapshot -VMName <VMName>`. Die Grenze ist ein Betriebsindikator, keine automatische Löschentscheidung. Prüfen Sie Backup-Status, Replikation, Change-Dokumentation und Speicherlage vor jeder Maßnahme.

## Logging, Fehlerbehandlung und Sicherheit

CSV, JSON und Log erhalten UTC-Zeitstempel. Das Log enthält Quelle, Zeilenzahl und Review-Zahlen. Fehler beim Lesen, bei ungültigen Fixtures oder beim Schreiben führen zu Exitcode 1. Namen im Bericht können interne Informationen sein: Ausgaben in einem geschützten Ordner ablegen und nicht öffentlich hochladen. Skript und Beispiele enthalten keine Zugangsdaten, Tokens oder Tenant-IDs.

## Einschränkungen und Rollback

Erfasst werden die Checkpoints, die `Get-VMSnapshot` ohne Typfilter auf dem lokalen Host liefert. Ein möglicher Recovery-/Replikatbestand und externe Hypervisoren sind gesondert zu prüfen. Der Audit bewertet weder VHDX-Größe noch den Zustand eines Backups und verändert keine VM. Ein Konfigurations-Rollback ist nicht nötig; erzeugte CSV-, JSON- und Logdateien nach lokaler Aufbewahrungsregel entfernen.

## Quellen

- [Microsoft Learn: Get-VM](https://learn.microsoft.com/en-us/powershell/module/hyper-v/get-vm)
- [Microsoft Learn: Get-VMSnapshot](https://learn.microsoft.com/en-us/powershell/module/hyper-v/get-vmsnapshot)
- [Microsoft Learn: Using checkpoints](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/manage/enable-or-disable-checkpoints-in-hyper-v)
