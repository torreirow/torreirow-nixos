# Proposal

## Why

De Wazuh SCA-scan (CIS Distribution Independent Linux v2.0.0, scan `784150831`) op lobos meldde
negen netwerk/sysctl-gerelateerde failures. Enkele daarvan zijn eenvoudige, veilige gaten
(`default.send_redirects`, `secure_redirects` all/default, IPv6 `accept_ra`), terwijl andere
bewuste keuzes zijn (`ip_forward=1` voor Docker, geen `rp_filter` vanwege VPN/asymmetrische
routes) of NixOS-vals-positieven (iptables-gebaseerde firewallchecks terwijl NixOS nftables gebruikt).

## What Changes

- `hosts/lobos/security-hardening.nix` scherpt de resterende ICMP-redirect-gerelateerde
  sysctls aan: `net.ipv4.conf.default.send_redirects = 0`,
  `net.ipv4.conf.all.secure_redirects = 0`, `net.ipv4.conf.default.secure_redirects = 0`.
- IPv6 router advertisements worden geweigerd: `net.ipv6.conf.all.accept_ra = 0` en
  `net.ipv6.conf.default.accept_ra = 0` (lobos heeft geen global IPv6-configuratie; alleen
  link-local op docker0).
- Bewuste uitzonderingen worden expliciet in de commentaren vastgelegd: `ip_forward=1`
  (Docker), `rp_filter` niet op 1 (VPN/asymmetrische routes), en de firewall draait op
  nftables zodat de iptables-gebaseerde CIS-checks niet representatief zijn.
- Verificatie met `sysctl`, `nft list ruleset` en een nieuwe SCA-scan; bean `nixos-19li` wordt
  bijgewerkt.

## Capabilities

### New Capabilities

Geen.

### Modified Capabilities

- `host-security-baseline`: de set gehardende kernelparameters en de bewuste uitzonderingen
  worden uitgebreid/verduidelijkt.

## Impact

- Alleen `hosts/lobos/security-hardening.nix`; geen wijziging aan firewall, Docker of VPN-config.
- Geen nieuwe packages; geen reboot nodig (`sysctl --system` via NixOS-activatie).
- `accept_ra=0` kan IPv6-routeradvertentie-discovery uitschakelen; lobos heeft momenteel geen
  global IPv6-adres/route, dus verwacht geen verlies van bestaande connectiviteit.
