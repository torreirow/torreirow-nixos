{config, unstable, lib, pkgs, pkgs-luca, pkgs-2511, agenix, ... }:

{
programs.ssh = {
  enableAskPassword = false;
  askPassword = null;
};

# Firefox op systeem-niveau met declaratieve extensie-policy.
# (De system-Firefox leest deze policy; home-manager's programs.firefox.policies
#  deed niets omdat home-manager's firefox daar disabled is.)
programs.firefox = {
  enable = true;
  policies.ExtensionSettings =
    let
      ext = shortId: uuid: {
        name = uuid;
        value = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/${shortId}/latest.xpi";
          installation_mode = "normal_installed";
        };
      };
    in builtins.listToAttrs [
      (ext "ublock-origin"                "uBlock0@raymondhill.net")
      (ext "clearurls"                    "{74145f27-f039-47ce-a470-a662b129930a}")
      (ext "granted"                      "{b5e0e8de-ebfe-4306-9528-bcc18241a490}")
      (ext "aws-role-switch"              "{31f7b254-7ac9-4f3a-ae3c-ef67ea153e4a}")
      (ext "foxyproxy-standard"           "foxyproxy@eric.h.jung")
      (ext "tampermonkey"                 "firefox@tampermonkey.net")
      (ext "uaswitcher"                   "user-agent-switcher@ninetailed.ninja")
      (ext "bitwarden-password-manager"   "{446900e4-71c2-419f-a6a7-df9c091e268b}")
      (ext "cookie-cutter-gdpr-auto-deny" "{11723f57-61e8-4531-b67d-54db011e2626}")
      (ext "gnome-shell-integration"      "chrome-gnome-shell@gnome.org")
      (ext "clearcache"                   "clearcache@michel.de.almeida")
      (ext "buster-captcha-solver"        "{e58d3966-3d76-4cd9-8552-1582fbc800c1}")
      (ext "solidtime"                    "hello@solidtime.io")
      (ext "cookie-editor"                "{c3c10168-4186-445c-9c5b-63f12b8e2c87}")
      # Zammad Ticket Extractor: lokale extensie (guid @local) -> NIET via AMO.
    ];

  # jitsi-meet:// zonder dialoog naar de systeem-handler (jitsi-meet-electron,
  # geregistreerd voor x-scheme-handler/jitsi-meet). Zonder dit vraagt Firefox
  # per profiel eenmalig "welke applicatie?" -- de registratie stond alleen in
  # een van de twee profielen, een policy geldt voor alle.
  # Hoort bij home/module/jitsi-open-in-app (het userscript dat de https-link
  # naar dit schema omzet).
  policies.Handlers.schemes."jitsi-meet" = {
    action = "useSystemDefault";
    ask = false;
  };
};

environment.systemPackages = with pkgs; [
    veracrypt
    gitleaks  # pre-commit secret-scan (.githooks/pre-commit); anders nix run, verdwijnt bij gc
    rustdesk-flutter  # meekijken op mpenzi via Nebula (docs/mpenzi.md)
    m32edit
    audacity
    calf
    airwindows-lv2
    lsp-plugins
    planify
    wineWow64Packages.stable
    # masterpdfeditor  # TEMP disabled: upstream 5.9.98 tarball 404s in pinned nixpkgs (re-enable after nixpkgs bump)
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-plugins-ugly
    gst_all_1.gst-libav
    R
    unstable.beans
    gnome-network-displays
    rPackages.knitr
    rPackages.rmarkdown
    rPackages.ggplot2
    rPackages.dplyr
    rPackages.patchwork
    claude-code
    onlyoffice-desktopeditors
    # firefox nu via programs.firefox (hierboven) i.p.v. los pakket
    lsb-release
    osv-scanner
    desktop-file-utils
    dstp
    android-tools   # adb (uaccess-regels via systemd 258, geen programs.adb meer nodig)
    perl
    karere
    #bluez
    #cooklang
    #flameshot
    # openai: verwijderd — upstream schrapte de legacy CLI in v2.35.0 (nixpkgs 26.11)
    openshot-qt
    unstable.lynis
    fastfetch
    go-mtpfs
    direnv
    agenix
    alacritty
    attic-client
    avahi
    aws-nuke
    awscli2
    #bitwarden-desktop # tijdelijk uitgeschakeld - nixpkgs build broken (commercial-sdk-internal npm fetch error)
    caligula
    catppuccin
    unstable.strawberry  # Replaced Clementine - better maintained, native Wayland support
    certbot
    cheese # webcam tool
    coreutils
    cowsay
    csvkit
    curl
    dart-sass # vereist voor Hugo css.Sass (dartsass-transpiler)
    dig
    digikam
    displaylink
    entr
    epiphany # web browser
    exiftool
    ffmpeg-full
    file
    fwupd
    fwupd-efi
    gcc
    geary # email reader
    gh
    gimp
    git
    git-remote-codecommit
    git-sync
    glibcLocales
    gnome-initial-setup
    gnome-music
    gnupg
    go
    # simple-mtpfs: verwijderd in nixpkgs 26.11 (unmaintained); go-mtpfs blijft
    # mtpfs: verwijderd in nixpkgs 26.11 (unmaintained, fuse2)
    libmtp
    granted
    gum
    hitori # sudoku game
    # home-manager CLI gebruikt inetutils alleen voor `hostname`; vervang
    # die dependency door hostname-debian zodat inetutils (talk/rsh/telnet)
    # niet meer in de system-closure zit.
    (home-manager.override { inetutils = hostname-debian; })
    hugo
    iagno # go game
    # inetutils verwijderd (talk/rsh/telnet en andere legacy-clients); de
    # nog nuttige tools traceroute/whois staan hieronder expliciet.
    traceroute
    whois
    kdePackages.kcalc
    kdePackages.powerdevil
    kitty
    lego
    lf
    libreoffice
    #librewolf
    #librewolf-unwrapped
    librsvg
    lua
    mosh
    mplayer
    mpv
    # nixvim wordt toegevoegd via extraPkgs in flake.nix
    nerdfetch
    nmap
    openssl
    pandoc
    pavucontrol
    #pinentry-gtk2
    pinentry-tty
    postgresql
    pre-commit
    prowler
    qemu
    qogir-theme
    quarto
    redis
    remmina
    ripgrep
    ruby
    scrot
    seahorse
    signal-desktop
    silver-searcher-ng   # fork van silver-searcher (verwijderd in 26.11), levert nog steeds `ag`
    slack
    smplayer
    smug
    soco-cli
    spotdl
    spotify
    sqlite
    sqsh
    ssm-session-manager-plugin
    # ssmsh wordt toegevoegd via extraPkgs in flake.nix (flake input torreirow/ssmsh)
    # subtitleedit is uit nixpkgs-unstable verwijderd (gtk2 EOL); haal het uit 25.11 stable
    pkgs-2511.subtitleedit
    tali # poker game
    unstable.teams-for-linux
    telegram-desktop
    terraform
    terraform-docs
    tfswitch
    thunderbird
    tmuxPlugins.catppuccin
    translate-shell
#    unstable.aider-chat-full
    vista-fonts
    vlc
    wget
    # meetrec transcribe: whisper.cpp met Vulkan-backend, dus op de 780M in
    # plaats van PyTorch op de CPU.
    whisper-cpp-vulkan
    zapzap
    xclip
    autocutsel
    xbacklight
    yelp # Help view
    yj
    yq
    unstable.yt-dlp
    zip
    zoom-us
    jitsi-meet-electron   # desktop-app (client), niet de server-module
    # Nix dev & security tools
    deadnix
    nixfmt
    nixpkgs-fmt
    statix
    shellcheck
    tflint
    tfsec
    vulnix
    sbctl
    sbomnix
   # jellyfin-ffmpeg
#    gnome.gnome-tweaks
    # scheme-full; bevat o.a. datetime, fmtcount, textpos, makecell, lipsum, footmisc, background, svg
    # (texlive.combine is deprecated en verdwijnt in nixpkgs 27.05)
    texliveFull
#    pkgs-luca.quiqr
xdg-desktop-portal
  ] ;

programs.nix-ld = {
    enable = true;

    libraries = with pkgs; [
      # C/C++ runtime
      stdenv.cc.cc

      # Core GLib/GObject/GIO
      glib
      dbus

      # GTK stack
      gtk3
      atk
      at-spi2-core
      at-spi2-atk
      gdk-pixbuf
      pango
      cairo

      # Audio
      alsa-lib

      # Printing (needed by Electron)
      cups

      # Crypto/Networking
      nss
      nspr
      nssTools

      # Fonts
      fontconfig
      freetype
      expat

      # Graphics & GPU
      mesa
      libdrm
      libglvnd
      libgbm

    ] ++ (with pkgs; [
      libx11
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxrandr
      libxcursor
      libxi
      libxrender
      libxcb
      libxkbcommon
    ]);
  };

#fonts.packages = with pkgs; [
#  open-sans
#  google-fonts
#];

 programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep-since 7d --keep 4";
    flake = "/home/wtoorren/data/git/torreirow/torreirow-nixos"; # sets NH_OS_FLAKE variable for you
  };

  # LocalSend: bestanden delen met de telefoon via het LAN. openFirewall zet
  # poort 53317 (TCP voor de overdracht, UDP voor multicast-discovery) open.
  programs.localsend = {
    enable = true;
    openFirewall = true;
  };

  environment.variables = {
    LV2_PATH    = "/run/current-system/sw/lib/lv2";
    LADSPA_PATH = "/run/current-system/sw/lib/ladspa";
    VST3_PATH   = "/run/current-system/sw/lib/vst3";
  };



}
