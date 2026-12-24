# IT Support Automation

PowerShell-basierte Automatisierungen für wiederkehrende Aufgaben und Support-Fälle im Microsoft-Umfeld.

## Schwerpunkte

- Windows Server
- Microsoft 365
- Microsoft Entra ID
- Microsoft Intune
- Exchange Online
- Microsoft Purview
- Microsoft Defender
- Microsoft Azure

## Qualitätsstandard

Jede Lösung soll nach Möglichkeit enthalten:

- Problemstellung und konkreten Use Case
- Voraussetzungen, Module, Rollen und Berechtigungen
- robuste, parametrisierte PowerShell-Lösung
- Fehlerbehandlung und Logging
- möglichst idempotentes Verhalten
- sichere Standardwerte
- Installations- und Nutzungsanleitung
- Beispielaufrufe
- Test- und Validierungsschritte
- Sicherheits- und Betriebsaspekte
- bekannte Einschränkungen
- Rollback- bzw. Rückbau-Hinweise
- Quellen und weiterführende Dokumentation

## Struktur

```text
Windows-Server/
M365/
Entra-ID/
Intune/
Exchange/
Purview/
Defender/
Azure/
```

Jede Automatisierung erhält einen eigenen Unterordner mit PowerShell-Skript und README.

## Verfügbare Automatisierungen

### Windows Server

- [Hyper-V Checkpoint Age Audit](Windows-Server/Hyper-V-Checkpoint-Age-Audit/) — Inventarisiert lokale VM-Checkpoints lesend und meldet alte oder zeitlich auffällige Einträge in CSV, JSON und Log.
- [DNS Zone Transfer Configuration Audit](Windows-Server/DNS-Zone-Transfer-Configuration-Audit/) — Bewertet lokal und lesend Zonentransfer-Einstellungen primärer DNS-Zonen und exportiert CSV, JSON und Log ohne Zoneninhalte oder Sekundärserver-Adressen.
- [Legacy TLS Registry Audit](Windows-Server/Legacy-TLS-Registry-Audit/) — Inventarisiert lokal und lesend explizite Schannel-Werte für TLS 1.0/1.1 auf Client- und Serverseite, ohne fehlende Werte als wirksamen Zustand zu interpretieren.
- [SMB Share Encryption Audit](Windows-Server/SMB-Share-Encryption-Audit/) — Inventarisiert lokal und lesend die konfigurierte SMB-Verschlüsselungspflicht je Freigabe und exportiert CSV, JSON und Log.
- [WinRM Service Authentication Audit](Windows-Server/WinRM-Service-Authentication-Audit/) — Bewertet lokal und lesend, ob der WinRM-Dienst unverschlüsselte Nachrichten und Basic-Authentifizierung zulässt.
- [RDP NLA Configuration Audit](Windows-Server/RDP-NLA-Configuration-Audit/) — Bewertet lokal und lesend, ob Remote Desktop aktiviert und Network Level Authentication gefordert ist; Policy-Werte haben Vorrang.
- [DHCP Scope Utilization Audit](Windows-Server/DHCP-Scope-Utilization-Audit/) — Bewertet die IPv4-Adresspool-Auslastung eines DHCP-Servers lesend mit Warn- und Kritisch-Schwellen und exportiert CSV, JSON und Log.
- [SMB Signing Configuration Audit](Windows-Server/SMB-Signing-Configuration-Audit/) — Prüft lokal und read-only, ob SMB-Server- und SMB-Client-Signierung erforderlich sind und ob SMB1 serverseitig aktiviert ist.
- [DNS Resolver Configuration Audit](Windows-Server/DNS-Resolver-Configuration-Audit/) — Inventarisiert DNS-Resolver aktiver lokaler Netzwerkadapter read-only und markiert bei optionaler Soll-Liste unerwartete Adressen.
- [Event Log Capacity Audit](Windows-Server/Event-Log-Capacity-Audit/) — Inventarisiert lokal und lesend die konfigurierte Maximalgröße und den Modus zentraler Windows-Ereignisprotokolle, ohne Ereignisse zu lesen oder Logs zu verändern.
- [Time Service Diagnostic Audit](Windows-Server/Time-Service-Diagnostic-Audit/) — Erfasst lokal und lesend W32Time-Dienststatus und die Diagnoseausgaben von `w32tm /query`, ohne Synchronisierung oder Konfiguration auszulösen.
- [Local Administrators Membership Audit](Windows-Server/Local-Administrators-Membership-Audit/) — Inventarisiert direkte Mitglieder der lokalen Administratorengruppe auf Mitgliedsservern read-only über die sprachunabhängige Gruppen-SID.
- [BitLocker Protection State Audit](Windows-Server/BitLocker-Protection-State-Audit/) — Inventarisiert lokal und read-only Verschlüsselungs- und Schutzstatus von BitLocker-Volumes, ohne Schlüssel oder Recovery Passwords auszugeben.
- [Firewall Profile Health Audit](Windows-Server/Firewall-Profile-Health-Audit/) — Prüft die wirksamen Domain-, Private- und Public-Firewall-Profile lokal read-only auf Deaktivierung, offene Standard-Inbound-Aktion und Logging blockierter Pakete.
- [Pending Reboot Signal Audit](Windows-Server/Pending-Reboot-Signal-Audit/) — Liest lokale Neustartsignale aus Servicing, Windows Update, Computername und geplanten Dateioperationen; trennt Pending, Review, Unknown und Clear ohne Neustart.
- [Disk Free Space Audit](Windows-Server/Disk-Free-Space-Audit/) — Misst lokalen freien Speicherplatz pro Windows-Server-Laufwerk lesend per CIM und priorisiert Warn- und Kritisch-Schwellen in CSV, JSON und Log.
- [Service Health Audit](Windows-Server/Service-Health-Audit/) — Prüft Windows-Dienste lokal oder per CIM auf gestoppte automatische, deaktivierte und fehlende Dienste; erzeugt lesend CSV, JSON und Log.
- [Certificate Expiry Audit](Windows-Server/Certificate-Expiry-Audit/) — Findet lokal installierte Server-/Dienstzertifikate, die innerhalb eines konfigurierbaren Zeitfensters ablaufen, und erzeugt einen read-only CSV-Report für proaktive Erneuerung und Change Control.
- [Scheduled Task Health Audit](Windows-Server/Scheduled-Task-Health-Audit/) — Prüft lokale oder entfernte geplante Aufgaben read-only auf fehlgeschlagene, nie erfolgte oder veraltete Läufe sowie Scheduler-Zustände und erzeugt CSV plus Logdatei.

### Microsoft 365

- [License Assignment Error Audit](M365/License-Assignment-Error-Audit/) — Findet tenantweit fehlerhafte direkte und gruppenbasierte Lizenzzuweisungen, löst SKU- und Gruppeninformationen auf und kennzeichnet u. a. fehlende Usage Locations, ohne Lizenzänderungen auszuführen.

### Entra ID

- [Credential Expiry Audit](Entra-ID/Credential-Expiry-Audit/) — Findet abgelaufene und bald ablaufende Client Secrets sowie Zertifikate von App-Registrierungen und optional Service Principals als read-only CSV-Audit.
- [Emergency Access Account Audit](Entra-ID/Emergency-Access-Account-Audit/) — Prueft definierte Break-Glass-Konten read-only auf Cloud-only-Status, aktive direkte Global-Administrator-Rolle, aktuelle Funktionspruefung und bekannte Conditional-Access-Ausnahmen.
- [MFA Readiness Audit](Entra-ID/MFA-Readiness-Audit/) — Priorisiert Mitglieder und Administratorkonten ohne wirksame MFA-Faehigkeit, erkennt Richtlinienluecken zwischen registrierter und nutzbarer Methode und erzeugt CSV-, JSON- und Log-Ausgaben ohne Remediation.
- [Stale Guest Account Audit](Entra-ID/Stale-Guest-Account-Audit/) — Findet inaktive Gastkonten anhand von `lastSuccessfulSignInDateTime` und erzeugt einen prüfbaren CSV-Report ohne Konten zu verändern.

### Exchange Online

- [External Forwarding Audit](Exchange/External-Forwarding-Audit/) — Prüft mailbox-level Forwarding sowie sichtbare und verborgene Inbox Rules auf externe automatische Weiterleitungen und erzeugt einen read-only CSV-Auditreport.
- [Mailbox Quota Health Audit](Exchange/Mailbox-Quota-Health-Audit/) — Priorisiert Benutzer- und Shared-Mailboxen an Warn-, Sende- oder Sende-/Empfangsgrenzen anhand ihrer tatsaechlichen Exchange-Online-Quotas und erzeugt CSV-, JSON- und Log-Ausgaben ohne Aenderungen.
- [Shared Mailbox Permission Audit](Exchange/Shared-Mailbox-Permission-Audit/) — Konsolidiert FullAccess, SendAs und SendOnBehalf für freigegebene Postfächer und markiert unvollständige oder widersprüchliche Delegierungen als read-only Review-Kandidaten.

### Microsoft Intune

- [Device Compliance State Audit](Intune/Device-Compliance-State-Audit/) — Priorisiert nicht konforme Geräte, Grace-Period-, Konflikt- und Fehlerzustände read-only über Microsoft Graph und exportiert CSV, JSON und Log.
- [Stale Device Audit](Intune/Stale-Device-Audit/) — Findet verwaltete Geräte mit veraltetem `lastSyncDateTime` als read-only Pre-Cleanup-Report.

### Microsoft Purview

- [Retention Policy Distribution Audit](Purview/Retention-Policy-Distribution-Audit/) — Prüft den DistributionStatus und die DistributionResults von Retention Policies und priorisiert Fehler, Pending-Zustände und Warnungen ohne automatische Remediation.

### Microsoft Defender

- [Antivirus Signature Freshness Audit](Defender/Signature-Freshness-Audit/) — Bewertet das lokal gemeldete Alter der Defender-Antivirussignaturen und kennzeichnet fehlende oder nicht lesbare Statusdaten.
- [Device Health & Risk Audit](Defender/Device-Health-Risk-Audit/) — Priorisiert inaktive Geräte, Sensor-Kommunikationsprobleme sowie erhöhte Risk- und Exposure-Werte aus der Defender-for-Endpoint-Machine-API, ohne Remediation auszulösen.

### Microsoft Azure

- [Key Vault Secret Expiry Metadata Audit](Azure/Key-Vault-Secret-Expiry-Metadata-Audit/) — Prüft Ablaufmetadaten der aktuell gelisteten Secrets eines benannten Key Vaults read-only, ohne Secret-Werte oder Versionen abzurufen.
- [Storage Network Exposure Audit](Azure/Storage-Network-Exposure-Audit/) — Inventarisiert die öffentliche Netzwerkfreigabe von Storage Accounts im gewählten Abonnement read-only und priorisiert Konfigurationen mit offenem Standardzugang für eine manuelle Prüfung.
- [Public IP Inventory Audit](Azure/Public-IP-Inventory-Audit/) — Erfasst Public-IP-Konfiguration und Zuordnungshinweise read-only im aktuellen Azure-Abonnement und erzeugt Review-Kandidaten ohne Nutzungs- oder Kostenbehauptung.
- [Unattached Managed Disk Audit](Azure/Unattached-Managed-Disk-Audit/) — Findet seit einem konfigurierbaren Zeitraum nicht angehängte Managed Disks als read-only FinOps-/Cleanup-Kandidaten und berücksichtigt Schutz-Tags sowie unbekanntes Ownership-Alter.

## Sicherheit

Alle Skripte sollten vor dem produktiven Einsatz in einer Testumgebung geprüft werden. Destruktive Aktionen werden vermieden oder müssen explizit aktiviert werden.
