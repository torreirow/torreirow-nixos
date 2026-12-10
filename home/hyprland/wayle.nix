{ pkgs, lib, config, ... }:

let
  h = import ./lib.nix { inherit lib; };
  hypr-lua = "${import ./hypr-lua.nix { inherit pkgs; }}/bin/hypr-lua";
  laptopMonitor = import ./laptop-monitor.nix;

  planify-badge = pkgs.writeShellScript "planify-badge" ''
    db="$HOME/.local/share/io.github.alainm23.planify/database.db"
    count=$(${pkgs.sqlite}/bin/sqlite3 "$db" \
      "SELECT COUNT(*) FROM Items JOIN Projects ON Items.project_id = Projects.id \
       WHERE Items.checked=0 AND Items.is_deleted=0 \
       AND Projects.name='TN-ToDO' AND Projects.is_deleted=0;" 2>/dev/null)
    printf '{"text":"%s"}' "''${count:-0}"
  '';

  monitor-router = pkgs.writeShellScript "wayle-monitor-router" ''
    set_monitor() {
      local monitor
      monitor=$(${pkgs.hyprland}/bin/hyprctl monitors -j 2>/dev/null \
        | ${pkgs.jq}/bin/jq -r '[.[] | select(.name != "eDP-1")] | first | .name // "primary"')
      ${pkgs.wayle}/bin/wayle config set modules.notifications.popup-monitor "$monitor"
      ${pkgs.wayle}/bin/wayle config set osd.monitor "$monitor"
    }

    set_monitor

    SOCKET="/run/user/$UID/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
    ${pkgs.socat}/bin/socat -u "UNIX-CONNECT:$SOCKET" - | while IFS= read -r event; do
      case "$event" in
        monitoraddedv2*|monitorremoved*)
          set_monitor
          ;;
      esac
    done
  '';

  workspace-binder = pkgs.writeShellScript "hyprland-workspace-binder" ''
    bind_workspaces() {
      local monitors extern laptop_active
      monitors=$(${pkgs.hyprland}/bin/hyprctl monitors -j 2>/dev/null)
      # Gemirrorde outputs (schermstand Klonen) tellen niet als apart extern scherm.
      extern=$(echo "$monitors" \
        | ${pkgs.jq}/bin/jq -r '[.[] | select(.name != "eDP-1" and .mirrorOf == "none")] | first | .name // empty')
      laptop_active=$(echo "$monitors" | ${pkgs.jq}/bin/jq -r 'any(.[]; .name == "eDP-1")')

      # Alleen binden als beide schermen actief zijn. Staat er maar één aan (alleen extern / alleen
      # laptop), dan zet Hyprland alle workspaces zelf op dat ene scherm.
      if [ -n "$extern" ] && [ "$laptop_active" = true ]; then
        for ws in 1 4 6 8 10; do
          ${hypr-lua} eval "hl.workspace_rule({ workspace = \"$ws\", monitor = \"$extern\" })"
          ${hypr-lua} dispatch "hl.dsp.workspace.move({ workspace = \"$ws\", monitor = \"$extern\" })"
        done
        for ws in 3 5 7 9; do
          ${hypr-lua} eval "hl.workspace_rule({ workspace = \"$ws\", monitor = \"eDP-1\" })"
          ${hypr-lua} dispatch "hl.dsp.workspace.move({ workspace = \"$ws\", monitor = \"eDP-1\" })"
        done
      fi
    }

    # Vangnet voor schermstand "Alleen extern": verdwijnt het externe scherm terwijl eDP-1 uit staat,
    # dan is er geen bruikbaar scherm meer (zwart laptopscherm, menu onbereikbaar). Zet eDP-1 dan aan.
    restore_laptop() {
      local real_active
      real_active=$(${pkgs.hyprland}/bin/hyprctl monitors -j 2>/dev/null \
        | ${pkgs.jq}/bin/jq -r '[.[] | select(.name | test("^(HEADLESS|FALLBACK)") | not)] | length')
      if [ "''${real_active:-0}" = 0 ]; then
        ${hypr-lua} eval '${h.monitorEval laptopMonitor}'
      fi
    }

    bind_workspaces

    SOCKET="/run/user/$UID/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
    ${pkgs.socat}/bin/socat -u "UNIX-CONNECT:$SOCKET" - | while IFS= read -r event; do
      case "$event" in
        monitorremoved*)
          sleep 1
          restore_laptop
          bind_workspaces
          ;;
        monitoraddedv2*)
          sleep 1
          bind_workspaces
          ;;
      esac
    done
  '';
in

{
  # awww: wayle's wallpaper-engine gebruikt awww zodra die in PATH staat (docs/wallpaper-rotatie.md).
  home.packages = [ pkgs.wayle pkgs.awww ];

  # Eigen unit, vóór wayle gestart. Liet je wayle de daemon zelf starten, dan paste wayle
  # het eerste plaatje toe voordat de daemon klaar was (wayle-wallpaper 0.1.3 wacht daar niet) →
  # zwart scherm tot de volgende wissel; en de daemon ging bij elke wayle-restart mee.
  systemd.user.services.awww-daemon = {
    Unit = {
      Description = "awww wallpaper-daemon (aangestuurd door wayle)";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.awww}/bin/awww-daemon";
      # Pas "gestart" (en dus wayle pas starten, via After=) als de socket antwoordt; max ~5 s.
      ExecStartPost = "${pkgs.writeShellScript "awww-wait-ready" ''
        for _ in $(${pkgs.coreutils}/bin/seq 50); do
          ${pkgs.awww}/bin/awww query >/dev/null 2>&1 && exit 0
          ${pkgs.coreutils}/bin/sleep 0.1
        done
        echo "awww-daemon niet klaar na 5 s" >&2
      ''}";
      Restart = "on-failure";
      RestartSec = 1;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.wayle = {
    Unit = {
      Description = "Wayle shell";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "awww-daemon.service" ];
      Wants = [ "awww-daemon.service" ];
    };
    Service = {
      ExecStart = "${pkgs.wayle}/bin/wayle shell";
      Restart = "on-failure";
      RestartSec = 1;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.wayle-monitor-router = {
    Unit = {
      Description = "Route wayle notificatie-popups naar actief extern scherm";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "wayle.service" ];
    };
    Service = {
      ExecStart = "${monitor-router}";
      Restart = "on-failure";
      RestartSec = 3;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.hyprland-workspace-binder = {
    Unit = {
      Description = "Bind Hyprland workspaces dynamisch aan extern scherm";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${workspace-binder}";
      Restart = "on-failure";
      RestartSec = 3;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  xdg.configFile."wayle/config.toml".text = ''
    [bar]
    location = "top"
    scale = 0.8
    bg = "transparent"

    [styling.palette]
    bg = "#16161e"
    surface = "#1a1b26"
    elevated = "#292e42"
    fg = "#c0caf5"
    fg-muted = "#a9b1d6"
    primary = "#7aa2f7"
    red = "#f7768e"
    yellow = "#e0af68"
    green = "#9ece6a"
    blue = "#7dcfff"

    [[bar.layout]]
    monitor = "*"
    left = ["dashboard", "hyprland-workspaces", "window-title"]
    center = ["clock", "weather"]
    right = ["custom-clipboard", "custom-planify", "media", "bluetooth", "volume", "battery", "notifications", "systray"]

    [modules.dashboard]
    dropdown-lock-command = "loginctl lock-session"
    dropdown-reboot-command = "systemctl reboot"
    dropdown-poweroff-command = "systemctl poweroff"

    [modules.clock]
    format = " %Y-%m-%d  %H:%M"

    [modules.weather]
    units = "metric"

    [[modules.weather.locations]]
    location = "52.2983,5.6222"
    name = "Ermelo"

    [[modules.weather.locations]]
    location = "52.1561,5.3878"
    name = "Amersfoort"

    [[modules.weather.locations]]
    location = "38.8243,-9.1650"
    name = "Loures"

    [modules.media]
    icon-type = "default"
    label-max-length = 30

    [modules.volume]
    label-show = true

    [modules.battery]
    label-show = true

    [modules.notifications]
    popup-position = "top-right"

    [modules.hyprland-workspaces]
    monitor-specific = true
    show-special = false

    [modules.systray]
    icon-scale = 1.0

    [osd]
    monitor = "focussed"

    [modules.planify]
    project = "TN-ToDO"

    [[modules.custom]]
    id = "clipboard"
    interval-ms = 0
    mode = "poll"
    format = ""
    label-show = false
    icon-show = true
    icon-name = "edit-copy-symbolic"
    left-click = "dropdown:clipboard"

    [[modules.custom]]
    id = "planify"
    interval-ms = 60000
    mode = "poll"
    command = "${planify-badge}"
    format = "{{ text }}"
    label-show = true
    icon-show = true
    icon-name = "checkbox-checked-symbolic"
    left-click = "dropdown:planify"
    right-click = "uwsm app -- io.github.alainm23.planify"

    [wallpaper]
    engine-enabled = true
    transition-type = "simple"
    transition-duration = 0.7
    cycling-enabled = true
    cycling-directory = "${config.home.homeDirectory}/Pictures/_backgrounds/biblical"
    cycling-mode = "shuffle"
    cycling-interval-mins = 15
    cycling-same-image = false

  '';
}
