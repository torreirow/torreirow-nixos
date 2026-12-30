---
# nixos-kbfe
title: 'Mountopties en aparte partities: nodev/noexec, /home /var /var/log (10 SCA-checks)'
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

Lobos heeft een LUKS-root (874G); aparte partities voor /home, /var, /var/log en /var/log/audit ontbreken structureel.

Actie:
- [ ] Mountopties beoordelen: nodev/noexec op /tmp, /var/tmp, /dev/shm; nodev op /home; pas toe waar veilig (let op noexec op /home voor scripts).
- [ ] Aparte partities: accepteren als ontwerpkeuze en als uitzondering documenteren (of herpartitioneren indien vereist).
- [ ] Verifiëren met findmnt en SCA opnieuw.
