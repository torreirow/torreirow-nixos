# Spec Delta

## ADDED Requirements

### Requirement: ICMP-redirects en IPv6-routeradvertenties zijn geweigerd

De host SHALL het verzenden van IPv4-pakketredirects en het accepteren van secure ICMP-redirects
en IPv6-routeradvertenties uitschakelen, zonder de bestaande functionaliteit van Docker, VPN
of lokale netwerken te breken.

#### Scenario: Pakketredirects en secure redirects

- **WHEN** de kernelparameters van de host worden uitgelezen
- **THEN** zijn `net.ipv4.conf.all.send_redirects`, `net.ipv4.conf.default.send_redirects`,
  `net.ipv4.conf.all.secure_redirects` en `net.ipv4.conf.default.secure_redirects` alle `0`

#### Scenario: IPv6-routeradvertenties

- **WHEN** de kernelparameters van de host worden uitgelezen
- **THEN** zijn `net.ipv6.conf.all.accept_ra` en `net.ipv6.conf.default.accept_ra` beide `0`

### Requirement: Bewuste netwerkuitzonderingen blijven behouden en gedocumenteerd

De host SHALL de voor Docker en VPN noodzakelijke netwerkfunctionaliteit behouden en de
bijbehorende CIS-afwijkingen expliciet documenteren.

#### Scenario: Container- en VPN-functionaliteit

- **WHEN** containers of VPN-verbindingen verkeer doorsturen
- **THEN** blijft `net.ipv4.ip_forward = 1` en blijft `rp_filter` ongemoeid zodat
  asymmetrische routes en VPN-tunnels blijven werken

#### Scenario: Firewall-audit op NixOS

- **WHEN** een CIS-controle de actieve firewall via iptables probeert vast te stellen
- **THEN** is vastgelegd dat lobos NixOS-firewalling via nftables gebruikt en dat de
  iptables-gebaseerde controles daarom als NixOS-afwijking worden beoordeeld
