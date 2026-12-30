# Design

## Context

`hosts/lobos/configuration.nix` zet `security.auditd.enable = true`; NixOS zet daarmee
`security.audit.enable = true` (mkDefault) en laadt `security.audit.rules` via
`audit-rules-nixos.service` met `auditctl -R`. De huidige set in
`hosts/lobos/security-hardening.nix` heeft 4 regels (5 geladen regels na toevoegen van
impliciete headers). `/etc/audit/rules.d/` bestaat niet, terwijl de CIS SCA-checks zowel
`auditctl -l` als een `.rules`-bestand onder `/etc/audit/rules.d/` controleren.

De 14 falende SCA-checks (scan 784150831) vallen uiteen in:
- 4.1.1.1–4.1.1.3: `auditd.conf` (`max_log_file`, `max_log_file_action`, `space_left_action`,
  `action_mail_acct`, `admin_space_left_action`);
- 4.1.5–4.1.18: auditregels voor tijd, identiteit, MAC, logins, sessies, DAC-permissies,
  mislukte toegang, mounts, file deletion, sudoers en kernelmodules.

## Aanpak

In `hosts/lobos/security-hardening.nix`:

1. Een `let`-binding `auditRules` met de volledige regelset; `security.audit.rules = auditRules;`.
2. Dezelfde lijst naar `/etc/audit/rules.d/audit.rules` schrijven via
   `environment.etc."audit/rules.d/audit.rules".text = lib.concatStringsSep "\n" auditRules + "\n";`
   (NixOS' eigen auditmodule schrijft dit bestand niet).
3. `security.auditd.settings`:
   ```nix
   max_log_file = 50;               # MiB
   max_log_file_action = "keep_logs";
   space_left_action = "email";
   action_mail_acct = "root";
   admin_space_left_action = "halt";
   ```
   De bestaande NixOS-defaults `space_left = 75` en `admin_space_left = 50` voldoen aan de
   module-assertie (75 > 50).

## Regels (voor zover paden op NixOS bestaan)

- **Tijd**: `adjtimex,settimeofday` (b64/b32), `clock_settime` met `-F a0=0x0` (b64/b32),
  watch `/etc/localtime` `-p wa -k time-change`.
- **Identiteit**: watches op `/etc/passwd`, `/etc/shadow`, `/etc/group`, `/etc/gshadow`
  (`-p wa -k identity`). `/etc/security/opasswd`, `/etc/pam.conf` bestaan niet op NixOS en
  worden overgeslagen; `/etc/pam.d` is een directory (geen losse watch).
- **Sudoers**: `/etc/sudoers` met `-p wa -k scope` (bestaande key `privilege` wordt `scope`);
  `/etc/sudoers.d` bestaat niet en wordt overgeslagen.
- **DAC**: `always,exit` met `-F auid>=1000 -F auid!=unset` voor `chmod,fchmod,fchmodat`,
  `chown,fchown,lchown,fchownat`, en xattr-syscalls (b64 + b32) met key `perm_mod`.
- **Mislukte toegang**: `creat,open,openat,truncate,ftruncate` met `exit=-EACCES` en
  `exit=-EPERM` (b64 + b32), key `access`.
- **Mounts**: `-S mount` (b64 + b32), key `mounts`.
- **Verwijderen**: `unlink,unlinkat,rename,renameat` (b64 + b32), key `delete`.
- **Kernelmodules**: bestaande `init_module,delete_module,finit_module`-regel blijft;
  `/sbin/insmod`, `/sbin/rmmod`, `/sbin/modprobe` bestaan niet op NixOS (store-paden), dus
  geen watches daarop.
- **Login/sessie**: watches op bestaande paden `/var/log/lastlog` (`logins`),
  `/var/log/btmp`, `/var/log/wtmp` en `/var/run/utmp` (`session`); `/var/run/faillock`
  bestaat niet en wordt overgeslagen.

## Risico's en grenzen

- Extra auditregels geven meer logvolume; `max_log_file = 50` MiB en `keep_logs` voorkomen
  automatisch verwijderen. Op een desktop kan dit oplopen; monitor `/var/log/audit` en pas
  `max_log_file`/ruimteacties later aan op basis van metingen.
- SCA-checks die specifiek niet-bestaande NixOS-paden eisen (`/etc/sudoers.d`,
  `/sbin/insmod`, `/etc/security/opasswd`, `/etc/pam.conf`, `/var/run/faillock`) kunnen
  blijven falen; dat wordt als NixOS-afwijking gedocumenteerd, niet door kunstmatige lege
  bestanden te maken.
- Regels worden zowel via `security.audit.rules` (kernel) als via rules.d (SCA-zichtbaarheid)
  aangeboden; één bron in Nix voorkomt drift.
