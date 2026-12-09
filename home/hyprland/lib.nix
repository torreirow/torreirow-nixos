# Helpers voor de Hyprland Lua-config (Hyprland ≥ 0.57, HM configType = "lua").
# HM rendert settings.<naam> als hl.<naam>(…); dispatchers zijn Lua-functieaanroepen en moeten daarom
# als rauwe Lua (mkLuaInline) mee. Zie openspec/changes/hyprland-lua-config/design.md voor de mapping
# hyprlang → Lua.
{ lib }:

let
  lua = lib.generators.mkLuaInline;
  # Lua-stringliteral (correct ge-escaped).
  str = lib.generators.toLua { multiline = false; };

  # Hyprland negeert onbekende bind-opties stil (--verify-config ziet ze niet), dus hier een vaste set.
  bindOptions = [ "locked" "repeating" "mouse" ];
in
rec {
  inherit lua str;

  # Dispatcher die een shell-commando uitvoert.
  exec = cmd: "hl.dsp.exec_cmd(${str cmd})";

  # Eén hl.bind-aanroep: toetsen ("SUPER + SHIFT + Q"), dispatcher (Lua-expressie als string),
  # optioneel opties { locked; repeating; mouse; }.
  bind = keys: dsp: { _args = [ keys (lua dsp) ]; };
  bindOpts =
    keys: dsp: opts:
    let
      unknown = lib.subtractLists bindOptions (lib.attrNames opts);
    in
    assert lib.assertMsg (unknown == [ ])
      "home/hyprland/lib.nix: onbekende bind-optie(s) ${toString unknown} (toegestaan: ${toString bindOptions})";
    { _args = [ keys (lua dsp) opts ]; };

  # hyprlang bindel / bindl / bindm.
  bindel = keys: dsp: bindOpts keys dsp { locked = true; repeating = true; };
  bindl = keys: dsp: bindOpts keys dsp { locked = true; };
  bindm = keys: dsp: bindOpts keys dsp { mouse = true; };

  # Monitor-data ({ output; mode; position ? "auto"; scale; }) → hl.monitor-tabel.
  monitor = m: { position = "auto"; } // m;

  # Dezelfde monitor als Lua-expressie, voor `hyprctl eval` in scripts.
  monitorEval = m: "hl.monitor(${str (monitor m)})";
}
