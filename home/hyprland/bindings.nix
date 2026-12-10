{ pkgs, lib, hyprquickframe-input, ... }:

let
  h = import ./lib.nix { inherit lib; };
  hypr-lua = import ./hypr-lua.nix { inherit pkgs; };

  terminal = "uwsm app -- alacritty";
  browser = "uwsm app -- firefox";

  laptopMonitor = import ./laptop-monitor.nix;

  externalMonitors = pkgs.writeText "hyprland-external-monitors.json"
    (builtins.toJSON (import ./external-monitors.nix));

  # Schermstand-menu (SUPER+SHIFT+P): uitgebreid / klonen / alleen extern / alleen laptop.
  # Runtime via `hyprctl eval 'hl.monitor({…})'` (Hyprland ≥ 0.57 kent geen `keyword` meer);
  # niet onthouden (reload = weer uitgebreid). Eerst het scherm áán dat
  # blijft, dan pas het andere uit, zodat er nooit een moment zonder actieve output is.
  display-mode = pkgs.writeShellApplication {
    name = "hyprland-display-mode";
    runtimeInputs = [ pkgs.hyprland hypr-lua pkgs.jq pkgs.fuzzel pkgs.libnotify pkgs.coreutils ];
    text = ''
      monitors_all=$(hyprctl monitors all -j)
      ext=$(echo "$monitors_all" \
        | jq -r '[.[] | select(.name != "eDP-1" and (.name | test("^(HEADLESS|FALLBACK)") | not))] | first | .name // empty')

      if [ -z "$ext" ]; then
        notify-send -t 3000 "Schermstand" "Geen extern scherm aangesloten"
        exit 0
      fi

      # Velden van hl.monitor voor het externe scherm: eigen mode/schaal als het een bekend scherm is
      # (EDID-beschrijving), anders preferred met schaal 1. Gelijk aan de regels in default.nix.
      # Zonder accolades, zodat "Klonen" er nog `mirror = …` achter kan zetten.
      desc=$(echo "$monitors_all" | jq -r --arg n "$ext" '.[] | select(.name == $n) | .description')
      ext_fields=$(jq -r --arg d "$desc" --arg n "$ext" \
        '(map(select(.desc == $d)) | .[0]) as $m
         | if $m then "output = \"\($n)\", mode = \"\($m.mode)\", position = \"auto\", scale = \($m.scale)"
           else "output = \"\($n)\", mode = \"preferred\", position = \"auto\", scale = 1" end' \
        ${externalMonitors})

      # Menu op elk actief, niet-gemirrord scherm. fuzzel neemt een lock per Wayland-sessie
      # ($XDG_RUNTIME_DIR/fuzzel-$WAYLAND_DISPLAY.lock); daarom krijgt elke instantie een eigen
      # runtime-dir met een symlink naar de echte socket. Eerste resultaat (keuze of Escape) wint.
      # Een nieuwe fuzzel pakt de toetsenbordfocus en de vorige sluit dan standaard af; daarom
      # --no-exit-on-keyboard-focus-loss, en het gefocuste scherm als laatste (krijgt het toetsenbord).
      # Onder $XDG_RUNTIME_DIR: kort pad (Unix-socketpad max 108 bytes) en alleen voor deze gebruiker.
      tmp=$(mktemp -d -p "$XDG_RUNTIME_DIR")
      trap 'rm -rf "$tmp"' EXIT
      pids=()
      for out in $(hyprctl monitors -j | jq -r '[.[] | select(.mirrorOf == "none")] | sort_by(.focused) | .[].name'); do
        mkdir "$tmp/$out"
        ln -s "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" "$tmp/$out/$WAYLAND_DISPLAY"
        printf '%s\n' "󰍹  Uitgebreid" "󰍺  Klonen" "󰶐  Alleen extern" "󰌢  Alleen laptop" \
          | XDG_RUNTIME_DIR="$tmp/$out" fuzzel --dmenu --no-exit-on-keyboard-focus-loss --output "$out" --prompt "Scherm ($ext): " \
            > "$tmp/$out/choice" 2>/dev/null &
        pids+=("$!")
      done
      wait -n "''${pids[@]}" || true
      kill "''${pids[@]}" 2>/dev/null || true
      wait 2>/dev/null || true
      choice=$(cat "$tmp"/*/choice 2>/dev/null | head -n1)

      case "$choice" in
        *Uitgebreid)
          hypr-lua eval '${h.monitorEval laptopMonitor}'
          hypr-lua eval "hl.monitor({ $ext_fields })"
          ;;
        *Klonen)
          hypr-lua eval '${h.monitorEval laptopMonitor}'
          hypr-lua eval "hl.monitor({ $ext_fields, mirror = \"eDP-1\" })"
          ;;
        *"Alleen extern")
          hypr-lua eval "hl.monitor({ $ext_fields })"
          hypr-lua eval 'hl.monitor({ output = "eDP-1", disabled = true })'
          ;;
        *"Alleen laptop")
          hypr-lua eval '${h.monitorEval laptopMonitor}'
          hypr-lua eval "hl.monitor({ output = \"$ext\", disabled = true })"
          ;;
        *) exit 0 ;;
      esac
    '';
  };

  smart-close = pkgs.writeShellScript "smart-close" ''
    class=$(${pkgs.hyprland}/bin/hyprctl activewindow -j | ${pkgs.jq}/bin/jq -r '.class // ""')
    case "$class" in
      Spotify|spotify)
        ${hypr-lua}/bin/hypr-lua dispatch "hl.dsp.window.move({ workspace = \"special:spotify\", follow = false, window = \"class:$class\" })"
        ;;
      *)
        ${hypr-lua}/bin/hypr-lua dispatch 'hl.dsp.window.close()'
        ;;
    esac
  '';

  hqf = hyprquickframe-input.packages.${pkgs.stdenv.hostPlatform.system}.default;

  font-scale = pkgs.writeShellScript "font-scale" ''
    current=$(${pkgs.glib}/bin/gsettings get org.gnome.desktop.interface text-scaling-factor)
    case "$1" in
      up)
        new=$(${pkgs.gawk}/bin/awk "BEGIN{x=$current+0.1; if(x>2.0) x=2.0; printf \"%.1f\", x}")
        ;;
      down)
        new=$(${pkgs.gawk}/bin/awk "BEGIN{x=$current-0.1; if(x<0.8) x=0.8; printf \"%.1f\", x}")
        ;;
      reset)
        new="1.0"
        ;;
      *)
        exit 1
        ;;
    esac
    ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface text-scaling-factor "$new"
    ${pkgs.libnotify}/bin/notify-send -t 1500 -h string:x-canonical-private-synchronous:font-scale "Tekstgrootte" "''${new}×"
  '';

  shortcuts-popup = pkgs.writeShellScript "shortcuts-popup" ''
    shortcuts=$(cat <<'SHORTCUTS'
    ─── Applicaties ──────────────────────────────────────────
    SUPER + Enter              Terminal
    SUPER + E                  Bestandsbeheer (Nautilus)
    SUPER + B                  Browser
    SUPER + SPACE              App launcher (walker)
    ─── Vensters ─────────────────────────────────────────────
    SUPER + Q / Backspace      Venster sluiten (Spotify: naar achtergrond)
    SUPER+SHIFT + Q            Spotify tonen/verbergen
    SUPER + V                  Zwevend venster aan/uit
    SUPER + F                  Volledig scherm
    SUPER + M                  Maximize
    SUPER + J                  Split richting wisselen
    SUPER + P                  Pseudo tiling
    SUPER + G                  Groep aan/uit
    SUPER + Tab                Volgend venster in groep
    SUPER+SHIFT + Tab          Vorig venster in groep
    ─── Focus ────────────────────────────────────────────────
    SUPER + ←/→/↑/↓            Focus verplaatsen
    SUPER+SHIFT + ←/→/↑/↓      Vensters wisselen
    ─── Workspaces ───────────────────────────────────────────
    SUPER + 1-0                Naar workspace 1-10
    SUPER + , / .              Vorige / volgende workspace
    SUPER+SHIFT + 1-0          Venster naar workspace
    SUPER + S                  Special workspace tonen
    SUPER+CTRL + S             Venster naar special workspace
    ─── Monitor ──────────────────────────────────────────────
    SUPER+ALT + ←/→            Venster naar andere monitor
    SUPER+SHIFT + P            Schermstand (uitgebreid/klonen/extern/laptop)
    ─── Venstergrootte ───────────────────────────────────────
    SUPER + - / =              100px smaller / breder
    SUPER+SHIFT + - / =        100px lager / hoger
    ─── Systeem ──────────────────────────────────────────────
    SUPER + L                  Scherm vergrendelen
    SUPER+SHIFT + L            Vergrendelen + slaapstand
    SUPER+SHIFT + Escape       Hyprland afsluiten
    ─── Screenshots ──────────────────────────────────────────
    SUPER+SHIFT + S            Screenshot → klembord (temp)
    SUPER+SHIFT + W            Screenshot venster
    SUPER+SHIFT + C            Screenshot → bestand + klembord
    SUPER + Print              Kleurpicker
    ─── Tekstgrootte ─────────────────────────────────────────
    SUPER+CTRL+SHIFT + =       Tekst groter (+0.1)
    SUPER+CTRL+SHIFT + -       Tekst kleiner (-0.1)
    SUPER+CTRL+SHIFT + 0       Tekst reset (1.0×)
    ─── Diversen ─────────────────────────────────────────────
    SUPER+SHIFT + K            Sneltoetsen (dit scherm)
    CTRL+SUPER + C             Klembord history (fuzzel picker)
    CTRL+SUPER + N             Netwerk (nmtui)
    ALT + Tab                  Vensterlijst (walker)
    SHORTCUTS
    )
    echo "$shortcuts" | rofi -dmenu -p "⌨  Sneltoetsen" \
      -theme-str 'window {width: 660px;} listview {lines: 32; scrollbar: false;}' \
      -no-custom
  '';
in

{
  wayland.windowManager.hyprland.settings.bind =
    let
      inherit (h) bind exec;
      dirs = { left = "left"; right = "right"; up = "up"; down = "down"; };
      # Super+1…9,0 → workspace 1…10
      wsKeys = map (n: { key = toString (lib.mod n 10); inherit n; }) (lib.range 1 10);
    in
    [
      # Losse Super niet doorgeven aan apps. Mono (Subtitle Edit) vertaalt Super_L naar Keys.None, en
      # dat matcht elke lege SE-sneltoets: met de waveform open splitste Super de geselecteerde regel.
      # Combinaties (SUPER+x) blijven werken; de modifier-stand houdt Hyprland zelf bij.
      (bind "SUPER + Super_L" (exec "true"))
      (bind "SUPER + Super_R" (exec "true"))

      (bind "SUPER + Return" (exec terminal))
      (bind "SUPER + E" (exec "uwsm app -- nautilus"))
      (bind "SUPER + B" (exec browser))

      (bind "SUPER + SPACE" (exec "uwsm app -- walker"))
      (bind "SUPER + Q" (exec "${smart-close}"))
      (bind "SUPER + Backspace" (exec "${smart-close}"))
      (bind "SUPER + SHIFT + Q" ''hl.dsp.workspace.toggle_special("spotify")'')

      (bind "SUPER + L" (exec "hyprlock"))
      (bind "SUPER + SHIFT + L" (exec "hyprlock & disown && systemctl suspend"))
      (bind "SUPER + SHIFT + ESCAPE" "hl.dsp.exit()")

      (bind "SUPER + J" ''hl.dsp.layout("togglesplit")'')
      (bind "SUPER + P" "hl.dsp.window.pseudo()")
      (bind "SUPER + SHIFT + P" (exec "${display-mode}/bin/hyprland-display-mode"))
      (bind "SUPER + V" ''hl.dsp.window.float({ action = "toggle" })'')
      (bind "SUPER + G" "hl.dsp.group.toggle()")
      (bind "SUPER + Tab" "hl.dsp.group.next()")
      (bind "SUPER + SHIFT + Tab" "hl.dsp.group.prev()")
      (bind "SUPER + F" "hl.dsp.window.fullscreen()")
      (bind "SUPER + M" ''hl.dsp.window.fullscreen({ mode = "maximized" })'')
    ]
    ++ lib.mapAttrsToList (key: d: bind "SUPER + ${key}" ''hl.dsp.focus({ direction = "${d}" })'') dirs
    ++ map (w: bind "SUPER + ${w.key}" "hl.dsp.focus({ workspace = ${toString w.n} })") wsKeys
    ++ [
      (bind "SUPER + comma" ''hl.dsp.focus({ workspace = "-1" })'')
      (bind "SUPER + period" ''hl.dsp.focus({ workspace = "+1" })'')
    ]
    ++ map (w: bind "SUPER + SHIFT + ${w.key}" "hl.dsp.window.move({ workspace = ${toString w.n} })") wsKeys
    ++ lib.mapAttrsToList (key: d: bind "SUPER + SHIFT + ${key}" ''hl.dsp.window.swap({ direction = "${d}" })'') dirs
    ++ [
      (bind "SUPER + ALT + right" ''hl.dsp.window.move({ monitor = "+1" })'')
      (bind "SUPER + ALT + left" ''hl.dsp.window.move({ monitor = "-1" })'')

      (bind "SUPER + minus" "hl.dsp.window.resize({ x = -100, y = 0, relative = true })")
      (bind "SUPER + equal" "hl.dsp.window.resize({ x = 100, y = 0, relative = true })")
      (bind "SUPER + SHIFT + minus" "hl.dsp.window.resize({ x = 0, y = -100, relative = true })")
      (bind "SUPER + SHIFT + equal" "hl.dsp.window.resize({ x = 0, y = 100, relative = true })")

      (bind "SUPER + mouse_down" ''hl.dsp.focus({ workspace = "e+1" })'')
      (bind "SUPER + mouse_up" ''hl.dsp.focus({ workspace = "e-1" })'')

      (bind "SUPER + S" ''hl.dsp.workspace.toggle_special("magic")'')
      (bind "SUPER + CTRL + S" ''hl.dsp.window.move({ workspace = "special:magic" })'')

      (bind "SUPER + SHIFT + S" (exec "env HQF_ACTION=temp ${hqf}/bin/hyprquickframe"))
      (bind "SUPER + SHIFT + W" (exec "env HQF_MODE=window ${hqf}/bin/hyprquickframe"))
      (bind "SUPER + SHIFT + C" (exec "${hqf}/bin/hyprquickframe"))

      (bind "SUPER + PRINT" (exec "hyprpicker -a"))

      (bind "CTRL + SUPER + C" (exec "cliphist list | fuzzel --dmenu | cliphist decode | wl-copy"))
      (bind "CTRL + SUPER + N" (exec "alacritty --title nmtui -e nmtui"))

      (bind "ALT + Tab" (exec "uwsm app -- walker -m windows"))

      (bind "SUPER + SHIFT + K" (exec "${shortcuts-popup}"))

      (bind "SUPER + CTRL + SHIFT + equal" (exec "${font-scale} up"))
      (bind "SUPER + CTRL + SHIFT + minus" (exec "${font-scale} down"))
      (bind "SUPER + CTRL + SHIFT + 0" (exec "${font-scale} reset"))

      # was bindm
      (h.bindm "SUPER + mouse:272" "hl.dsp.window.drag()")
      (h.bindm "SUPER + mouse:273" "hl.dsp.window.resize()")

      # was bindel (ook bij vergrendeld scherm, herhalend)
      (h.bindel "XF86AudioRaiseVolume" (exec "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"))
      (h.bindel "XF86AudioLowerVolume" (exec "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
      (h.bindel "XF86AudioMute" (exec "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
      (h.bindel "XF86AudioMicMute" (exec "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
      (h.bindel "XF86MonBrightnessUp" (exec "brightnessctl -e4 -n2 set 5%+"))
      (h.bindel "XF86MonBrightnessDown" (exec "brightnessctl -e4 -n2 set 5%-"))

      # was bindl (ook bij vergrendeld scherm)
      (h.bindl "XF86AudioNext" (exec "playerctl next"))
      (h.bindl "XF86AudioPause" (exec "playerctl play-pause"))
      (h.bindl "XF86AudioPlay" (exec "playerctl play-pause"))
      (h.bindl "XF86AudioPrev" (exec "playerctl previous"))
    ];
}
