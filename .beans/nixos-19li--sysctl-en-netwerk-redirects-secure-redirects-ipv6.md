---
# nixos-19li
title: 'Sysctl en netwerk: redirects, secure_redirects, IPv6 RA, ip_forward, firewall (9 SCA-checks)'
status: completed
type: task
priority: high
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-22T19:26:25Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

Bewust: net.ipv4.ip_forward=1 voor Docker (niet uitzetten, staat gedocumenteerd in security-hardening.nix).

Quick wins:
- [ ] net.ipv4.conf.default.send_redirects=0 (alleen all stond op 0 in security-hardening).
- [ ] net.ipv4.conf.all.secure_redirects=0 en net.ipv4.conf.default.secure_redirects=0.
- [ ] net.ipv6.conf.all.accept_ra=0 (en default) beoordelen.
- [ ] Firewallchecks (default deny, loopback, IPv6) verifiëren: NixOS gebruikt nftables, CIS kijkt naar iptables-regels -> waarschijnlijk vals-positief; vastleggen.
- [ ] Opnemen in hosts/lobos/security-hardening.nix en met sysctl/SCA verifiëren.



## Uitgevoerd (2026-12-22)
OpenSpec change: lobos-sysctl-hardening (alle taken afgevinkt).
- In hosts/lobos/security-hardening.nix toegevoegd: net.ipv4.conf.default.send_redirects=0, net.ipv4.conf.all.secure_redirects=0, net.ipv4.conf.default.secure_redirects=0, net.ipv6.conf.all.accept_ra=0, net.ipv6.conf.default.accept_ra=0.
- Bewuste uitzonderingen gedocumenteerd: net.ipv4.ip_forward=1 (Docker), rp_filter niet geforceerd (VPN/asymmetrische routes), firewall draait via nftables (nixos-fw) i.p.v. iptables filter policies.
- Geverifieerd met sysctl -n: alle vijf nieuwe waarden zijn 0, net.ipv4.ip_forward blijft 1; sudo nft list ruleset toont nixos-fw-ketens.
- Nieuwe Wazuh SCA-scan (272872160, 12:07): score 34 -> 38; packet redirect, secure ICMP redirect en IPv6 RA zijn van failed naar passed gegaan. IP forwarding-, rp_filter- en iptables-firewallchecks blijven als gedocumenteerde uitzonderingen open.



## Open punten afgehandeld (2026-12-22)
- Geverifieerd: net.ipv4.ip_forward=1 en net.ipv6.conf.all.forwarding=0 (IPv4-forwarding bewust voor Docker; SCA 3.1.1 blijft open als uitzondering).
- Geverifieerd: net.ipv4.conf.all.rp_filter=0 en default=2 (bewust niet strict; VPN/asymmetrische routes; SCA 3.2.7 blijft open als uitzondering).
- Geverifieerd: firewall draait via nftables (nixos-fw-ketens aanwezig; INPUT hook met nixos-fw). De iptables-gebaseerde CIS-checks zijn vals-positief en blijven als NixOS-uitzondering staan.
