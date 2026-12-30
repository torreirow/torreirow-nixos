# Podcast opnemen met twee USB-microfoons, elk op een eigen spoor (mpenzi, 2x NZXT Capsule).
#
#   toorren.podcast = { enable = true; mic1Path = "pci-..."; mic2Path = "pci-..."; };
#
# - Vaste namen per USB-poort (udev ID_PATH): beide Capsules hebben hetzelfde serienummer, dus
#   alleen de poort onderscheidt ze. Bron "Podcast mic 1"/"2", node.name podcast-mic-1/-2.
# - Route B: virtuele stereobron "Podcast (2 mics)" (links mic 1, rechts mic 2), in Audacity
#   te kiezen als ALSA-apparaat `podcast`.
# - Route A: `podrec start|stop` (ook in het menu) schrijft mic1.flac en mic2.flac.
#
# Zie docs/podcast-mpenzi.md, OpenSpec podcast-recording.
{ config, lib, pkgs, ... }:

let
  cfg = config.toorren.podcast;
  podrec = pkgs.callPackage ./package.nix { };
  podcastProfiel = pkgs.writeShellApplication {
    name = "podcast-profiel";
    runtimeInputs = [ pkgs.systemd pkgs.libnotify ];
    text = builtins.readFile ./podcast-profiel.sh;
  };
  pythonWithDb = pkgs.python3.withPackages (ps: [ ps.dbus-next ]);
  podcastIndicator = pkgs.writeShellApplication {
    name = "podcast-profiel-indicator";
    runtimeInputs = [ pkgs.systemd ];
    text = ''
      export PODCAST_PROFIEL=${podcastProfiel}/bin/podcast-profiel
      exec ${pythonWithDb}/bin/python3 ${./podcast-profiel-indicator.py} "$@"
    '';
  };
  profielItem = action: label: icon: pkgs.makeDesktopItem {
    name = "podcast-profiel-${action}";
    desktopName = label;
    exec = "${podcastProfiel}/bin/podcast-profiel ${action}";
    inherit icon;
    categories = [ "AudioVideo" "Audio" ];
  };
  mics = [
    { n = "1"; path = cfg.mic1Path; channel = "FL"; }
    { n = "2"; path = cfg.mic2Path; channel = "FR"; }
  ];
in
{
  options.toorren.podcast = {
    enable = lib.mkEnableOption "podcastopname met twee USB-microfoons";

    mic1Path = lib.mkOption {
      type = lib.types.str;
      example = "pci-0000:04:00.3-usb-0:2:1.0";
      description = "udev ID_PATH van de USB-poort voor Podcast mic 1 (linkerkanaal).";
    };

    mic2Path = lib.mkOption {
      type = lib.types.str;
      example = "pci-0000:04:00.4-usb-0:2:1.0";
      description = "udev ID_PATH van de USB-poort voor Podcast mic 2 (rechterkanaal).";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = config.services.pipewire.enable && config.services.pipewire.alsa.enable;
      message = "toorren.podcast vraagt services.pipewire met alsa.enable.";
    }];

    # Twee stappen: het apparaat krijgt een vaste device.name, waar WirePlumber de nodenaam
    # (alsa_input.podcast-mic-N.<profiel>) van afleidt; die node krijgt daarna de korte naam.
    services.pipewire.wireplumber.extraConfig."60-podcast" = {
      "monitor.alsa.rules" = lib.concatMap (m: [
        {
          matches = [{ "device.bus-path" = m.path; }];
          actions.update-props = {
            "device.name" = "alsa_card.podcast-mic-${m.n}";
            "device.description" = "Podcast mic ${m.n}";
          };
        }
        {
          matches = [{ "node.name" = "~alsa_input\\.podcast-mic-${m.n}\\..*"; }];
          actions.update-props = {
            "node.name" = "podcast-mic-${m.n}";
            "node.description" = "Podcast mic ${m.n}";
            "node.nick" = "Podcast mic ${m.n}";
            # Nooit vanzelf de standaardmicrofoon (Zoom/Jitsi blijven op de laptop-mic).
            "priority.session" = 100;
          };
        }
        {
          # De koptelefoonuitgang van de Capsule: nooit vanzelf de standaard-uitvoer, anders
          # verdwijnt al het laptopgeluid naar de microfoon.
          matches = [{ "node.name" = "~alsa_output\\.podcast-mic-${m.n}\\..*"; }];
          actions.update-props = {
            "node.description" = "Podcast mic ${m.n} koptelefoon";
            "priority.session" = 100;
          };
        }
      ]) mics;
    };

    # Route B. De streams hangen aan de gewone mic-nodes, dus hun Plasma-schuif regelt het volume.
    services.pipewire.extraConfig.pipewire."60-podcast" = {
      "context.modules" = [{
        name = "libpipewire-module-combine-stream";
        args = {
          "combine.mode" = "source";
          "node.name" = "podcast-2mics";
          "node.description" = "Podcast (2 mics)";
          "combine.latency-compensate" = false;
          "combine.props"."audio.position" = [ "FL" "FR" ];
          "stream.props" = { };
          "stream.rules" = map (m: {
            matches = [{ "media.class" = "Audio/Source"; "node.name" = "podcast-mic-${m.n}"; }];
            actions.create-stream = {
              "audio.position" = [ "MONO" ];
              "combine.audio.position" = [ m.channel ];
            };
          }) mics;
        };
      }];
    };

    # Audacity (PortAudio/ALSA) ziet PipeWire-nodes niet los; dit benoemde apparaat wel.
    environment.etc."alsa/conf.d/60-podcast.conf".text = ''
      pcm.podcast {
        type pipewire
        capture_node "podcast-2mics"
        hint {
          show on
          description "Podcast (2 mics)"
        }
      }
    '';

    # Profiel "podcast": zolang dit aanstaat blijven scherm en slaapstand aan. Standaard staat
    # het uit en gelden de gewone Plasma-energie-instellingen. Zie docs/podcast-mpenzi.md.
    systemd.user.services.podcast-profiel = {
      description = "Podcastprofiel: scherm en slaapstand geblokkeerd";
      serviceConfig = {
        ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=idle:sleep:handle-lid-switch --who=podcast-profiel --why=Podcastopname ${pkgs.kdePackages.kde-cli-tools}/bin/kde-inhibit --power --screenSaver ${pkgs.coreutils}/bin/sleep infinity";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };

    # Indicator in de systeembalk: altijd zichtbaar (microfoon = uit, rood opnamepunt = aan).
    systemd.user.services.podcast-profiel-indicator = {
      description = "Podcastprofiel-indicator in de systeembalk";
      partOf = [ "graphical-session.target" ];
      after = [ "plasma-core.target" ];
      wantedBy = [ "plasma-workspace.target" ];
      serviceConfig = {
        ExecStart = "${podcastIndicator}/bin/podcast-profiel-indicator";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };

    environment.systemPackages = [
      podrec
      podcastProfiel
      podcastIndicator
      (profielItem "aan" "Podcastprofiel aan" "media-playback-start")
      (profielItem "uit" "Podcastprofiel uit" "media-playback-stop")
    ];
  };
}
