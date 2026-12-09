# `hypr-lua dispatch '<lua>'` / `hypr-lua eval '<lua>'`: hyprctl voor Hyprland ≥ 0.57 (Lua-IPC), maar
# met een harde fout. hyprctl zelf geeft exit 0 ook als de Lua faalt; dan stond de fout eerder stil in
# /dev/null. Hier: alles behalve "ok" → melding op stderr + journal (tag hypr-lua) en exit 1.
{ pkgs }:

pkgs.writeShellApplication {
  name = "hypr-lua";
  runtimeInputs = [ pkgs.hyprland pkgs.util-linux ];
  text = ''
    out=$(hyprctl "$@" 2>&1) || true
    case "$out" in
      ok*) exit 0 ;;
    esac
    echo "hypr-lua: hyprctl $*: $out" >&2
    logger -t hypr-lua -- "hyprctl $*: $out" || true
    exit 1
  '';
}
