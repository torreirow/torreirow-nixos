# Monitor-regel van het laptopscherm. Eén bron voor de Hyprland-config (default.nix), het
# schermstand-menu (bindings.nix) en het vangnet in de workspace-binder (wayle.nix).
# Vorm: velden van hl.monitor (Hyprland ≥ 0.57); position default "auto" (zie lib.nix).
{
  output = "eDP-1";
  mode = "preferred";
  scale = 1.25;
}
