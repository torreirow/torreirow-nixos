# Tasks

## 1. Sysctls aanscherpen

- [x] 1.1 Voeg in `hosts/lobos/security-hardening.nix` toe: `net.ipv4.conf.default.send_redirects = 0`, `net.ipv4.conf.all.secure_redirects = 0`, `net.ipv4.conf.default.secure_redirects = 0`, `net.ipv6.conf.all.accept_ra = 0` en `net.ipv6.conf.default.accept_ra = 0`
- [x] 1.2 Werk de commentaren bij: documenteer de bewuste uitzonderingen (`ip_forward=1` voor Docker, geen `rp_filter`, nftables-firewall vs iptables-SCA-checks)

## 2. Uitrol en verificatie

- [x] 2.1 Rol uit met `sudo nixos-rebuild switch --flake .#lobos` en controleer dat de activatie slaagt
- [x] 2.2 Verifieer met `sysctl -n` dat de nieuwe waarden actief zijn, `net.ipv4.ip_forward` nog 1 is en `sudo nft list ruleset` de nixos-fw-ketens toont
- [x] 2.3 Trigger/verifieer een nieuwe Wazuh SCA-scan: de betreffende rule 19007-meldingen zijn verdwenen; leg de overblijvende uitzonderingen (ip_forward, rp_filter, firewall) vast en werk bean `nixos-19li` bij
