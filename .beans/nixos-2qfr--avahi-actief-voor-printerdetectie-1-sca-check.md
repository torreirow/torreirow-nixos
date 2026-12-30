---
# nixos-2qfr
title: 'Avahi: actief voor printerdetectie (1 SCA-check)'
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

services.avahi.enable = true (printer/mDNS-detectie).

Actie:
- [ ] Beslissen of Avahi nodig blijft; zo nee uitzetten (en printers expliciet configureren).
- [ ] Zo ja: als bewuste uitzondering vastleggen.
