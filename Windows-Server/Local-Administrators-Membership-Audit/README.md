# Windows Server Local Administrators Membership Audit

## Zweck und Support-Fall

Das Skript inventarisiert **direkte Mitglieder** der lokalen Administratorengruppe auf einem Windows-Mitgliedsserver. Es hilft dem Second-Level-Support, nach einer Serverübergabe, Richtlinienänderung oder Incident-Triage die lokalen Admin-Zugänge mit der freigegebenen Berechtigungsliste abzugleichen. Es entfernt und ergänzt keine Mitgliedschaft.

Die Gruppe wird über ihre sprachunabhängige bekannte SID `S-1-5-32-544` angesprochen. **Domain Controller werden bewusst abgewiesen**, weil deren Administrators-Gruppe keine gewöhnliche lokale Mitgliedsservergruppe ist.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- Windows Server als Standalone- oder Mitgliedsserver; 64-Bit-Windows-PowerShell 5.1 oder kompatible 64-Bit-PowerShell-Sitzung.
- Module `Microsoft.PowerShell.LocalAccounts` (`Get-LocalGroupMember`) und `CimCmdlets` (`Get-CimInstance`).
- Leserechte auf die lokale Gruppenmitgliedschaft und auf `Win32_ComputerSystem`, plus Schreibrechte auf den lokalen Ausgabeordner. Eine erhöhte lokale Administrator-Sitzung kann bei restriktiven Systemen nötig sein; Domain Admin oder Azure-/M365-Rollen sind nicht erforderlich.
- Keine Remoteverbindung im Skript. Auf jedem Zielserver lokal oder in einer separat freigegebenen Remoting-Sitzung ausführen.

## Parameter und Beispiele

| Parameter | Standard | Bedeutung |
|---|---|---|
| `-OutputDirectory` | `./reports` im aktuellen Arbeitsverzeichnis | Oberordner für einen neuen, eindeutigen Laufordner. |

```powershell
./Invoke-LocalAdministratorsMembershipAudit.ps1
./Invoke-LocalAdministratorsMembershipAudit.ps1 -OutputDirectory 'C:\Reports\LocalAdmins'
```

Ausgabe: `local-administrators.csv`, `local-administrators.json` und `audit.log`. CSV und JSON enthalten Hostname, Gruppensid, Namen/SID, Objektklasse und Quelle jedes **direkten** Mitglieds sowie Prüfzeit. Das Log enthält nur Hostname, Anzahl, UTC-Zeit und Erfolg.

## Bewertung und Validierung

`ReviewDirectMembership` bedeutet: Ein direkter Eintrag wurde gefunden und muss gegen die organisationsspezifische Allowlist geprüft werden. Es ist **kein automatischer Fehlbefund**. Die Mitgliedschaft von Domänengruppen wird nicht rekursiv aufgelöst; auch effektive Rechte aus anderen Mechanismen oder zeitlich begrenzte Privilegien werden nicht ausgewertet.

- `DirectMemberCount` mit der Zahl der CSV-Datenzeilen und dem JSON-Array vergleichen.
- Auf einem Testserver stichprobenartig `Get-LocalGroupMember -SID 'S-1-5-32-544'` gegenprüfen.
- Null direkte Mitglieder liefern CSV-Kopfzeile und JSON mit `DirectMemberCount=0`; dies kann auf eine ungewöhnliche Konfiguration oder Abfrageumgebung hinweisen und ist manuell zu bewerten.

## Logging und Fehlerbehandlung

Fehlender Befehl, unbestimmte Rechnerrolle, Domain Controller, nicht auflösbare Mitglieds-SID, doppelte SIDs oder Abfragefehler führen zum Abbruch **ohne** Report. Bei einem Schreibfehler wird der eventuell bereits angelegte Laufordner als unvollständig betrachtet. Das Skript verwendet `Stop` für Abfrage- und Schreibfehler und legt pro Lauf einen neuen Ordner an, damit bestehende Reports nicht überschrieben werden.

## Sicherheit, Einschränkungen und Rollback

Das Skript verwendet ausschließlich `Get-`-Abfragen und ändert keine Gruppe. Es liest keine Passwörter, Tokens oder Zugangsdaten. Namen und SIDs sind allerdings sensible Berechtigungsinformationen; Reports zugriffsgeschützt aufbewahren und nicht unbereinigt öffentlich teilen. Die Ergebnisse sind eine Momentaufnahme in UTC.

Ein System-Rollback ist nicht nötig. Nach der internen Aufbewahrungsfrist nur den eindeutig benannten lokalen Laufordner entfernen. Änderungen an Mitgliedschaften sind separate, genehmigte Changes mit dokumentiertem Rückbau und werden hier nicht ausgeführt.

## Quellen

- [Get-LocalGroupMember](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/get-localgroupmember)
- [Bekannte Sicherheits-IDs](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-identifiers)
- [Lokale Konten und Domain Controller](https://learn.microsoft.com/en-us/windows/security/identity-protection/access-control/local-accounts)
