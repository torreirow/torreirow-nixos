{ lib, ... }:

let
  # Was hyprlang `bezier = naam,x1,y1,x2,y2`.
  curves = {
    easeOutQuint = [ 0.23 1 0.32 1 ];
    easeInOutCubic = [ 0.65 0.05 0.36 1 ];
    linear = [ 0 0 1 1 ];
    almostLinear = [ 0.5 0.5 0.75 1.0 ];
    quick = [ 0.15 0 0.1 1 ];
  };

  # Was hyprlang `animation = leaf, aan, snelheid, curve[, stijl]`.
  anim = leaf: speed: bezier: style:
    { inherit leaf speed bezier; enabled = true; } // lib.optionalAttrs (style != null) { inherit style; };
in
{
  wayland.windowManager.hyprland.settings = {
    config = {
      general = {
        gaps_in = 5;
        gaps_out = 10;
        border_size = 2;
        col = {
          active_border = "rgba(83a598aa)";
          inactive_border = "rgba(fe8019aa)";
        };
        resize_on_border = false;
        allow_tearing = false;
        layout = "dwindle";
      };

      decoration = {
        rounding = 4;
        shadow.enabled = false;
        blur = {
          enabled = true;
          size = 5;
          passes = 2;
          vibrancy = 0.1696;
        };
      };

      animations.enabled = true;

      dwindle = {
        preserve_split = true;
        force_split = 2;
      };

      master.new_status = "master";

      group = {
        groupbar = {
          enabled = true;
          font_size = 12;
          height = 20;
        };
      };
    };

    curve = lib.mapAttrsToList (name: p: {
      _args = [
        name
        {
          type = "bezier";
          points = [
            [ (builtins.elemAt p 0) (builtins.elemAt p 1) ]
            [ (builtins.elemAt p 2) (builtins.elemAt p 3) ]
          ];
        }
      ];
    }) curves;

    animation = [
      (anim "global" 10 "default" null)
      (anim "border" 5.39 "easeOutQuint" null)
      (anim "windows" 4.79 "easeOutQuint" null)
      (anim "windowsIn" 4.1 "easeOutQuint" "popin 87%")
      (anim "windowsOut" 1.49 "linear" "popin 87%")
      (anim "fadeIn" 1.73 "almostLinear" null)
      (anim "fadeOut" 1.46 "almostLinear" null)
      (anim "fade" 3.03 "quick" null)
      (anim "layers" 3.81 "easeOutQuint" null)
      (anim "layersIn" 4 "easeOutQuint" "fade")
      (anim "layersOut" 1.5 "linear" "fade")
      (anim "fadeLayersIn" 1.79 "almostLinear" null)
      (anim "fadeLayersOut" 1.39 "almostLinear" null)
      # Workspace-wissel zonder animatie (was: workspaces, 0, 0, ease).
      { leaf = "workspaces"; enabled = false; }
    ];
  };
}
