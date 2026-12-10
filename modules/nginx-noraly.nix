{ config, pkgs, ... }:

# CV-site van Noraly (noraly.toorren.net), sinds 2026-12 op malandro i.p.v.
# Cloudflare Pages (openspec change cv-download-gate).
#
#   browser -> nginx (TLS) -> Anubis (proof-of-work) -> nginx backend -> /var/www/noraly-cv
#
# De CV-PDF is alleen te downloaden via de Cap-broker (POST /download); het
# directe pad geeft 404. Het profielwerkstuk-PDF (flipbook) blijft bewust direct
# bereikbaar achter Anubis: de viewer haalt het zelf op.
# Deploy van de site: release.sh in de repo noraly-cv.
let
  backendPort = 8185;
  anubisPort = 9306;
  brokerPort = 8789;
  webroot = "/var/www/noraly-cv";
  cvPdf = "CV-Noraly_van_der_Toorren.pdf";
in
{
  imports = [ ./cv-download.nix ];

  toorren.cvDownload.sites.noraly = {
    port = brokerPort;
    pdfDir = webroot;
    pdfs.nl = cvPdf;
  };

  # services.anubis.package staat in nginx-wouter-resume.nix (zelfde host).
  services.anubis.instances.noraly = {
    settings = {
      BIND = "127.0.0.1:${toString anubisPort}";
      BIND_NETWORK = "tcp";
      TARGET = "http://127.0.0.1:${toString backendPort}";
      PUBLIC_URL = "https://noraly.toorren.net";
      REDIRECT_DOMAINS = "noraly.toorren.net";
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

  systemd.services."anubis-noraly".serviceConfig = {
    Restart = "on-failure";
    RestartSec = 2;
  };

  # Webroot voor release.sh (rsync als wtoorren met sudo, zoals cv-jolijn).
  systemd.tmpfiles.rules = [ "d ${webroot} 0755 nginx nginx -" ];

  services.nginx = {
    virtualHosts."noraly-backend" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = backendPort;
        }
      ];
      http2 = false;
      serverName = "noraly-backend";
      root = webroot;

      locations."/" = {
        tryFiles = "$uri $uri/ =404";
      };

      # CV-PDF alleen via de broker (Cap-token verplicht).
      locations."= /download" = {
        proxyPass = "http://127.0.0.1:${toString brokerPort}";
        extraConfig = ''
          client_max_body_size 8k;
          add_header Cache-Control "no-store";
        '';
      };

      locations."= /${cvPdf}" = {
        return = "404";
      };

      # Relatieve redirects: de backend luistert op een interne poort, die
      # anders in de Location-header van directory-redirects belandt.
      extraConfig = ''
        absolute_redirect off;
        index index.html;
        error_page 404 /404.html;
      '';
    };

    virtualHosts."noraly.toorren.net" = {
      forceSSL = true;
      useACMEHost = "toorren.net";

      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString anubisPort}";
      };

      # ACME draait via DNS-01; niet per ongeluk via Anubis.
      locations."/.well-known/acme-challenge/" = {
        return = "404";
      };
    };
  };
}
