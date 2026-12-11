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

import glob
import json
import os
import socket
from flask import Flask, Response
from prometheus_client import generate_latest, CONTENT_TYPE_LATEST, Gauge

app = Flask(__name__)

VULNIX_DIR = "/var/lib/vulnix"

# Prometheus metrics, label endpoint = host van de scan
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

GAUGES = (g_pkgs, g_total, g_crit, g_high, g_med, g_low, g_unk)

def host_files():
    # Eén bestand per host: <host>.json (zie vulnix-json.service).
    for path in sorted(glob.glob(os.path.join(VULNIX_DIR, "*.json"))):
        yield os.path.splitext(os.path.basename(path))[0], path

@app.route("/metrics")
def metrics():
    # Leegmaken, zodat een host waarvan de scan verdwijnt ook uit de metrics gaat.
    for g in GAUGES:
        g.clear()
    for host, path in host_files():
        try:
            with open(path) as f:
                vulns = json.load(f)
        except Exception as e:
            print("error:", path, e)
            continue

        counts = {"critical": 0, "high": 0, "medium": 0, "low": 0, "unknown": 0}
        total = 0
        for v in vulns:
            scores = v.get("cvssv3_basescore") or {}
            for cve in v.get("affected_by") or []:
                total += 1
                counts[severity(scores.get(cve))] += 1

        g_pkgs.labels(host).set(len(vulns))
        g_total.labels(host).set(total)
        g_crit.labels(host).set(counts["critical"])
        g_high.labels(host).set(counts["high"])
        g_med.labels(host).set(counts["medium"])
        g_low.labels(host).set(counts["low"])
        g_unk.labels(host).set(counts["unknown"])

    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

@app.route("/vulnix.json")
@app.route("/vulnix/<host>.json")
def vulnix_json(host=None):
    host = host or socket.gethostname()
    if "/" in host or host.startswith("."):
        return Response("{}", status=400, mimetype="application/json")
    try:
        with open(os.path.join(VULNIX_DIR, host + ".json")) as f:
            return Response(f.read(), mimetype="application/json")
    except FileNotFoundError:
        return Response("{}", status=404, mimetype="application/json")

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(${toString config.services.vulnix-exporter.port}))
'';

  };

  gcrootDir = "/nix/var/nix/gcroots/vuln-radar";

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
      default = "daily";
      description = "Calendar interval for vulnix JSON refresh";
    };
  };

  config = lib.mkIf config.services.vulnix-exporter.enable {

    environment.systemPackages = [
      pkgs.vulnix
      pkgs.osv-scanner
      pythonEnv
    ];

    # 1. Vulnix JSON generator, één scan per host.
    #
    # De inventaris is de .drv-closure van elke host. rebuild-remote (lobos)
    # kopieert die bij elke deploy naar deze host en zet een GC-root in
    # ${gcrootDir}/<host>. Vulnix leest per root de .drv's en schrijft
    # /var/lib/vulnix/<host>.json. Heeft deze host zelf geen root, dan valt de
    # scan terug op --system (werkt alleen als de .drv's lokaal aanwezig zijn).
    systemd.tmpfiles.rules = [ "d ${gcrootDir} 0755 root root -" ];

    systemd.services.vulnix-json = {
      description = "Generate vulnix JSON per host";
      serviceConfig = {
        Type = "oneshot";
        StateDirectory = "vulnix";
        # ~4 min CPU en ~3 GB geheugen per eerste scan; mag niets anders storen.
        Nice = 19;
        IOSchedulingClass = "idle";
        ExecStart = "${pkgs.writeShellScript "vulnix-json" ''
          set -u
          state=/var/lib/vulnix
          self=${config.networking.hostName}
          failed=0
          seen_self=0

          # scan <host> <fataal 0|1> <vulnix-args...>
          scan() {
            local host="$1" fatal="$2"; shift 2
            local tmp rc
            tmp="$(${pkgs.coreutils}/bin/mktemp "$state/.vulnix.XXXXXX")"
            ${pkgs.vulnix}/bin/vulnix --json "$@" > "$tmp"
            rc=$?
            if { [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ]; } && [ -s "$tmp" ]; then
              ${pkgs.coreutils}/bin/chmod 0644 "$tmp"
              ${pkgs.coreutils}/bin/mv "$tmp" "$state/$host.json"
              echo "$host: ok"
            else
              ${pkgs.coreutils}/bin/rm -f "$tmp"
              echo "$host: vulnix faalde (exit $rc)" >&2
              [ "$fatal" -eq 1 ] && failed=1
            fi
          }

          for root in ${gcrootDir}/*; do
            [ -e "$root" ] || continue
            host="$(${pkgs.coreutils}/bin/basename "$root")"
            scan "$host" 1 "$(${pkgs.coreutils}/bin/readlink -f "$root")"
            [ "$host" = "$self" ] && seen_self=1
          done
          # Terugval zonder root: lukt alleen als de .drv's lokaal staan (na een
          # deploy vanaf lobos meestal niet). Geen fout, anders faalt een switch
          # waarin de timer toevallig afgaat.
          [ "$seen_self" -eq 1 ] || scan "$self" 0 --system

          # Oud formaat (één bestand voor alles) opruimen.
          ${pkgs.coreutils}/bin/rm -f "$state/vulnix.json"
          exit "$failed"
        ''}";
      };
    };

    systemd.timers.vulnix-json = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = config.services.vulnix-exporter.interval;
        Persistent = true;
        RandomizedDelaySec = "30m";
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

