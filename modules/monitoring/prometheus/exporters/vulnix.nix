{ config, pkgs, lib, ... }:

let
  pythonEnv = pkgs.python3.withPackages (ps: [
    ps.prometheus-client
    ps.flask
  ]);

  # Python script wordt als bestand in /bin geplaatst
  vulnixExporter = pkgs.writeTextFile {
    name = "vulnix-exporter.py";
    destination = "/bin/vulnix-exporter.py";
    executable = true;
text = ''
  #!/usr/bin/env python3

import json
import socket
from flask import Flask, Response
from prometheus_client import generate_latest, CONTENT_TYPE_LATEST, Gauge

app = Flask(__name__)

# Dynamisch endpoint (hostname)
endpoint = socket.gethostname()

# Prometheus metrics with labels
# vulnix --json levert per package een entry met affected_by (CVE-ids) en
# cvssv3_basescore ({cve: score}); er is geen severity-veld. Ernst volgt de
# CVSSv3-schaal; een CVE zonder score telt als unknown.
g_pkgs  = Gauge("vulnix_packages_affected", "Packages with at least one vulnerability", ["endpoint"])
g_total = Gauge("vulnix_vulnerabilities_total", "Vulnerabilities (package x CVE)", ["endpoint"])
g_crit  = Gauge("vulnix_critical_total", "Critical vulnerabilities (CVSSv3 >= 9.0)", ["endpoint"])
g_high  = Gauge("vulnix_high_total", "High vulnerabilities (CVSSv3 7.0-8.9)", ["endpoint"])
g_med   = Gauge("vulnix_medium_total", "Medium vulnerabilities (CVSSv3 4.0-6.9)", ["endpoint"])
g_low   = Gauge("vulnix_low_total", "Low vulnerabilities (CVSSv3 0.1-3.9)", ["endpoint"])
g_unk   = Gauge("vulnix_unknown_total", "Vulnerabilities without CVSSv3 score", ["endpoint"])

def severity(score):
    if not isinstance(score, (int, float)) or score <= 0:
        return "unknown"
    if score >= 9.0:
        return "critical"
    if score >= 7.0:
        return "high"
    if score >= 4.0:
        return "medium"
    return "low"

@app.route("/metrics")
def metrics():
    try:
        with open("/var/lib/vulnix/vulnix.json") as f:
            vulns = json.load(f)

        counts = {"critical": 0, "high": 0, "medium": 0, "low": 0, "unknown": 0}
        total = 0
        for v in vulns:
            scores = v.get("cvssv3_basescore") or {}
            for cve in v.get("affected_by") or []:
                total += 1
                counts[severity(scores.get(cve))] += 1

        g_pkgs.labels(endpoint).set(len(vulns))
        g_total.labels(endpoint).set(total)
        g_crit.labels(endpoint).set(counts["critical"])
        g_high.labels(endpoint).set(counts["high"])
        g_med.labels(endpoint).set(counts["medium"])
        g_low.labels(endpoint).set(counts["low"])
        g_unk.labels(endpoint).set(counts["unknown"])

    except Exception as e:
        print("error:", e)

    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

@app.route("/vulnix.json")
def vulnix_json():
    try:
        with open("/var/lib/vulnix/vulnix.json") as f:
            return Response(f.read(), mimetype="application/json")
    except FileNotFoundError:
        return Response("{}", mimetype="application/json")

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(${toString config.services.vulnix-exporter.port}))
'';

  };

in {
  options.services.vulnix-exporter = {
    enable = lib.mkEnableOption "Enable vulnix monitoring exporter";

    port = lib.mkOption {
      type = lib.types.int;
      default = 9109;
      description = "Port on which the Vulnix Prometheus exporter listens";
    };

    interval = lib.mkOption {
      type = lib.types.str;
      default = "monthly";
      description = "Calendar interval for vulnix JSON refresh";
    };
  };

  config = lib.mkIf config.services.vulnix-exporter.enable {

    environment.systemPackages = [
      pkgs.vulnix
      pkgs.osv-scanner
      pythonEnv
    ];

    # 1. Vulnix JSON generator
    systemd.services.vulnix-json = {
      description = "Generate vulnix JSON";
      serviceConfig = {
        Type = "oneshot";
        StateDirectory = "vulnix";
        ExecStart = "${pkgs.writeShellScript "vulnix-json" ''
          set -eu
          tmp="$(${pkgs.coreutils}/bin/mktemp /var/lib/vulnix/.vulnix.XXXXXX)"
          trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
          set +e
          ${pkgs.vulnix}/bin/vulnix --system --json > "$tmp"
          rc=$?
          set -e
          if [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ]; then
            if [ ! -s "$tmp" ]; then
              echo "vulnix produced no output" >&2
              exit 1
            fi
            ${pkgs.coreutils}/bin/mv "$tmp" /var/lib/vulnix/vulnix.json
            ${pkgs.coreutils}/bin/chmod 0644 /var/lib/vulnix/vulnix.json
            trap - EXIT
          else
            echo "vulnix failed with exit code $rc" >&2
            exit 1
          fi
        ''}";
      };
    };

    systemd.timers.vulnix-json = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = config.services.vulnix-exporter.interval;
        Persistent = true;
      };
    };

    # 2. Exporter service
    systemd.services.vulnix-exporter = {
      description = "Vulnix Exporter (JSON + Prometheus)";
      after = [ "network.target" "vulnix-json.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        ExecStart = "${pythonEnv}/bin/python3 ${vulnixExporter}/bin/vulnix-exporter.py";
        Restart = "always";
        RestartSec = 5;
      };
    };
  };
}

