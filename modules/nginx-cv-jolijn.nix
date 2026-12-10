{ config, pkgs, ... }:

# CV-site van Jolijn, achter dezelfde Anubis-browsercontrole als de
# Wouter-CV. De publieke vhost proxyt naar Anubis; de statische site staat
# alleen op een lokale backend-vhost. De CV-PDF alleen via de Cap-broker
# (POST /download, modules/cv-download.nix); direct /uploads/*.pdf geeft 404.
let
  backendPort = 8183;
  anubisPort = 9302;
  brokerPort = 8788;
in
{
  imports = [ ./cv-download.nix ];

  toorren.cvDownload.sites.cv-jolijn = {
    port = brokerPort;
    pdfDir = "/var/www/cv-jolijn/uploads";
    # Gegenereerd door pdf.sh bij release.sh (repo jolijn-cv/cv-jolijn).
    pdfs.en = "cv-jolijn-van-der-toorren.pdf";
  };

  services.anubis.instances."cv-jolijn" = {
    settings = {
      BIND = "127.0.0.1:${toString anubisPort}";
      BIND_NETWORK = "tcp";
      TARGET = "http://127.0.0.1:${toString backendPort}";
      PUBLIC_URL = "https://cv-jolijn.toorren.net";
      REDIRECT_DOMAINS = "cv-jolijn.toorren.net";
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

  systemd.services."anubis-cv-jolijn".serviceConfig = {
    Restart = "on-failure";
    RestartSec = 2;
  };

  services.nginx = {
    virtualHosts."cv-jolijn-backend" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = backendPort;
        }
      ];
      http2 = false;
      serverName = "cv-jolijn-backend";
      root = "/var/www/cv-jolijn";

      locations."/" = {
        tryFiles = "$uri $uri/ =404";
      };

      # /cv/ is alleen de printbron voor pdf.sh; die pagina hoort niet publiek.
      locations."^~ /cv" = {
        return = "404";
      };

      # CV-PDF alleen via de broker (Cap-token verplicht).
      locations."= /download" = {
        proxyPass = "http://127.0.0.1:${toString brokerPort}";
        extraConfig = ''
          client_max_body_size 8k;
          add_header Cache-Control "no-store";
        '';
      };

      # Geen directe toegang tot de PDF's in uploads/ (alleen de CV staat daar).
      locations."~* ^/uploads/.*\\.pdf$" = {
        return = "404";
      };

      # Relatieve redirects: de backend luistert op een interne poort, die
      # anders in de Location-header van directory-redirects belandt.
      extraConfig = ''
        absolute_redirect off;
        index index.html;
      '';
    };

    virtualHosts."cv-jolijn.toorren.net" = {
      forceSSL = true;
      useACMEHost = "toorren.net";

      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString anubisPort}";
      };
    };
  };
}
