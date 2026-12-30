---
# nixos-0dbb
title: 'Bootloader: systemd-boot (geen GRUB) en bootloader-wachtwoord (2 SCA-checks)'
status: todo
type: task
priority: low
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-22T10:55:01Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

Lobos gebruikt systemd-boot, geen GRUB; /boot/grub/grub.cfg bestaat niet -> N/A vals-positief. Bootloader-wachtwoord is niet ingesteld.

Actie:
- [ ] GRUB-checks als N/A vastleggen (systemd-boot).
- [ ] Beslissen of een bootloader-wachtwoord nodig is (LUKS/TPM beschermt schijf; fysieke toegang); vastleggen.
