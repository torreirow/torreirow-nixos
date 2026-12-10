{ config, pkgs, ... }:

let
  # Proxy-instellingen die elke it-tools-location deelt.
  proxyHeaders = ''
    proxy_http_version 1.1;
    proxy_set_header Connection "";

    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  '';

  # Alles wat de SPA nodig heeft om te starten en te blijven draaien: hashed
  # JS/CSS, de service worker, favicons, de optionele JSON/markdown-config en de
  # figlet-fonts. Bewust ZONDER auth_request.
  #
  # Reden: it-tools laadt ~460 tool- en icoonchunks lazy en draait achter een
  # service worker. Valt de Authelia-sessie weg (inactivity = 5m), dan gaf
  # auth_request op elke chunk een 401 -> 302 naar de portal. De service worker
  # cachet dat HTML-antwoord onder de .js-URL (CacheFirst met statuses 0/200),
  # de import mislukt, en de app antwoordt daarop met window.location.reload():
  # een oneindige refresh-lus, ook nadat je opnieuw bent ingelogd. De documenten
  # zelf (/) blijven wel achter Authelia.
  staticLocation = {
    proxyPass = "http://127.0.0.1:8085";
    proxyWebsockets = false;
    extraConfig = proxyHeaders;
  };
in
{
  # Enable OCI container support (compatible with Docker)
  virtualisation.oci-containers = {
    backend = "docker"; # or "podman" if you prefer
    
    containers = {
      it-tools = {
        # Eigen build van de fork torreirow/it-tools (gebaseerd op sharevb/it-tools),
        # gebouwd door GitHub Actions. Uitrollen van een nieuwe build:
        #   systemctl restart docker-it-tools   (pull = "always" haalt dan :latest op)
        image = "ghcr.io/torreirow/it-tools:latest";
        pull = "always";

        # Port mapping: host:container. Alleen loopback: Docker-poorten omzeilen de
        # NixOS-firewall, en it-tools hoort alleen via nginx + Authelia bereikbaar te zijn.
        # Het sharevb-image draait nginx-unprivileged en luistert op 8080.
        ports = [
          "127.0.0.1:8085:8080"
        ];
        
        # Optional: Add labels for better organization
        labels = {
          "app" = "it-tools";
          "description" = "IT-Tools - Handy tools for developers";
        };
        
         environment = {
           TZ = "Europe/Amsterdam";
         };
        
      };
    };
  };

  services.nginx.virtualHosts."ittools.toorren.net" = {
    forceSSL = true;
    useACMEHost = "toorren.net";

    # Geen JS-herschrijving of font-proxy naar een CDN meer: het sharevb-image levert
    # zijn ASCII-art-fonts zelf, en de COOP/COEP-headers van het image gaan ongewijzigd door.
    locations."/" = {
      proxyPass = "http://127.0.0.1:8085";
      proxyWebsockets = false;
      extraConfig = ''
        auth_request /authelia;
        error_page 401 = @authelia_portal;

        ${proxyHeaders}
      '';
    };

    # Statische build-output: zie de toelichting bij staticLocation hierboven.
    # Dubbele backslashes: in een Nix-string wordt "\\." één regex-escape "\.".
    locations."~ ^/(assets/|figlet-fonts/|sw\\.js|workbox-[^/]+\\.js|manifest\\.webmanifest|favicon[^/]*|apple-touch-icon\\.png|android-chrome-[^/]+|safari-pinned-tab\\.svg|(tools-filter|tools-settings|external-tools)\\.json|home\\.custom\\.md)" =
      staticLocation;

    # De service worker moet altijd vers uit de browser komen, anders blijft een
    # oude sw.js (met oude precache-manifest) hangen en komt een nieuwe build er
    # niet door.
    locations."= /sw.js" = staticLocation // {
      extraConfig = ''
        ${proxyHeaders}
        add_header Cache-Control "no-store" always;
      '';
    };

  # Authelia redirect named location
  locations."@authelia_portal" = {
    extraConfig = ''
        return 302 https://auth.toorren.net/?rd=$scheme://$http_host$request_uri;
    '';
  };

    # Authelia authentication endpoint
    locations."/authelia" = {
      proxyPass = "http://127.0.0.1:9091/api/verify";
      extraConfig = ''
        internal;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header X-Original-URL $scheme://$http_host$request_uri;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_set_header Content-Length "";
        proxy_pass_request_body off;
      '';
    };
  };

  
}
