{ pkgs, lib, ... }:

let
  # Apps die stil (zonder focuswissel) op een vaste workspace openen. `class` is een ERE die
  # hoofdletterongevoelig matcht; `name` is wat de melding toont. Hieruit komen zowel de
  # windowrules als de notifier.
  silentApps = [
    { workspace = 2; class = "slack"; name = "Slack"; }
    { workspace = 3; class = "teams-for-linux"; name = "Teams"; }
    { workspace = 4; class = "firefox"; name = "Firefox"; }
    { workspace = 10; class = "signal"; name = "Signal"; }
    { workspace = 10; class = "com\\.rtosta\\.zapzap|zapzap"; name = "ZapZap"; }
  ];

  # Hyprland heeft geen exec-windowrule, dus luisteren we op de event-socket naar openwindow.
  # Melding alleen bij het eerste venster van die class, zodat popups/extra vensters niet spammen.
  silent-start-notifier = pkgs.writeShellScript "hyprland-silent-start-notifier" ''
    notify() {
      local ws="$1" class="$2" name="$3" count
      count=$(${pkgs.hyprland}/bin/hyprctl clients -j 2>/dev/null \
        | ${pkgs.jq}/bin/jq --arg c "$class" '[.[] | select(.class == $c)] | length')
      [ "''${count:-0}" -le 1 ] || return 0
      ${pkgs.libnotify}/bin/notify-send -a Hyprland -i window-new \
        "$name started" "Opened on workspace $ws" 2>/dev/null || true
    }

    SOCKET="/run/user/$UID/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
    ${pkgs.socat}/bin/socat -u "UNIX-CONNECT:$SOCKET" - | while IFS= read -r event; do
      case "$event" in
        openwindow\>\>*)
          IFS=, read -r _ ws class _ <<< "''${event#openwindow>>}"
    ${lib.concatMapStrings (a: ''
          [ "$ws" = ${toString a.workspace} ] && echo "$class" | ${pkgs.gnugrep}/bin/grep -Eiqx '${a.class}' && notify "$ws" "$class" '${a.name}'
    '') silentApps}
          ;;
      esac
    done
  '';
in

{
  systemd.user.services.hyprland-silent-start-notifier = {
    Unit = {
      Description = "Melding als een app stil op een andere workspace opent";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${silent-start-notifier}";
      Restart = "on-failure";
      RestartSec = 3;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  wayland.windowManager.hyprland.settings = {
    window_rule = [
      { match.class = ".*"; suppress_event = "maximize"; }

      { match.class = "^(chromium)$"; tile = true; }

      { match.class = "^(org.pulseaudio.pavucontrol|blueman|nwg-displays)$"; float = true; }
      { match.class = "^(steam)$"; float = true; }
      { match = { class = "^(vlc)$"; title = "^(Open Media)$"; }; float = true; }

      { match.class = ".*"; opacity = "1.0 1.0"; }
      { match = { class = "^(chromium|google-chrome)$"; title = ".*Youtube.*"; }; opacity = "1 1"; }
      { match.class = "^(chromium|google-chrome)$"; opacity = "1 0.97"; }
      { match.class = "^(zoom|vlc|com.obsproject.Studio)$"; opacity = "1 1"; }
      { match.class = "^(steam)$"; opacity = "1 1"; }

      {
        match = {
          class = "^$";
          title = "^$";
          xwayland = true;
          float = true;
          fullscreen = false;
          pin = false;
        };
        no_focus = true;
      }
    ]
    ++ map (a: {
      match.class = "(?i)^(${a.class})$";
      workspace = "${toString a.workspace} silent";
    }) silentApps
    ++ [
      { match.title = "(nmtui)"; float = true; size = "622 652"; stay_focused = true; }
    ];

    layer_rule = [
      { match.namespace = "walker"; blur = true; }
    ];
  };
}
