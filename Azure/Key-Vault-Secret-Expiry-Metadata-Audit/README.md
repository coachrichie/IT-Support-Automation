# Azure Key Vault Secret Expiry Metadata Audit

## Zweck und Support-Fall

Dieses PowerShell-Skript prüft für **einen ausdrücklich benannten Azure Key Vault** die Ablaufmetadaten der aktuell gelisteten Secret-Versionen. Es hilft Support und Administration, abgelaufene, bald ablaufende oder ohne Ablaufdatum gepflegte Secrets für einen abgestimmten Rotationsprozess zu identifizieren. Es liest keine Secret-Werte und führt keine Rotation aus.

Die Key-Vault-`exp`-Eigenschaft ist eine Metadatenfrist. Ob eine Anwendung dadurch tatsächlich ausfällt, muss am jeweiligen Consumer geprüft werden; ein fehlendes Ablaufdatum ist ein Review-Signal und keine automatische Sicherheitslücke.

## Voraussetzungen, Module, Rollen und minimale Berechtigungen

- PowerShell 7.2 oder neuer und Module `Az.Accounts` sowie `Az.KeyVault` mit `Get-AzContext`, `Get-AzKeyVault` und `Get-AzKeyVaultSecret`.
- Vorher `Connect-AzAccount` und `Set-AzContext` für das **richtige Abonnement** ausführen. Das Skript prüft, dass der angegebene Vault in diesem Abonnement liegt.
- Bei Azure-RBAC-Berechtigungsmodell: Rolle **Key Vault Reader** am Vault für Metadaten. Sie erlaubt keine Secret-Werte. Für das ältere Access-Policy-Modell: `list` auf Secrets und Leserechte auf die Vault-Ressource; keine `get`-Berechtigung auf Secret-Inhalte nötig.
- Schreibrecht im lokalen Ausgabeordner. Keine Rolle `Key Vault Secrets User`, `Key Vault Secrets Officer` oder Administrator erforderlich.

Netzwerkzugang zum Key-Vault-Datenendpunkt muss gegeben sein. Eine fehlende Berechtigung oder Firewall-Sperre bricht den Lauf ab, statt einen unvollständigen Report als vollständig auszugeben.

## Parameter und Beispiele

| Parameter | Standard | Bedeutung |
|---|---|---|
| `-VaultName` | Pflicht | Name eines Key Vaults im ausgewählten Abonnement. |
| `-WarningDays` | `30` | Warnfenster von 1 bis 365 Tagen. |
| `-OutputDirectory` | `./reports` im aktuellen Arbeitsverzeichnis | Oberordner für einen neuen, eindeutigen Laufordner. |

```powershell
Install-Module Az.Accounts, Az.KeyVault -Scope CurrentUser
Connect-AzAccount
Set-AzContext -Subscription 'beispiel-abonnement'
./Invoke-KeyVaultSecretExpiryMetadataAudit.ps1 -VaultName 'beispiel-vault' -WarningDays 45 -OutputDirectory ./reports
```

Das Skript erzeugt `secret-expiry-metadata.csv`, `secret-expiry-metadata.json` und `audit.log`. CSV/JSON enthalten Vault- und Secret-Namen, Aktivstatus, UTC-Ablaufdatum, verbleibende Tage und Bewertung. Das Log enthält nur Zeit, Abonnement, Vault, Anzahl und Erfolg. **Secret-Werte, Versionsdaten und Tags werden nicht exportiert.**

## Bewertung

| Assessment | Bedeutung |
|---|---|
| `Expired` | `Expires` liegt in der Vergangenheit. |
| `ExpiringSoon` | Ablauf innerhalb des konfigurierten Warnfensters. |
| `NoExpiryReview` | Kein Ablaufdatum gesetzt; Rotationsrichtlinie prüfen. |
| `DisabledReview` | Secret deaktiviert, Ablauf liegt außerhalb des Warnfensters. |
| `FutureExpiry` | Aktiviertes Secret mit späterem Ablaufdatum. |
| `UnknownReviewRequired` | Aktivstatus unklar; manuell prüfen. |

Die Bewertung von Ablauf und Aktivstatus sind getrennt im Report sichtbar: Auch ein deaktiviertes Secret kann als `Expired` erscheinen. Es werden die **aktuell gelisteten** Versionen geprüft, keine alten Versionen und keine Konsumentenbeziehungen.

## Logging, Fehlerbehandlung und Validierung

- Fehlende Module, kein Kontext, falsches Abonnement, fehlende Vault-Leserechte, Datenendpunktfehler, unbenannte oder doppelte Secrets: Abbruch ohne Report.
- Bei Schreibfehlern ist ein eventuell angelegter Laufordner unvollständig und zu verwerfen.
- Leerer Vault: CSV mit Kopfzeile, JSON mit `SecretCount=0`.
- Validierung: `SecretCount` mit CSV und JSON vergleichen; stichprobenartig Ablaufdaten im Azure-Portal prüfen, **ohne** den Secret-Wert abzurufen. Zeitpunkt und Abonnement kontrollieren.

## Sicherheit, Einschränkungen und Rollback

Das Skript ruft `Get-AzKeyVaultSecret` **ohne `-Name` und ohne `-AsPlainText`** auf und verarbeitet nur Metadaten. Es enthält keine Schreiboperationen, keinen Zugriff auf Secret-Werte und keine automatische Rotation. Der Report enthält dennoch sensible Namen und gehört in eine geschützte Ablage.

Der Report ist eine UTC-Momentaufnahme. Neue oder alte Versionen, Tags, Besitzer, tatsächliche App-Nutzung und erfolgreiche Rotation werden nicht geprüft. Ein Ablaufdatum allein belegt keine Betriebsstörung.

Ein Cloud-Rollback ist nicht nötig. Nach der internen Aufbewahrungsfrist nur den eindeutig benannten lokalen Laufordner entfernen. Änderungen an Secret-Ablauf oder -Werten sind separate genehmigte Changes mit Rückbauplan.

## Quellen

- [Get-AzKeyVaultSecret](https://learn.microsoft.com/en-us/powershell/module/az.keyvault/get-azkeyvaultsecret)
- [Key Vault Reader und Azure RBAC](https://learn.microsoft.com/en-us/azure/key-vault/general/rbac-guide)
- [Secret-Attribute und Berechtigungen](https://learn.microsoft.com/en-us/azure/key-vault/secrets/about-secrets)
