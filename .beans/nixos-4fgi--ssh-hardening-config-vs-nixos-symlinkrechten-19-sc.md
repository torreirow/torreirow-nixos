---
# nixos-4fgi
title: 'SSH-hardening: config vs NixOS-symlinkrechten (19 SCA-checks)'
status: completed
type: task
priority: normal
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-23T08:38:22Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

Huidig: PermitRootLogin prohibit-password, PasswordAuthentication yes, LoginGraceTime 0, LogLevel INFO; MaxAuthTries/MaxSessions/MaxStartups niet gezet; AllowTcpForwarding default aan.

Actie:
- [ ] Beoordeel en zet gewenste sshd-opties: PermitRootLogin, PasswordAuthentication, MaxAuthTries<=4, MaxSessions<=4, MaxStartups, LoginGraceTime<=60, AllowTcpForwarding, LogLevel, PAM, PermitEmptyPasswords, PermitUserEnvironment, IgnoreRhosts, X11Forwarding, idle timeout, banner.
- [ ] Rechtenchecks op /etc/ssh/sshd_config en hostkeys: NixOS store-symlink (0444) geeft vals-positief; vastleggen als geaccepteerde afwijking.



## Uitgevoerd (2026-12-23)
- In hosts/lobos/configuration.nix services.openssh.settings gezet: PermitRootLogin=no, PasswordAuthentication=no, KbdInteractiveAuthentication=no, PermitEmptyPasswords=no, PermitUserEnvironment=no, MaxAuthTries=4, MaxSessions=4, MaxStartups=10:30:60, LoginGraceTime=60, LogLevel=VERBOSE, IgnoreRhosts=yes, HostbasedAuthentication=no, AllowTcpForwarding=no, X11Forwarding=no, UsePAM=yes, ClientAliveInterval=300, ClientAliveCountMax=3, AllowUsers=[wtoorren], Banner=/etc/issue.net; /etc/issue.net aangemaakt.
- Uitgerold; sshd -T bevestigt alle waarden.
- SCA scan 1525362271 (09:37): score 40 -> 42, passed 67 -> 70, failed 98 -> 96, invalid 25 -> 24. MaxAuthTries en SSH access limited zijn failed -> passed.
- Open uitzonderingen: de sshd -T-gebaseerde checks (14+) blijven failed omdat wazuh-modulesd onprivileged de private hostkeys niet kan lezen; rechtenchecks op /etc/ssh/sshd_config (store-symlink 0444) en ontbrekende ecdsa-hostkey zijn NixOS-eigenaardigheden. Geen hostkey-rechten verruimd.
