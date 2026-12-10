{ config, pkgs, ... }:

{
  # Agenix secret for DocSeal environment variables
  age.secrets.docseal-env = {
    file = ../secrets/docseal-env.age;
    path = "/run/agenix/docseal-env";
    mode = "0400";
  };

  # DocSeal - Open source document signing platform
  virtualisation.oci-containers.containers.docseal = {
    # Pinned to specific version to ensure custom templates stay compatible
    # Update manually by changing SHA256 digest after testing
    # Current: 3.4.1 (2026-11-30). De overschreven views zijn ongewijzigd t.o.v.
    # 2.5.1, dus de custom templates zijn één-op-één overgenomen.
    image = "docuseal/docuseal@sha256:a04d43bf6367d92f4e056c5fa289d315170f48cf48e1066979e0b12d4085188d";
    environment = {
      # Public URL
      HOST = "onzeovereenkomst.wereldvanbegrip.nl";

      # Force SSL since we're behind HTTPS reverse proxy
      FORCE_SSL = "true";

      # All sensitive data (DB credentials, secrets) loaded from agenix via --env-file

      TZ = "Europe/Amsterdam";
    };
    # Custom templates/assets staan in de repo (modules/docseal-custom/), met de
    # upstream-originelen van de gepinde versie ernaast in upstream-<versie>/.
    # Bij een upgrade: diff upstream-<oud> tegen de views in het nieuwe image en
    # neem de wijzigingen over in templates/ — zie modules/docseal-custom/README.md
    volumes = [
      "/data/external/docseal:/data"
      # Custom landing page
      "${./docseal-custom/templates/pages/landing.html.erb}:/app/app/views/pages/landing.html.erb:ro"
      # Custom navbar title (logo)
      "${./docseal-custom/templates/shared/_title.html.erb}:/app/app/views/shared/_title.html.erb:ro"
      # Custom assets (logo, etc)
      "${./docseal-custom/assets}:/app/public/custom:ro"
      # Replace apple-icon with WvB logo
      "${./docseal-custom/assets/wvb-logo-notxt.png}:/app/public/apple-icon-180x180.png:ro"
    ];
    ports = [
      "127.0.0.1:8090:3000"  # DocSeal web interface
    ];
    extraOptions = [
      "--add-host=host.docker.internal:host-gateway"  # Allow container to reach host PostgreSQL
      "--env-file=${config.age.secrets.docseal-env.path}"  # Load secrets from agenix
    ];
  };

  # DocSeal gebruikt de host-PostgreSQL (via host.docker.internal).
  systemd.services.docker-docseal = {
    after = [ "postgresql.target" ];
    requires = [ "postgresql.target" ];
  };

  # De pg_dump die vóór een image-upgrade wordt gemaakt is een tijdelijk
  # vangnet. Deze timer ruimt zulke kopieën na 7 dagen op. Bewust alleen op
  # `docseal-pre-*.dump` in de bovenste map: de documenten zelf staan in
  # /data/external/docseal/docuseal en blijven ongemoeid.
  systemd.services.docseal-dump-cleanup = {
    description = "Ruim oude DocuSeal pg_dump-kopieën op";
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.findutils}/bin/find /data/external/docseal \
        -maxdepth 1 -type f -name 'docseal-pre-*.dump' -mtime +7 -print -delete
    '';
  };

  systemd.timers.docseal-dump-cleanup = {
    description = "Dagelijkse opruiming van DocuSeal pg_dump-kopieën";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
  };

  # Create docseal data directories
  systemd.tmpfiles.rules = [
    "d /data/external/docseal 0755 root root -"
  ];

  # PostgreSQL: Allow Docker container access
  services.postgresql.authentication = pkgs.lib.mkOverride 10 ''
    # Docker containers
    host docseal docseal 172.17.0.0/16 trust
    # Solidtime draait in een eigen bridge (172.23.0.0/16); /12 dekt alle Docker-subnetten.
    host solidtime solidtime 172.16.0.0/12 scram-sha-256
    host paperless paperless 172.18.0.0/16 md5
    host opsknight opsknight 172.17.0.0/16 md5
    host opsknight opsknight 192.168.2.0/24 scram-sha-256
    host opsknight opsknight 192.168.2.0/24 md5

    # Default rules
    local all postgres         peer map=postgres
    local all all              peer
    host  all all 127.0.0.1/32 md5
    host  all all ::1/128      md5
  '';

  # Nginx reverse proxy (without Authelia - public access)
  services.nginx.virtualHosts."onzeovereenkomst.wereldvanbegrip.nl" = {
    useACMEHost = "wereldvanbegrip.nl";
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:8090";
      proxyWebsockets = true;
      extraConfig = ''
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };
  };
}
