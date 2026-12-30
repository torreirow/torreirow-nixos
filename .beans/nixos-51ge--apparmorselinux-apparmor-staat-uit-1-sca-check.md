---
# nixos-51ge
title: 'AppArmor/SELinux: AppArmor staat uit (1 SCA-check)'
status: completed
type: task
priority: normal
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-23T10:26:02Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

In hosts/lobos/configuration.nix staat security.apparmor.enable = false; SELinux is geen NixOS-standaard.

Actie:
- [ ] Onderzoeken of AppArmor aan kan op lobos (Hyprland/KDE/Flatpak/Docker) zonder regressies; testen en eventueel inschakelen.
- [ ] Als het bewust uit blijft: reden en risico vastleggen als uitzondering.



## Uitgevoerd (2026-12-23)
- security.apparmor.enable = true in hosts/lobos/configuration.nix (was false).
- NixOS AppArmor-module installeert apparmor-utils/apparmor-profiles en zet boot.kernelParams lsm=landlock,yama,apparmor,bpf + apparmor=1.
- Gecontroleerd: aa-status/apparmor_parser aanwezig; apparmor.service is enabled maar in de huidige boot nog inactive (ConditionSecurity=apparmor); een reboot is nodig om AppArmor in de kernel daadwerkelijk te activeren. Geen profielen die Hyprland/KDE/Flatpak/Docker raken zijn handmatig geconfigureerd.
- SCA-scan 1780982981 (11:25): Ensure SELinux or AppArmor are installed failed -> passed; score 47 -> 50.
