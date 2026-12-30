---
# nixos-rwxt
title: 'Banners en host-access: /etc/issue, issue.net, motd, hosts.allow, hosts.deny (7 SCA-checks)'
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

/etc/hosts.allow, /etc/hosts.deny, /etc/issue.net en /etc/motd ontbreken; OpenSSH op NixOS gebruikt geen tcpd. /etc/issue is een store-symlink.

Actie:
- [ ] Beoordelen of een login-banner (/etc/issue, eventueel /etc/issue.net) gewenst is; zo ja via environment.etc zetten.
- [ ] hosts.allow/hosts.deny en ontbrekende bestanden als N/A vastleggen (geen tcpd; gebruik firewall/AllowUsers).
- [ ] Rechtenchecks als NixOS-symlink-eigenaardigheid documenteren.
