---
# nixos-uuga
title: xinetd, X Window System, Wi-Fi, su-beperking (4 SCA-checks)
status: completed
type: task
priority: normal
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-23T14:08:13Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

Actie:
- [ ] xinetd: niet geïnstalleerd/actief -> N/A vastleggen.
- [ ] X Window System: aanwezig door desktop/Wayland/Xwayland -> werkstation-uitzondering vastleggen.
- [ ] Wi-Fi: actieve interface is nodig voor laptop -> uitzondering vastleggen.
- [ ] su-beperking: beoordelen of pam_wheel voor su gewenst is (CIS: alleen wheel) en configureren of accepteren.



## Uitgevoerd (2026-12-23)
- su: security.pam.services.su.requireWheel = true in hosts/lobos/security-hardening.nix; /etc/pam.d/su bevat nu `auth required .../pam_wheel.so use_uid` (order 10300) na rootok. Functioneel: alleen wheel (wtoorren) en root mogen su.
- Wi-Fi/WWAN: nmcli radio wwan off uitgevoerd (geen WWAN-modem; NetworkManager.state WWANEnabled=false); wifi staat uit zolang kabel actief (wifi-cable-switch.nix). SCA-check wireless interfaces disabled daardoor nu failed -> passed, maar is kabel-afhankelijk: bij Wi-Fi-gebruik zonder kabel faalt hij weer (bewuste laptop-uitzondering).
- X Window System: niet verwijderd; Xorg aanwezig via services.xserver.enable (DisplayLink/X11-pad), daarnaast Wayland/Xwayland. Vastgelegd als werkstation-uitzondering.
- xinetd: niet geinstalleerd/actief. SCA-check id 36056 blijkt in de policy fout bedraad: condition=none met regel `systemctl is-enabled systemd-timesyncd.service -> ^enabled`; NixOS heeft timesyncd enabled, dus de check faalt los van xinetd. Vastgelegd als beleids-/NixOS-uitzondering.
- su-SCA-check (36169) blijft ondanks werkende pam_wheel op failed omdat elke NixOS-PAM-regel een `# module (order ...)`-comment aan het eind heeft en de policy met `!r:#` hele regels met # uitsluit. Bewust geen ruwe PAM-tekst override gedaan (risico op lock-out).
- SCA-scan 1750369134 (15:07): score 50 -> 51, passed 84 -> 85, failed 82 -> 81 (wireless check passed).
