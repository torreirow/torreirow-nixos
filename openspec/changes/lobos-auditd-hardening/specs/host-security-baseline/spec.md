# Spec Delta

## ADDED Requirements

### Requirement: Audit-regels dekken beveiligingsrelevante gebeurtenissen

De host SHALL audit-gebeurtenissen vastleggen voor wijzigingen aan datum/tijd, gebruikers- en
groepsadministratie, sudoers, kernelmodule-activiteit, DAC-permissies, bestandsverwijdering,
mounts, login/logout, sessies en mislukte bestandstoegang.

#### Scenario: Datum- en tijdbepaling wordt gewijzigd

- **WHEN** een proces de systeemtijd of `/etc/localtime` wijzigt
- **THEN** levert `auditctl -l` regels met de key `time-change` voor de betreffende syscalls en watch

#### Scenario: Gebruikers- of groepsadministratie wordt gewijzigd

- **WHEN** `/etc/passwd`, `/etc/shadow`, `/etc/group` of `/etc/gshadow` wordt gewijzigd
- **THEN** is er een watch met `-p wa` en key `identity` actief

#### Scenario: Sudoers wordt gewijzigd

- **WHEN** `/etc/sudoers` wordt gewijzigd
- **THEN** is er een watch met `-p wa` en key `scope` actief

#### Scenario: Bestands- en permissiewijzigingen door gebruikers

- **WHEN** een gebruiker bestanden aanmaakt, verwijdert, hernoemt of permissies wijzigt
- **THEN** leggen geladen regels voor `perm_mod`, `access` en `delete` deze gebeurtenissen vast

#### Scenario: Mounts, login en sessies

- **WHEN** een gebruiker een bestandssysteem mount of een login/sessie start
- **THEN** zijn regels voor `mounts`, `logins` en `session` geladen voor bestaande paden

#### Scenario: Kernelmodules worden geladen of verwijderd

- **WHEN** een kernelmodule wordt geladen of verwijderd
- **THEN** is er een `always,exit`-regel met de key `modules` actief

### Requirement: Audit-logconfiguratie begrenst loggroei en bewaart logs

De host SHALL `auditd` zo configureren dat de maximale loggrootte expliciet is ingesteld,
logs niet automatisch worden verwijderd en bij dreigende schijfvolheid een expliciete actie volgt.

#### Scenario: Loggrootte en retentie

- **WHEN** `/etc/audit/auditd.conf` wordt gelezen
- **THEN** bevat het `max_log_file` en `max_log_file_action = keep_logs`

#### Scenario: Schijfruimte loopt terug

- **WHEN** de beschikbare ruimte voor auditlogs onder de ingestelde grenzen komt
- **THEN** bevat de configuratie `space_left_action = email`, `action_mail_acct = root` en
  `admin_space_left_action = halt`

### Requirement: Audit-regels zijn declaratief en op schijf inzetbaar

De host SHALL dezelfde declaratieve auditregels zowel in de kernel laten laden als in
`/etc/audit/rules.d/audit.rules` aanbieden, zodat auditing en externe SCA-controles dezelfde set zien.

#### Scenario: Regels zijn geladen en vindbaar

- **WHEN** de host is geactiveerd
- **THEN** toont `auditctl -l` de verwachte regels en bestaat `/etc/audit/rules.d/audit.rules`
  met dezelfde inhoud
