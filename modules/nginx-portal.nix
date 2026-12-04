{ config, pkgs, ... }:

# Portal op toorren.net: statische pagina's, achter Anubis (proof-of-work).
#
# Bezoekersflow:
#   browser -> nginx (TLS) -> Anubis -> nginx backend -> /var/www/toorren.net
#
# Een paar paden blijven bewust buiten Anubis:
#   /errors/     de errorpagina's van alle andere vhosts laden hier hun plaatje
#   /landing.png idem, gebruikt in de 403-pagina
#   /dindoa/     wordt elk uur door een Google Apps Script opgehaald
let
  backendPort = 9305;
  anubisPort = 9304;
in
{
  services.phpfpm.pools.portal = {
    user = "nginx";
    group = "nginx";

    phpPackage = pkgs.php83;

    settings = {
      "listen.owner" = "nginx";
      "listen.group" = "nginx";
      "pm" = "ondemand";
      "pm.max_children" = 5;
      "pm.process_idle_timeout" = "10s";
    };
  };

  # Anubis: proof-of-work voor elke request. De catch-all-regel vervangt de
  # standaardregels, omdat die gewone browsers juist zouden allowen.
  # `services.anubis.package` staat al in nginx-wouter-resume.nix (zelfde host);
  # dubbel definiëren botst.
  services.anubis.instances.portal = {
    settings = {
      BIND = "127.0.0.1:${toString anubisPort}";
      BIND_NETWORK = "tcp";
      TARGET = "http://127.0.0.1:${toString backendPort}";
      PUBLIC_URL = "https://toorren.net";
      REDIRECT_DOMAINS = "toorren.net";
      DIFFICULTY = 4;
      OG_PASSTHROUGH = true;
    };
    policy = {
      useDefaultBotRules = false;
      extraBots = [
        {
          name = "everyone";
          user_agent_regex = ".*";
          action = "CHALLENGE";
        }
      ];
    };
  };

  systemd.services."anubis-portal".serviceConfig = {
    Restart = "on-failure";
    RestartSec = 2;
  };

  services.nginx = {
    # Lokale backend: alleen bereikbaar vanaf deze host, hier staan de
    # statische bestanden en (voor het geval dat) de PHP-pool.
    virtualHosts."portal-backend" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = backendPort;
        }
      ];
      http2 = false;
      serverName = "portal-backend";

      root = "/var/www/toorren.net";

      locations."/" = {
        tryFiles = "$uri $uri/ =404";
      };

      locations."~ \\.php$" = {
        extraConfig = ''
          fastcgi_pass unix:${config.services.phpfpm.pools.portal.socket};
          fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
          include ${pkgs.nginx}/conf/fastcgi_params;
        '';
      };

      locations."~* ^/errors/.*\\.png$" = {
        root = "/var/www";
      };

      # Relatieve redirects: deze backend luistert op 9305, waardoor nginx bij
      # bijv. /week -> /week/ anders "http://toorren.net:9305/week/" in de
      # Location zet; die poort is publiek niet bereikbaar.
      extraConfig = ''
        absolute_redirect off;
        index index.php index.html;
      '';
    };

    # Publieke host: alles via Anubis, behalve de uitzonderingen hierboven.
    virtualHosts."toorren.net" = {
      forceSSL = true;
      useACMEHost = "toorren.net";

      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString anubisPort}";
        extraConfig = "";
      };

      locations."^~ /errors/" = {
        proxyPass = "http://127.0.0.1:${toString backendPort}";
        extraConfig = "access_log off;";
      };

      locations."= /landing.png" = {
        proxyPass = "http://127.0.0.1:${toString backendPort}";
      };

      locations."^~ /dindoa/" = {
        proxyPass = "http://127.0.0.1:${toString backendPort}";
      };

      # ACME draait via DNS-01; geen HTTP-challengepad nodig. Wel expliciet
      # afvangen zodat het niet per ongeluk via Anubis loopt.
      locations."/.well-known/acme-challenge/" = {
        return = "404";
      };
    };

    virtualHosts."www.toorren.net" = {
      forceSSL = true;
      useACMEHost = "toorren.net";
      globalRedirect = "toorren.net";
    };
  };

  systemd.tmpfiles.rules = [
    "d /var/www/toorren.net 0755 nginx nginx -"
  ];
}
