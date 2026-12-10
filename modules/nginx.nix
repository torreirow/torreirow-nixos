{ pkgs, config, ... }:

# Catch-all: onbekende Host-headers worden met 444 afgekapt (geen antwoord).
{
  imports = [ ./nginx-error-pages.nix ];

  # nixpkgs 26.11 levert nginx 1.30.8, maar liet `nginxModules.dav` (en rtmp) uit
  # de standaardlijst van nginxStable vallen; 26.05 had ze er nog bij. De
  # WebDAV-locatie van Baikal (modules/baikal.nix) gebruikt `dav_ext_methods`, en
  # zonder die module faalt `nginx -t` en start nginx helemaal niet meer. rtmp
  # wordt in deze repo niet gebruikt, dav dus wel.
  nixpkgs.overlays = [
    (final: prev: {
      nginxStable = prev.nginxStable.override {
        modules = prev.nginxStable.modules ++ [ prev.nginxModules.dav ];
      };
    })
  ];

  services.nginx = {
    enable = true;

    # Deploy-gate: herladen i.p.v. herstarten bij een configwijziging.
    # Met de standaard (restart) stopt switch-to-configuration eerst de oude
    # nginx en start daarna de nieuwe; faalt die start (zoals op 2026-12-09 met
    # een ontbrekende dav-module), dan ligt de hele 443-poort plat en was het
    # enige signaal een mislukte MCP-verbinding.
    # Met enableReload bestaat ExecReload uit `nginx -t -c /etc/nginx/nginx.conf`
    # gevolgd door `kill -HUP $MAINPID`: een ongeldige config wordt dus nooit
    # toegepast, de draaiende master blijft de oude config serveren, en de
    # mislukte reload laat switch-to-configuration met exitcode 4 eindigen.
    enableReload = true;

    #sslCertificate = "/var/lib/acme/toorren.net/fullchain.pem";
    #sslCertificateKey = "/var/lib/acme/toorren.net/key.pem";

    defaultListenAddresses = [ "0.0.0.0" ];
    defaultSSLListenPort = 443;
    defaultHTTPListenPort = 80;

    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    commonHttpConfig = ''
      limit_req_zone $binary_remote_addr zone=vwlogin:10m rate=5r/m;

      # 'combined' + vhost aan het eind: zo zie je welke site antwoordde, en fail2ban-
      # regexen die op '^<HOST> ' matchen (nginx-scanner) blijven werken.
      log_format combined_host '$remote_addr - $remote_user [$time_local] '
                               '"$request" $status $body_bytes_sent '
                               '"$http_referer" "$http_user_agent" host=$host';
      access_log /var/log/nginx/access.log combined_host;

      # Generieke error pages voor alle sites; de location staat in nginx-error-pages.nix
      error_page 403 /_nginx-errors/403.html;
      error_page 404 /_nginx-errors/404.html;
    '';

    # Alles wat geen eigen vhost heeft (verzonnen subdomeinen via de wildcard-DNS
    # *.toorren.net, direct-IP-bezoek) krijgt 444: nginx sluit de verbinding zonder
    # antwoord. Geen body, geen "site bestaat"-signaal, geen 2,3 kB errorpagina per
    # probe. ACME draait via DNS-01 (Route53), dus er hoeft geen challenge-pad open.
    virtualHosts."wildcard-placeholder" = {
      default = true;
      serverName = "_";

      addSSL = true;
      sslCertificate = "/var/lib/acme/toorren.net/fullchain.pem";
      sslCertificateKey = "/var/lib/acme/toorren.net/key.pem";

      locations."/" = {
        return = "444";
      };

      # Eigen logbestand: de junk-Host-namen blijven zichtbaar, maar de
      # nginx-scanner-jail (die /var/log/nginx/access.log leest) ziet ze niet.
      extraConfig = ''
        access_log /var/log/nginx/unknown-host.log combined_host;
      '';
    };
  };

  networking.firewall.allowedTCPPorts = [ 80 443 ];

  environment.etc."nginx-errors/404.html".text = ''
    <!DOCTYPE html>
    <html lang="nl">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>404 - Pagina niet gevonden</title>
        <style>
            * {
                margin: 0;
                padding: 0;
                box-sizing: border-box;
            }
            body {
                font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
                background: #18222c;
                min-height: 100vh;
                display: flex;
                align-items: center;
                justify-content: center;
                color: #fff;
            }
            .container {
                text-align: center;
                padding: 2rem;
                max-width: 600px;
            }
            .error-code {
                font-size: 8rem;
                font-weight: 700;
                line-height: 1;
                margin-bottom: 1rem;
                text-shadow: 0 4px 8px rgba(0,0,0,0.2);
            }
            .error-image {
                max-width: 400px;
                width: 100%;
                height: auto;
                margin: 2rem auto;
                display: block;
                border-radius: 8px;
                box-shadow: 0 8px 16px rgba(0,0,0,0.2);
            }
            h1 {
                font-size: 2rem;
                margin-bottom: 1rem;
            }
            p {
                font-size: 1.2rem;
                margin-bottom: 2rem;
                opacity: 0.9;
            }
            .home-link {
                display: inline-block;
                padding: 1rem 2rem;
                background: rgba(255,255,255,0.2);
                color: #fff;
                text-decoration: none;
                border-radius: 8px;
                transition: all 0.3s ease;
                backdrop-filter: blur(10px);
                border: 1px solid rgba(255,255,255,0.3);
            }
            .home-link:hover {
                background: rgba(255,255,255,0.3);
                transform: translateY(-2px);
                box-shadow: 0 4px 12px rgba(0,0,0,0.2);
            }
        </style>
    </head>
    <body>
        <div class="container">
            <div class="error-code">404</div>
            <img src="https://toorren.net/errors/404.png" alt="404 Error" class="error-image" onerror="this.style.display='none'">
            <a href="/" class="home-link">← Terug naar home</a>
        </div>
    </body>
    </html>
  '';

  environment.etc."nginx-errors/403.html".text = ''
    <!DOCTYPE html>
    <html lang="nl">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>403 - Toegang Geweigerd</title>
        <style>
            * {
                margin: 0;
                padding: 0;
                box-sizing: border-box;
            }
            body, html {
                width: 100%;
                height: 100%;
                overflow: hidden;
            }
            body {
                background-image: url('https://toorren.net/landing.png');
                background-size: cover;
                background-position: center;
                background-repeat: no-repeat;
                background-attachment: fixed;
            }
        </style>
    </head>
    <body>
    </body>
    </html>
  '';

  # Landing page image (ook gebruikt door toorren.net en de 403-pagina)
  environment.etc."nginx-default/landing.png" = {
    source = ./static/landing.png;
    mode = "0644";
  };

  # 404 error page image
  environment.etc."nginx-errors/404.png" = {
    source = ./static/404.png;
    mode = "0644";
  };

  systemd.tmpfiles.rules = [
    "d /var/www/errors 0755 nginx nginx -"
    "L /var/www/errors/403.html - - - - /etc/nginx-errors/403.html"
    "L /var/www/errors/404.html - - - - /etc/nginx-errors/404.html"
    "L /var/www/errors/404.png - - - - /etc/nginx-errors/404.png"
    "L /var/www/toorren.net/landing.png - - - - /etc/nginx-default/landing.png"
  ];
}

