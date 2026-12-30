# mpenzi: laptop van Maaike (overstap van Windows). Bewust een kale host: geen Hyprland,
# geen lobos-overlays. Maaike krijgt home-manager alleen voor app-standaarden (seeds +
# herstel-app, modules/maaike-apps.nix); Wouter zijn shell via het wtoorren-admin-profiel.
# Zie docs/mpenzi.md, docs/maaike-app-defaults.md en docs/wtoorren-admin.md.
#
# Updates doet Wouter vanaf lobos:
#   nixos-rebuild switch --flake .#mpenzi --target-host wtoorren@mpenzi --sudo --ask-sudo-password
{ config, lib, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./plasma.nix
    ./apps.nix
    ./rustdesk.nix
    ./power.nix
    ../../modules/printer-thuis.nix
    ../../modules/nebula.nix
    ../../modules/maaike-apps.nix
    ../../modules/podcast-opname
  ];

  ########## BOOT ##########
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Swap staat op een eigen LUKS-volume; zonder deze regel wordt het niet ontgrendeld.
  boot.initrd.luks.devices."luks-ef7880b0-64cd-4dbb-8fa8-56faceca9e77".device = "/dev/disk/by-uuid/ef7880b0-64cd-4dbb-8fa8-56faceca9e77";

  ########## NETWERK ##########
  networking.hostName = "mpenzi";
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;
  toorren.nebula.enable = true;

  # mpenzi.local op het thuisnetwerk.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = { disable-publishing = false; publish-addresses = true; };
  };

  ########## TAAL EN TOETSENBORD ##########
  time.timeZone = "Europe/Amsterdam";
  i18n.defaultLocale = "nl_NL.UTF-8";
  i18n.extraLocaleSettings = lib.genAttrs [
    "LC_ADDRESS" "LC_IDENTIFICATION" "LC_MEASUREMENT" "LC_MONETARY" "LC_NAME"
    "LC_NUMERIC" "LC_PAPER" "LC_TELEPHONE" "LC_TIME"
  ] (_: "nl_NL.UTF-8");
  # Zoals Windows "US-International": dead keys voor ë, é, ' en ".
  services.xserver.xkb = { layout = "us"; variant = "intl"; };
  console.useXkbConfig = true;

  ########## GEBRUIKERS ##########
  users.users.maaike = {
    isNormalUser = true;
    description = "Maaike";
    # Bewust geen wheel: Maaike beheert het systeem niet zelf.
    extraGroups = [ "networkmanager" "lp" "scanner" ];
  };

  # App-standaarden van Maaike (seeds, herstel-app). Spotify-login alleen als het secret bestaat.
  toorren.maaike = {
    enable = true;
    spotifyPrefs =
      let file = ../../secrets/spotify-maaike.age;
      in if builtins.pathExists file then file else null;
  };

  # Beheeraccount wtoorren (wheel, ssh-sleutel, zsh + home-manager): modules/wtoorren-admin.nix.
  toorren.admin.enable = true;

  ########## WAZUH ##########
  # Agent voor de centrale Wazuh-manager op malandro (10.77.0.1 via Nebula).
  # FIM/SCA/VD-tuning en precheck komen uit de gedeelde endpoint-module.
  age.secrets.wazuh-authd-password = {
    file = ../../secrets/wazuh-authd-password.age;
    path = "/run/secrets/wazuh-authd-password";
    owner = "root";
    group = "root";
    mode = "0400";
  };

  services.endpointProtection.wazuh.agent = {
    enable = true;
    managerHost = "10.77.0.1";
    agentName = "mpenzi";
    agentAuthPasswordFile = config.age.secrets.wazuh-authd-password.path;
    registrationCaFile = "${../lobos/wazuh-ca.pem}";
    labels = {
      role = "workstation";
      location = "home";
      owner = "maaike";
    };
  };

  ########## VULNFLOW ##########
  # Lokale vulnix-scan + triage; statuswijzigingen gaan als JSONL-events
  # naar de Wazuh-agent. Nog geen allowlist/overrides; vul die na beoordeling.
  services.endpointProtection.vulnFlow = {
    enable = true;
    wazuh.enable = true;
  };

  ########## SSH ##########
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  ########## GELUID ##########
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # Podcast met 2x NZXT Capsule (zelfde serienummer, dus herkend op poort). Beide poorten zitten
  # rechts: bij het scherm = mic 1, bij de gebruiker = mic 2. Zie docs/podcast-mpenzi.md.
  toorren.podcast = {
    enable = true;
    mic1Path = "pci-0000:04:00.3-usb-0:2:1.0";
    mic2Path = "pci-0000:04:00.4-usb-0:2:1.0";
  };

  ########## ONDERHOUD ##########
  nixpkgs.config.allowUnfree = true;
  services.fwupd.enable = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # Nodig voor `--target-host wtoorren@mpenzi`: de closure wordt ongesigneerd gekopieerd.
  nix.settings.trusted-users = [ "root" "@wheel" ];
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  system.stateVersion = "26.05";
}
