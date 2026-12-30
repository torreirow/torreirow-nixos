{ config, lib, pkgs, ... }:

# GNOME Desktop + Wayland configuratie voor GNOME 49+
# Bevat fixes voor Qt en Electron apps die geen venster tonen op Wayland

let
  # Schaduwt de `hyprland.desktop` van het Hyprland-pakket (start-hyprland, GEEN uwsm) voor de greeter:
  # zonder uwsm start xdg-desktop-autostart.target niet (geen nm-applet/blueman in de tray).
  # Ook `gnome.desktop` (GNOME staat nog aan, maar hoort niet in de greeter): alleen Hyprland via uwsm.
  # Staat vooraan in XDG_DATA_DIRS van de greeter; Hidden/NoDisplay laat de sessie wegvallen (ReGreet:
  # eerste map wint, verborgen naam wordt overgeslagen, src/sysutil.rs). Zie openspec change
  # lobos-login-greeter (D2).
  # Ook X11-sessies (`xsessions/`): ReGreet ziet via de geërfde XDG_DATA_DIRS (pam_env) ook
  # /run/current-system/sw/share/xsessions, met awesome.desktop.
  hiddenSession = path: pkgs.writeTextDir "share/${path}.desktop" ''
    [Desktop Entry]
    Name=${baseNameOf path}
    Comment=Verborgen in de greeter (alleen Hyprland via uwsm)
    Exec=false
    Type=Application
    Hidden=true
    NoDisplay=true
  '';
  greeterSessions = pkgs.symlinkJoin {
    name = "greeter-sessions";
    paths = map hiddenSession [ "wayland-sessions/hyprland" "wayland-sessions/gnome" "xsessions/awesome" ];
  };
  # Draait binnen cage: met een extern scherm erbij eDP-1 uitzetten, zodat ReGreet niet over
  # twee schermen spant. Mislukt wlr-randr, dan start ReGreet gewoon (liever lelijk dan geen login).
  regreetOneScreen = pkgs.writeShellScript "regreet-one-screen" ''
    outputs=$(${lib.getExe pkgs.wlr-randr} --json 2>/dev/null \
      | ${lib.getExe pkgs.jq} -r '.[] | select(.enabled) | .name' 2>/dev/null || true)
    if [ "$(printf '%s\n' "$outputs" | ${pkgs.gnugrep}/bin/grep -c .)" -gt 1 ] \
        && printf '%s\n' "$outputs" | ${pkgs.gnugrep}/bin/grep -qx eDP-1; then
      ${lib.getExe pkgs.wlr-randr} --output eDP-1 --off || true
    fi
    exec ${lib.getExe config.services.displayManager.regreet.package}
  '';
in
{
  # ===== GNOME Desktop Environment =====
  services.xserver.enable = true;
  services.desktopManager.gnome.enable = true;
  # ===== Login: ReGreet (grafisch) via greetd =====
  # Zie docs/login-greeter.md en openspec change lobos-login-greeter (D2/D3).
  services.displayManager.regreet = {
    enable = true;
    # cage spant (-m extend) één canvas over alle schermen, waardoor ReGreet midden op de naad
    # tussen laptop en extern scherm valt. `-m last` toonde wel alleen het externe scherm, maar
    # ReGreet reageerde dan niet meer op muis/toetsenbord. Daarom extend houden en eDP-1 in
    # regreet-session via wlr-randr uitzetten zodra er een extern scherm is (zie hieronder).
    cageArgs = [ "-s" "-d" ];
    theme.name = "Adwaita";  # GTK4/libadwaita; donker via application_prefer_dark_theme
    iconTheme = { package = pkgs.papirus-icon-theme; name = "Papirus-Dark"; };
    cursorTheme = { package = pkgs.adwaita-icon-theme; name = "Adwaita"; };
    settings = {
      GTK.application_prefer_dark_theme = true;
      background = { path = "/var/lib/regreet/background.jpg"; fit = "Cover"; };
      appearance.greeting_msg = "Welkom op lobos";
    };
  };
  # Zelfde achtergrond als hyprpaper. Staat in ~ (onleesbaar voor de greeter-user en buiten de
  # flake), dus bij het opstarten kopiëren naar de state-map van ReGreet.
  systemd.tmpfiles.settings."11-regreet-background"."/var/lib/regreet/background.jpg".C = {
    argument = "/home/wtoorren/Pictures/_backgrounds/bg-christ-splash.jpg";
    mode = "0644";
  };

  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        # greeterSessions vooraan: verbergt hyprland.desktop (zonder uwsm), zodat alleen
        # "Hyprland (uwsm-managed)" overblijft. Overschrijft de mkDefault-command van displayManager.regreet.
        command = "${pkgs.writeShellScript "regreet-session" ''
          # ReGreet 0.5 decodeert een statische achtergrond via glycin (loaders + MIME-db +
          # bwrap). Zonder deze drie valt het terug op de GStreamer-videopad: 100% CPU,
          # fd-lek op background.jpg en na ~15 s een bevroren login (nixpkgs #557002).
          export XDG_DATA_DIRS="${greeterSessions}/share:${pkgs.glycin-loaders}/share:${pkgs.shared-mime-info}/share:${config.services.displayManager.sessionData.desktops}/share''${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
          export PATH="${pkgs.bubblewrap}/bin:$PATH"
          exec ${pkgs.dbus}/bin/dbus-run-session ${lib.getExe pkgs.cage} ${lib.escapeShellArgs config.services.displayManager.regreet.cageArgs} -- ${regreetOneScreen}
        ''}";
        user = "greeter";
      };
    };
  };
  # De greeter-user (uid 989) kreeg via de globale user-sockets ook pipewire + wireplumber. Na het
  # inloggen bleef de dbus-daemon van dbus-run-session als wees in de greeter-sessie hangen,
  # waardoor user@989 (met wireplumber) de hele dag naast de eigen wireplumber bleef draaien en
  # om ALSA/bluez/camera vocht ("File exists", "Already Exists"). Zie docs/login-greeter.md.
  # 1. Geen audiostack voor systeemgebruikers (uid < 1000); extra Condition naast !root.
  systemd.user.sockets = lib.genAttrs [ "pipewire" "pipewire-pulse" ]
    (_: { unitConfig.ConditionUser = "!@system"; });
  systemd.user.services = lib.genAttrs [ "pipewire" "pipewire-pulse" "wireplumber" ]
    (_: { unitConfig.ConditionUser = "!@system"; });
  # 2. Restprocessen van de greeter opruimen als zijn sessie sluit; alleen voor `greeter`,
  #    processen van andere gebruikers (tmux e.d.) blijven staan.
  services.logind.settings.Login = {
    KillUserProcesses = true;
    KillOnlyUsers = [ "greeter" ];
  };
  services.gnome.gnome-settings-daemon.enable = true;
  services.gnome.gnome-keyring.enable = true;  # Voor VPN/WiFi secrets (NetworkManager)
  programs.xwayland.enable = true;

  # ===== Mutter/Wayland Settings =====
  # Experimental features voor betere Wayland/XWayland compatibility
  services.desktopManager.gnome.extraGSettingsOverrides = ''
    [org/gnome/mutter]
    experimental-features=['scale-monitor-framebuffer']
    center-new-windows=true
  '';

  # ===== Wayland Environment Variables =====
  environment.sessionVariables = {
    # Force Qt apps to use native Wayland (fixes invisible windows op GNOME 49+)
    # Werkt voor: Strawberry, mscore/MuseScore, etc.
    QT_QPA_PLATFORM = "wayland";
  };

  environment.variables = {
    # Electron apps (Bitwarden, VSCode, Signal, etc.) Wayland fix voor GNOME 49+
    ELECTRON_OZONE_PLATFORM_HINT = "wayland";
  };

  # ===== XDG Portals =====
  # Voor Wayland screen sharing, file dialogs, etc.
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gnome
      xdg-desktop-portal-gtk
    ];
  };

  # ===== GNOME Packages =====
  environment.gnome.excludePackages = (with pkgs; [
    loupe
    gnome-tour
  ]) ++ (with pkgs.gnome; [
    # gnome-characters
    # gnome-contacts
  ]);

  environment.systemPackages = with pkgs; [
    # GNOME Extensions
    gnomeExtensions.argos
    gnomeExtensions.appindicator
    gnomeExtensions.astra-monitor
    gnomeExtensions.caffeine
    gnomeExtensions.dock-from-dash
    gnomeExtensions.date-menu-formatter
    gnomeExtensions.gsconnect
    gnomeExtensions.night-light-slider-updated
    gnomeExtensions.unite
    gnomeExtensions.dash-to-panel
    gnomeExtensions.vitals
    gnomeExtensions.focus-changer
    gnomeExtensions.launcher
    gnomeExtensions.media-controls
    gnomeExtensions.search-light
    gnomeExtensions.useless-gaps
    gnomeExtensions.window-on-top
    # Clipboard: clipboard-history@alexsaveau.dev is handmatig geïnstalleerd en werkt goed

    # GNOME tools
    dconf
    gpaste        # Clipboard manager daemon (D-Bus activatie)
    wl-clipboard  # Wayland clipboard tools voor screenshot-to-file script
    networkmanagerapplet  # GUI voor VPN wachtwoord dialogen
    libsecret  # Voor secret-tool (GNOME Keyring beheer)
  ];

  programs.dconf.enable = true;

  # Installeer gnome-shell systemd user units in /etc/systemd/user/
  # Vereist voor GNOME 49+: org.gnome.Shell@wayland.service moet aanwezig zijn
  systemd.packages = [ pkgs.gnome-shell ];

  # Drop-in voor gnome-session@gnome.target: voeg org.gnome.Shell.target toe als Want
  # Zonder dit start gnome-session gnome-shell direct (oud gedrag) in plaats van via systemd.
  # Via systemd als unit: gnome-shell kan zichzelf vinden → XWayland initialiseert correct.
  # overrideStrategy="asDropin" is vereist voor template instances (@gnome).
  systemd.user.targets."gnome-session@gnome" = {
    overrideStrategy = "asDropin";
    unitConfig = {
      Wants = "org.gnome.Shell.target";
    };
  };

  # GPaste-daemon (X11-klembordbeheer) wordt hier BEWUST NIET als user-service gestart.
  # Onder Hyprland draait de daemon via XWayland en kaapt de X11 CLIPBOARD-selectie; XWayland
  # bridget die naar Wayland, waardoor kopiëren in Wayland-apps stukgaat (alacritty Ctrl+Shift+C,
  # tmux-yank/wl-copy plakken niets meer). Klembordbeheer loopt op deze host via cliphist
  # (zie home/hyprland/bindings.nix: CTRL+SUPER+C). Een eerdere poging om de daemon met
  # GDK_BACKEND=x11 tóch te laten draaien liet 'm wél starten, maar brak juist het klembord.
  # Onder een echte GNOME-sessie kan GPaste desgewenst via de gnome-shell-extensie/D-Bus
  # geactiveerd worden; daar is deze systemd-service niet voor nodig.
}
