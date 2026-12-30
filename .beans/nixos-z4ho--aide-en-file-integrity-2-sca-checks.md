---
# nixos-z4ho
title: AIDE en file integrity (2 SCA-checks)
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

AIDE is niet geïnstalleerd; er is geen periodieke AIDE-check. Compenserende maatregelen: Wazuh FIM (syscheck) en Nix store inhouds-hashes.

Actie:
- [ ] Beslissen: AIDE + timer toevoegen (bijv. aide --init + periodieke check) of de compenserende maatregelen als uitzondering vastleggen.
- [ ] Als AIDE wordt toegevoegd: database buiten de store, timer en alerting inrichten.
