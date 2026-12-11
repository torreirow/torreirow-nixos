# Home-manager module: `rebuild-remote <malandro|mpenzi> [actie]` -- bouwt op
# lobos en activeert op de doelhost via --target-host. Test eerst de eigen
# substituters en laat onbereikbare weg; kopieert voor malandro ook de .drv's
# zodat vulnix werkt. Zie het script voor details.
{ pkgs, ... }:

{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "rebuild-remote";
      # nix en nixos-rebuild komen bewust uit het systeem-PATH (zelfde versie als de daemon).
      runtimeInputs = [ pkgs.curl pkgs.openssh pkgs.util-linux pkgs.coreutils ];
      text = builtins.readFile ./rebuild-remote.sh;
    })
  ];
}
