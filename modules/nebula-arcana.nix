# Nebula-netwerk "arcana" (192.168.200.0/24): de lighthouse is arcana-one, niet
# onszelf. Certificaten zijn handmatig aangeleverd door Arcana en staan buiten
# Nix in /etc/nebula (zie /etc/nebula/README.md); ze zijn dus niet met agenix
# beheerd. De tmpfiles-regel maakt ze leesbaar voor de service-user van deze
# netwerk-instantie, die anders (root:root 0600) niets kan lezen.
{ config, lib, ... }:
{
  services.nebula.networks.arcana = {
    ca = "/etc/nebula/ca.crt";
    cert = "/etc/nebula/wtoorren.crt";
    key = "/etc/nebula/wtoorren.key";

    isLighthouse = false;
    isRelay = false;
    lighthouses = [ "192.168.200.1" ];
    staticHostMap."192.168.200.1" = [ "54.93.81.45:4242" ];

    # Vaste poort, zodat de lighthouse ons ook direct kan bereiken in plaats van
    # alleen via de relay/handshake. Niet 4242: dat is al van het toorren-netwerk
    # en twee nebula-processen kunnen niet dezelfde UDP-poort binden. De
    # nixpkgs-module opent deze poort in de host-firewall.
    listen.port = 4243;

    settings = {
      cipher = "aes";
      punchy = {
        punch = true;
        respond = true;
      };
    };

    firewall.outbound = [{ host = "any"; port = "any"; proto = "any"; }];
    firewall.inbound = [{ host = "any"; port = "any"; proto = "any"; }];
  };

  # De Nebula-firewall hierboven is de poortwachter; de host-firewall vertrouwt
  # de tun-interface, net als bij het toorren-netwerk (modules/nebula.nix).
  networking.firewall.trustedInterfaces = [ "nebula.arcana" ];

  # NetworkManager haalde eerder het adres van nebula-interfaces af; laat hem
  # deze interface met rust (alleen waar NM daadwerkelijk draait).
  networking.networkmanager.unmanaged =
    lib.mkIf config.networking.networkmanager.enable [ "interface-name:nebula.*" ];

  # Alleen-lezen voor de netwerk-service-user; de bestanden zelf worden niet
  # door Nix beheerd en blijven dus staan.
  systemd.tmpfiles.rules = [
    "z /etc/nebula 0750 root nebula-arcana -"
    "z /etc/nebula/ca.crt 0640 root nebula-arcana -"
    "z /etc/nebula/wtoorren.crt 0640 root nebula-arcana -"
    "z /etc/nebula/wtoorren.key 0640 root nebula-arcana -"
  ];

  networking.extraHosts = ''
    192.168.200.1 lighthouse1.arcana
    192.168.200.2 arcana-one.arcana
    192.168.200.10 post.arcana
    192.168.200.11 casper.arcana
    192.168.200.12 wtoorren.arcana
  '';
}
