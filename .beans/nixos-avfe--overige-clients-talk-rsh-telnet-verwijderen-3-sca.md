---
# nixos-avfe
title: 'Overige clients: talk, rsh, telnet verwijderen (3 SCA-checks)'
status: completed
type: task
priority: normal
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:55:01Z
updated_at: 2026-12-22T21:38:28Z
parent: nixos-960u
---

Bron: SCA scan 784150831 op lobos.

talk, rsh en telnet zijn aanwezig in /run/current-system/sw/bin (via inetutils in de closure).

Actie:
- [ ] Uitzoeken welke dependency inetutils binnenhaalt (nix why-depends).
- [ ] Verwijderen als niet nodig; verifiëren dat talk/rsh/telnet niet meer in de closure zitten.



## Uitgevoerd (2026-12-22)
- Oorzaak: inetutils stond expliciet in hosts/lobos/programs.nix (leverde o.a. talk, rsh, telnet, rlogin, rcp, rexec, ftp, tftp). Daarnaast trok de home-manager CLI inetutils binnen als runtime-dependency voor `hostname`.
- inetutils uit programs.nix verwijderd; traceroute en whois staan nu expliciet in de lijst (logger uit util-linux, ping uit iputils blijven).
- home-manager CLI overschreven met `home-manager.override { inetutils = hostname-debian; }`, zodat inetutils volledig uit de system-closure verdwijnt.
- Uitgerold op lobos. Geverifieerd: talk/rsh/telnet/rlogin/rcp/rexec/ftp/tftp absent; traceroute/whois/logger/ping aanwezig; `nix-store -qR /run/current-system | grep inetutils` leeg; `home-manager --version` werkt.
- SCA-scan opnieuw gestart (12:31, 39s); de drie checks gebruiken `which <client>` en als wazuh is `command -v` voor talk/rsh/telnet afwezig, dus deze horen nu te passen.



## SCA-verificatie (2026-12-22 22:32)
Scan 124680809: score 38 -> 40, passed 64 -> 67, failed 101 -> 98. De drie checks (talk, rsh, telnet) zijn van failed naar passed gegaan.
