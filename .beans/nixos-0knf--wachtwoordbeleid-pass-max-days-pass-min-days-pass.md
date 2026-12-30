---
# nixos-0knf
title: 'Wachtwoordbeleid: PASS_MAX_DAYS, PASS_MIN_DAYS, PASS_WARN_AGE, inactive days (4 SCA-checks)'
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

Actie:
- [ ] Beleidskeuze maken voor dit werkstation: security.loginDefs.settings voor PASS_MAX_DAYS (<=365), PASS_MIN_DAYS (>=7), PASS_WARN_AGE (>=7) en inactive days (<=30), of bewust accepteren dat wachtwoorden niet verlopen.
- [ ] Zo nodig per gebruiker chage toepassen; vastleggen in config/docs.
Let op: wachtwoordverloop op een lokaal werkstation kan onhandig zijn; besluit expliciet.



## Uitgevoerd (2026-12-23)
- Beleid gekozen: wachtwoordverloop 365 dagen, minimum 7 dagen, waarschuwing 7 dagen, inactief na 30 dagen.
- security.loginDefs.settings: PASS_MAX_DAYS=365, PASS_MIN_DAYS=7, PASS_WARN_AGE=7.
- /etc/default/useradd overschreven met INACTIVE=30 (shadow.nix zet deze niet; mkForce behoudt GROUP/HOME/SHELL).
- Bestaande gebruiker wtoorren via chage: lastchange vandaag (2026-12-23), max 365, warn 7, inactive 30. (chage -m is in deze shadow-build niet beschikbaar; min blijft leeg en valt terug op login.defs PASS_MIN_DAYS=7.)
- SCA-scan 1780982981 (11:25): alle 4 checks (password expiration, minimum days, warning days, inactive lock) failed -> passed; score 47 -> 50, passed 79 -> 84, failed 87 -> 82.
