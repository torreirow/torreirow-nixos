---
# nixos-nu8r
title: 'Auditd: regels en auditd.conf (14 SCA-checks)'
status: completed
type: task
priority: high
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:54:35Z
updated_at: 2026-12-23T08:33:44Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos (CIS Distribution Independent Linux v2.0.0).

Status: nu 5 auditregels geladen; auditd.conf mist o.a. max_log_file, max_log_file_action, space_left_action.

Actie:
- [ ] Ontbrekende auditregels toevoegen voor: datum/tijd, gebruikers/groepen, sudoers, module load/unload, file deletion, DAC-permissies, login/logout, sessies, mounts, unsuccessful unauthorized access.
- [ ] auditd.conf-instellingen zetten (loggrootte, rotatie/-actie bij vol, ruimte-acties) via NixOS-opties.
- [ ] Verifiëren met 'auditctl -l' en SCA opnieuw laten scannen; rule 19004-score opnieuw bekijken.
Let op: regels genereren op een desktop ruis/I/O; houd ze gericht.



## Uitgevoerd (2026-12-22)
OpenSpec change: lobos-auditd-hardening (alle taken afgevinkt).
- 29 auditregels geladen via security.audit.rules (identity, sudoers/scope, time-change, modules, perm_mod, access, mounts, delete, logins, session) plus dezelfde set in /etc/audit/rules.d/audit.rules.
- auditd.conf: max_log_file=50, max_log_file_action=keep_logs, space_left_action=email, action_mail_acct=root, admin_space_left_action=halt; auditd per SIGHUP geherconfigureerd.
- Geverifieerd: auditctl -l toont 29 regels; auditd en audit-rules-nixos active.
- Wazuh SCA opnieuw gescand (scan 272872160, 12:07): score 34 -> 38, passed 57 -> 64, failed 107 -> 101. De 3 auditd.conf-checks zijn gefixt; auditregel-checks blijven in SCA op failed staan omdat wazuh-modulesd als unprivileged user draait en CAP_AUDIT_CONTROL nodig heeft voor auditctl -l (bewuste sandbox-keuze; niet toegekend). NixOS-paden zonder bestand (/etc/sudoers.d, /sbin/insmod, /etc/security/opasswd, /var/run/faillock) blijven eveneens open.
- Let op: auditd logt bij herladen dat /usr/lib/sendmail niet bestaat, dus de email-actie kan niet mailen; admin_space_left_action=halt blijft wel werken.



## Open punten afgehandeld (2026-12-22)
- Extra geldige watches toegevoegd voor /etc/nsswitch.conf en /etc/pam.d; nu 31 auditregels geladen.
- Audit-regel-SCA-checks blijven op failed staan omdat wazuh-modulesd onprivileged draait en voor auditctl -l CAP_AUDIT_CONTROL nodig heeft. Die brede capability is bewust NIET toegekend (compromitteerde agent zou auditregels kunnen wijzigen); geaccepteerde uitzondering.
- NixOS-paden zonder bestand blijven gedocumenteerde uitzonderingen: /etc/gshadow, /etc/sudoers.d, /etc/security/opasswd, /etc/pam.conf, /sbin/insmod|rmmod|modprobe, /var/run/faillock.
- Auditd-emailwaarschuwing is opgelost: /usr/lib/sendmail -> /run/wrappers/bin/sendmail (msmtp via malandro); na SIGHUP geen sendmail-waarschuwing meer.



## Auditruis/valse buffer-alerts (2026-12-23)
- Na de auditregels veroorzaakte een nix build ~295k audit-events/2,5 min (totaal 429k/dag, /var/log/audit 1,9G) doordat perm_mod/access/mounts/delete-regels ook root-acties (uid=0, auid=1000) logden.
- Alle 14 brede syscall-regels (perm_mod 6, access 4, mounts 2, delete 2) hebben nu `-F uid!=0`; auditctl -l toont 31 regels met deze 14 extra filters. SCA-regex blijft voldoen (auid>=1000 + auid!=-1 aanwezig).
- Getest: root chmod genereert geen perm_mod-audit-event meer; verwachte daling van Nix-build-auditruis en Wazuh-bufferoverflow (rules 202/203).
