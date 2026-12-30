---
# nixos-i7rf
title: 'Kernelmodules en filesystems: DCCP, SCTP, RDS, TIPC, USB, squashfs, FAT e.a. (12 SCA-checks)'
status: completed
type: task
priority: normal
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-23T10:07:07Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

Niet blind blacklisten:
- USB-opslag en FAT: nodig voor USB-gebruik en EFI /boot (FAT); 'FAT limited' betekent niet simpelweg zwartlijsten.
- squashfs: Flatpak staat aan (services.flatpak.enable) en gebruikt squashfs.
- Wi-Fi: laptop heeft Wi-Fi nodig.

Actie:
- [ ] Beoordelen welke ongebruikte modules veilig te blacklisten zijn via boot.blacklistedKernelModules (o.a. cramfs, freevxfs, hfs, hfsplus, jffs2, DCCP, SCTP, RDS, TIPC; alleen wat niet nodig is).
- [ ] Verifiëren dat niets breekt (Flatpak, /boot, USB) en dat modules niet geladen zijn.
- [ ] Besluiten en uitzonderingen vastleggen in de module/hostconfig.



## Uitgevoerd (2026-12-23)
- In hosts/lobos/security-hardening.nix boot.extraModprobeConfig toegevoegd met `install <module> /bin/false` voor cramfs, freevxfs, hfs, hfsplus, jffs2, dccp, sctp, rds en tipc (SCA verwacht install /bin/false; blacklist alleen is onvoldoende).
- Bewuste niet-geblokkeerde uitzonderingen gedocumenteerd: usb_storage (USB-opslag nodig), vfat/FAT (EFI-/bootpartitie + USB; SCA gebruikt bovendien niet-bestaand /sbin/modprobe), squashfs (Flatpak), Wi-Fi (ath11k/mt7921e).
- Uitgerold; modprobe -n -v toont voor de 9 modules `install /bin/false`; geen van de modules geladen; vfat/squashfs/usb_storage nog beschikbaar; Flatpak werkt.
- SCA scan 367654944 (11:06): score 42 -> 47, passed 70 -> 79, failed 96 -> 87. Precies de 9 modules (cramfs, freevxfs, jffs2, hfs, hfsplus, DCCP, SCTP, RDS, TIPC) zijn failed -> passed.
