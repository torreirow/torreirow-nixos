{ pkgs, lib, ... }:

{
  services.prometheus = {
    enable = true;
    port = 9090;
    retentionTime = "60d";
    stateDir = "prometheus2";

    exporters.node = {
      enable = true;
      enabledCollectors = [ "textfile" ];
      extraFlags = [ "--collector.textfile.directory=/var/lib/prometheus-node-exporter-textfiles" ];
    };

    globalConfig.scrape_interval = "30s";

    # Basis-scrapes voor Prometheus zelf en de node exporter
    scrapeConfigs = [
      {
        job_name = "prometheus";
        static_configs = [{ targets = [ "localhost:9090" ]; }];
      }
      {
        job_name = "node";
        static_configs = [{ targets = [ "localhost:9100" ]; }];
      }
      {
        job_name = "vulnix";
        static_configs = [{ targets = [ "localhost:9109" ]; }];
      }

    ];

    # Laat klantmodules extra scrapes toevoegen
    alertmanagers = [
      {
        static_configs = [{ targets = [ "localhost:9093" ]; }];
      }
    ];

    # Algemene regels of alerts
    # Gebruik lib.mkBefore zodat andere modules hier extra alerts aan kunnen toevoegen
    ruleFiles = lib.mkBefore [
      ./alerts/test-alerts.yml
      ./alerts/service-alerts.yml
      ./alerts/internet-alerts.yml
      ./alerts/tuya-alerts.yml
      ./alerts/device-tracker-alerts.yml
      ./alerts/atag-alerts.yml
      ./alerts/wifi-alerts.yml
      ./alerts/plant-alerts.yml
    ];
  };

  # 9090 (Prometheus-UI) bewust niet open: die loopt via nginx
  # (prometheus.toorren.net → 127.0.0.1:9090) en Grafana praat via localhost.
  networking.firewall.allowedTCPPorts = [ 9100 9115 9109 ];

  # Directory voor textfile collector metrics
  # 1777 = rwxrwxrwt (sticky bit, iedereen kan schrijven maar alleen owner kan verwijderen)
  systemd.tmpfiles.rules = [
    "d /var/lib/prometheus-node-exporter-textfiles 1777 node-exporter node-exporter -"
  ];

  # Override systemd service om custom storage path te gebruiken via symlink
  systemd.services.prometheus = {
    serviceConfig.StateDirectory = lib.mkForce "";

    # Wacht tot /data/external gemount is voordat Prometheus start
    # Anders kan Prometheus niet naar /var/lib/prometheus2 (symlink naar /data/external/prometheus)
    after = [ "data-external.mount" ];
    requires = [ "data-external.mount" ];
  };
}

