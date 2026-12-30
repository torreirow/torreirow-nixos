# Tasks

## 1. Auditregels en auditd-configuratie op lobos

- [x] 1.1 Breid `hosts/lobos/security-hardening.nix` uit met een `auditRules`-lijst voor tijd, identiteit, sudoers, kernelmodules, DAC-permissies, file deletion, mounts, mislukte toegang, login en sessies; koppel deze aan `security.audit.rules`
- [x] 1.2 Zet `security.auditd.settings` met `max_log_file`, `max_log_file_action = keep_logs`, `space_left_action = email`, `action_mail_acct = root` en `admin_space_left_action = halt`
- [x] 1.3 Schrijf dezelfde `auditRules` naar `/etc/audit/rules.d/audit.rules` via `environment.etc` (zodat SCA-tooling ze op schijf vindt)

## 2. Uitrol en verificatie

- [x] 2.1 Rol uit met `sudo nixos-rebuild switch --flake .#lobos` en bevestig dat `audit-rules-nixos.service` en `auditd.service` actief zijn zonder fouten in de journal
- [x] 2.2 Verifieer met `auditctl -l` dat de nieuwe regels geladen zijn en met `cat /etc/audit/auditd.conf` dat de loginstellingen aanwezig zijn; controleer `/etc/audit/rules.d/audit.rules`
- [x] 2.3 Wacht op of trigger een nieuwe Wazuh SCA-scan en vergelijk de audit-gerelateerde rule 19007/19004-resultaten met scan 784150831; werk bean `nixos-nu8r` bij met resultaat en eventuele NixOS-uitzonderingen
