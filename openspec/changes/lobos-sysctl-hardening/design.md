# Design

## Context

`hosts/lobos/security-hardening.nix` bevat al een `boot.kernel.sysctl`-blok met o.a.
`fs.protected_*`, `kernel.kptr_restrict`, `net.core.bpf_jit_harden`, `log_martians`,
`accept_redirects = 0` en een expliciete lijst bewust niet-gezette parameters. Uit de
SCA-scan (784150831) en `sysctl -n` op lobos:

| Sysctl | Huidig | CIS-eis | Besluit |
|---|---:|---|---|
| `net.ipv4.conf.default.send_redirects` | 1 | 0 | zetten op 0 |
| `net.ipv4.conf.all.send_redirects` | 0 | 0 | al goed |
| `net.ipv4.conf.all.secure_redirects` | 1 | 0 | zetten op 0 |
| `net.ipv4.conf.default.secure_redirects` | 1 | 0 | zetten op 0 |
| `net.ipv6.conf.all.accept_ra` | 1 | 0 | zetten op 0 (geen global IPv6) |
| `net.ipv6.conf.default.accept_ra` | 1 | 0 | zetten op 0 |
| `net.ipv4.ip_forward` | 1 | 0 | bewust behouden voor Docker (uitzondering) |
| `net.ipv4.conf.all/default.rp_filter` | 0/2 | 1/1 | bewust niet forceren (VPN/asymmetrische routes) |
| firewall (iptables-checks) | nftables | iptables-policy DROP | NixOS-afwijking; firewall draait via nftables |

## Aanpak

In het bestaande `boot.kernel.sysctl`-attribuut toevoegen:

```nix
"net.ipv4.conf.default.send_redirects" = 0;
"net.ipv4.conf.all.secure_redirects" = 0;
"net.ipv4.conf.default.secure_redirects" = 0;
"net.ipv6.conf.all.accept_ra" = 0;
"net.ipv6.conf.default.accept_ra" = 0;
```

Daarnaast de commentaren bijwerken:
- bij de bestaande niet-gezette `accept_ra`/`ip_forward`/`rp_filter` uitleggen waarom ze
  bewust zo blijven (Docker, VPN);
- in de firewall-sectie noteren dat NixOS' nftables-firewall actief is en dat CIS-checks die
  `iptables -L`-policies verwachten daardoor vals-positief kunnen zijn.

## Verificatie

- `sysctl -n net.ipv4.conf.default.send_redirects net.ipv4.conf.all.secure_redirects ...`
  geeft overal 0.
- `sysctl -n net.ipv4.ip_forward` blijft 1.
- `sudo nft list ruleset` toont de actieve `nixos-fw`-ketens.
- Bestaande containers/VPN blijven werken; `net.ipv6.conf.all.accept_ra=0` heeft geen effect
  op global IPv6 omdat lobos geen global IPv6-adres heeft.
- Na een nieuwe SCA-scan verdwijnen de bijbehorende rule 19007-meldingen; de ip_forward-,
  rp_filter- en firewallchecks blijven als gedocumenteerde uitzonderingen.
