{ config, lib, pkgs, ... }:

# Cap-downloadbroker voor de CV-sites (openspec change cv-download-gate).
#
# Eén broker-instantie per site, allemaal hetzelfde script
# (cv-download-broker.py) met eigen PDF-map en poort. De drie sites delen één
# Cap-site-key (a9194a3d45) en dus één agenix-secret; alle instanties draaien
# als user `cv-download`, die het secret mag lezen.
#
# nginx: op de backend-vhost van de site `location = /download` naar
# 127.0.0.1:<port>, en de PDF zelf direct op 404.

let
  cfg = config.toorren.cvDownload;

  siteModule = { name, ... }: {
    options = {
      serviceName = lib.mkOption {
        type = lib.types.str;
        default = "cv-download-${name}";
        description = "Naam van de systemd-service.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        description = "Luisterpoort op 127.0.0.1.";
      };
      pdfDir = lib.mkOption {
        type = lib.types.str;
        description = "Map met de PDF's (alleen-lezen voor de broker).";
      };
      pdfs = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        description = ''
          Taal -> bestandsnaam in pdfDir. Bij één item negeert de broker de
          "lang" uit het verzoek.
        '';
      };
    };
  };
in
{
  options.toorren.cvDownload = {
    siteKey = lib.mkOption {
      type = lib.types.str;
      default = "a9194a3d45";
      description = "Cap-site-key die de CV-sites delen.";
    };
    sites = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule siteModule);
      default = { };
      description = "Broker-instanties per CV-site.";
    };
  };

  config = lib.mkIf (cfg.sites != { }) {
    assertions = [
      {
        assertion =
          let ports = lib.mapAttrsToList (_: s: s.port) cfg.sites;
          in lib.length ports == lib.length (lib.unique ports);
        message = "toorren.cvDownload.sites: elke broker heeft een eigen poort nodig.";
      }
    ];

    # Cap key-secret van site key a9194a3d45 (agenix; nooit plaintext in de repo).
    age.secrets.cap-cv-secret = {
      file = ../secrets/cap-cv-secret.age;
      path = "/run/secrets/cap-cv-secret";
      owner = "cv-download";
      group = "cv-download";
      mode = "0400";
    };

    users.groups.cv-download = { };
    users.users.cv-download = {
      isSystemUser = true;
      group = "cv-download";
      # /run/keys (waar agenix de secrets neerzet) is root:keys 0750.
      extraGroups = [ "keys" ];
    };

    systemd.services = lib.mapAttrs' (name: site: lib.nameValuePair site.serviceName {
      description = "CV-downloadbroker ${name} (Cap siteverify)";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      environment = {
        CAP_SITE_KEY = cfg.siteKey;
        CAP_SECRET_FILE = config.age.secrets.cap-cv-secret.path;
        PDF_DIR = site.pdfDir;
        PDFS = builtins.toJSON site.pdfs;
        PORT = toString site.port;
      };
      serviceConfig = {
        ExecStart = "${pkgs.python3}/bin/python3 ${./cv-download-broker.py}";
        User = "cv-download";
        Group = "cv-download";
        Restart = "on-failure";
        RestartSec = 2;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        # "-": niet fataal als de map (nog) niet bestaat, bv. vóór de eerste release.
        ReadOnlyPaths = [ "-${site.pdfDir}" ];
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
      };
    }) cfg.sites;
  };
}
