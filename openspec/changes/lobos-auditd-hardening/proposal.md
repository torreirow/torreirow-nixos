# Proposal

## Why

De Wazuh SCA-scan (CIS Distribution Independent Linux v2.0.0, scan `784150831`) op lobos gaf
rule 19007-meldingen voor 14 audit-gerelateerde checks. De audit-daemon draait wel, maar met
slechts 5 regels en een vrijwel lege `auditd.conf`. Daardoor mist de audit trail gebeurtenissen
zoals datum/tijd-wijzigingen, DAC-permissiewijzigingen, file deletions, mounts, sessies en
mislukte bestandstoegang, en is er geen begrenzing/retentie van auditlogs ingesteld.

## What Changes

- `hosts/lobos/security-hardening.nix` krijgt een uitgebreide, declaratieve
  `security.audit.rules`-set voor de ontbrekende CIS-categorieën:
  datum/tijd, identiteit en sudoers, kernelmodules, DAC-permissies, file deletion,
  mounts, login/logout, sessies en mislukte bestandstoegang.
- Dezelfde regels worden als `/etc/audit/rules.d/audit.rules` beschikbaar gemaakt zodat
  SCA-tooling ze op schijf kan vinden (NixOS laadt ze via `audit-rules-nixos` uit de store).
- `security.auditd.settings` krijgt expliciete loggrenzen en acties:
  `max_log_file`, `max_log_file_action = keep_logs`, `space_left_action = email`,
  `action_mail_acct = root` en `admin_space_left_action = halt`.
- Verificatie via `auditctl -l`, `/etc/audit/auditd.conf`, de rules.d-locatie en een
  nieuwe SCA-scan; de bijbehorende bean `nixos-nu8r` wordt bijgewerkt.

## Capabilities

### New Capabilities

Geen.

### Modified Capabilities

- `host-security-baseline`: auditregels en audit-logconfiguratie worden concreet gespecificeerd.

## Impact

- Alleen `hosts/lobos/security-hardening.nix` (config) en documentatie in de bestaande
  OpenSpec-change; geen wijziging aan de audit-daemon zelf of andere hosts.
- Geen nieuwe packages; `audit` is al aanwezig via `security.auditd.enable = true`.
- Houdt rekening met NixOS-paden die niet bestaan (`/sbin/insmod`, `/etc/security/opasswd`,
  `/etc/sudoers.d`, `/etc/pam.conf`): daar komen geen ongeldige watches; de bijbehorende
  SCA-checks blijven waar nodig als uitzondering gedocumenteerd.
