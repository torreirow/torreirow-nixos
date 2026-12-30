---
# nixos-jdya
title: 'Logging en tijdsynchronisatie: rsyslog, chrony/ntp, cron, journald (17 SCA-checks)'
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

NixOS gebruikt systemd-journald, systemd-timesyncd en systemd-timers; de CIS-checks verwachten rsyslog, chrony/ntp en cron (grotendeels N/A).

Actie:
- [ ] Journald: Storage=persistent en Compress=yes overwegen; ForwardToSyslog alleen als rsyslog echt gewenst is.
- [ ] Controleren of systemd-timesyncd actief is; als CIS per se chrony/ntp wil: keuze maken of als uitzondering documenteren.
- [ ] Rsyslog/cron-checks als N/A documenteren (geen rsyslog/cron daemon; systemd-equivalenten).
