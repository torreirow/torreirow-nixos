{config, lib, pkgs,  agenix, ... }:


{
  imports =
    [ # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./programs.nix
    ./mail.nix
    ./fonts.nix
    ./python.nix
    ./gnome-wayland.nix
    ./hyprland.nix
    ./sudo-nopasswd.nix  # Comment deze regel om sudo password weer aan te zetten
#    ../../modules/printer-thuis.nix
    ./lobos-secrets.nix
    ../../modules/claude.nix
    ./midi.nix
    ../../modules/nebula-arcana.nix
    ./security-hardening.nix
    ./suspend-wakeup.nix
    ./remarkable-network.nix
    ./wifi-cable-switch.nix
#   ../../modules/monitoring
    ../../modules/teamviewer.nix
   ../../modules/torrlinny-web.nix
    ../../modules/nebula.nix
    ../../modules/immich-ml.nix  # ML voor Immich op malandro (docs/immich.md)
    ];

  # Safety check: prevent building wrong config on wrong host
  assertions = [{
    assertion = config.networking.hostName == "lobos";
    message = "ERROR: Deze configuratie is voor 'lobos', maar hostname is '${config.networking.hostName}'. Gebruik --flake .#${config.networking.hostName}";
  }];

  nix.extraOptions = ''
    experimental-features = nix-command flakes
    '';

  # Nix-build-throttling (OpenSpec change throttle-nix-builds).
  # Deze ThinkPad heeft een mobiele 8c/16t APU (Ryzen 7840U, 15-28W). Een ongeremde build
  # claimt alle threads en throttelt de chip thermisch (~5041 -> ~3418 MHz, 32% klokverlies),
  # waardoor gelijktijdige interactieve sessies (o.a. meerdere claude-code) lijken vast te lopen.
  # SCHED_IDLE laat build-werk wijken voor interactieve processen; idle I/O doet hetzelfde voor
  # disk-I/O op de LUKS /nix/store; max-jobs/cores knijpen het parallelisme (thermisch vangnet).
  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";
  nix.settings.max-jobs = 6;
  nix.settings.cores = 3;
  nix.settings.auto-optimise-store = true;

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.initrd.luks.devices."luks-27bc3389-d74c-4cca-b9ea-64d14a07393a".device = "/dev/disk/by-uuid/27bc3389-d74c-4cca-b9ea-64d14a07393a";
  boot.extraModprobeConfig = ''
    options mt7921e disable_aspm=1
  '';
#  boot.kernelPackages = pkgs.linuxKernel.packages.linux_6_1;
boot.supportedFilesystems = [ "ntfs" ];
boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
boot.binfmt.preferStaticEmulators = true; 


  services.flatpak.enable = true;
  services.gvfs.enable = true;
  services.udisks2.enable = true;

  services.xserver.videoDrivers = [ "displaylink" "modesetting" ];
  services.xserver.displayManager.sessionCommands = ''
    ${lib.getBin pkgs.xorg.xrandr}/bin/xrandr --setprovideroutputsource 2 0
    ${lib.getBin pkgs.xorg.xrandr}/bin/xrandr --auto
    '';


  ########## NETWORKING ##########
  # Enable networking
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  networking.hostName = "lobos"; # Define your hostname.
  networking.search = [ "home" ];
  networking.domain = "toorren.net";
  networking.networkmanager = {
    enable = true;
    dhcp = "internal";
    wifi.powersave = false;
    # DNS komt van DHCP (thuis: 192.168.2.52).
    plugins = [
      pkgs.networkmanager-openvpn
    ];

  };


  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";
  
  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
   networking.firewall.enable = true;
  # Nebula-mesh naar malandro/mpenzi (o.a. RustDesk naar 10.77.0.3), zie docs/mpenzi.md.
  toorren.nebula.enable = true;



  ## Security
  # Audit-regels, kernelparameters en firewall-zichtbaarheid: zie
  # ./security-hardening.nix
  security.auditd.enable = true;
  # AppArmor-LSM; bij volgende reboot actief (kernel-parameter + profielen).
  security.apparmor.enable = true;

  # Endpoint protection PoC (Falco, ClamAV, osquery) uit
  # nixnation/nixendpoint-protection.
  services.endpointProtection.enable = true;

  # Wazuh-agent: centraal zicht en compliance op de manager/indexer/dashboard
  # op malandro (10.77.0.1 over Nebula).
  services.endpointProtection.wazuh.agent = {
    enable = true;
    managerHost = "10.77.0.1";
    agentAuthPasswordFile = config.age.secrets.wazuh-authd-password.path;
    # Publiek CA-certificaat van de Wazuh-manager (malandro).
    registrationCaFile = "${./wazuh-ca.pem}";
    agentName = "lobos";
    labels = {
      role = "workstation";
      location = "home";
      owner = "wtoorren";
    };
  };

  # vulnflow: lokale CVE-scan/triage, gerichte overrides en Wazuh-events.
  services.endpointProtection.vulnFlow = {
    enable = true;
    triage.kernel.source = "kernel.org";
    wazuh.enable = true;
    audit.flatpak.enable = true;
    update = {
      enable = true;
      flakeDir = "/home/wtoorren/data/git/torreirow/torreirow-nixos";
      host = "lobos";
      mode = "propose";
    };
    # Zonder CVE-bron blijven kernel-CVE's needs-review; vul later een bron in:
    # triage.kernel.cveDataFile = ...; of cveDataUrl = "...";
    # allowlist = [ { cve = "..."; package = "..."; reason = "..."; reviewBefore = "YYYY-MM-DD"; } ];
  };
  fileSystems."/proc" = {
    device = "proc";
    fsType = "proc";
    options = [ "defaults" "hidepid=2" ];
  };
  # Verwijderd: een uitgecommentarieerd `security.pam.loginLimits`-blok met
  # PASS_MAX_DAYS/PASS_MIN_DAYS. Dat zou nooit gewerkt hebben -- loginLimits
  # schrijft naar limits.conf (ulimits), niet naar login.defs. De juiste optie
  # voor wachtwoordveroudering is `security.loginDefs.settings`, bewust buiten
  # scope gehouden in change `harden-lobos-lynis`.

  # Enable bluetooth
  hardware.bluetooth.enable = true; # enables support for Bluetooth
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  # Set your time zone.
  time.timeZone = "Europe/Amsterdam";

  # Select internationalisation properties.
  i18n = {
    defaultLocale = "en_US.UTF-8";
    supportedLocales = [
      "en_US.UTF-8/UTF-8"
      "nl_NL.UTF-8/UTF-8"
    ];
    extraLocaleSettings = {
      LC_ADDRESS = "nl_NL.UTF-8";
      LC_IDENTIFICATION = "nl_NL.UTF-8";
      LC_MEASUREMENT = "nl_NL.UTF-8";
      LC_MONETARY = "nl_NL.UTF-8";
      LC_NAME = "nl_NL.UTF-8";
      LC_NUMERIC = "nl_NL.UTF-8";
      LC_PAPER = "nl_NL.UTF-8";
      LC_TELEPHONE = "nl_NL.UTF-8";
      LC_TIME = "nl_NL.UTF-8";
    };
  };

  environment = {
    sessionVariables = {
      SAL_USE_VCLPLUGIN = "gtk3";
      FONTCONFIG_PATH = "/etc/fonts";
    };
  };



environment.variables.EDITOR = "vim";


  # GNOME Desktop configuratie staat in gnome-wayland.nix

  # Configure keymap in X11 + XWayland
  services.xserver = {
    xkb.layout = "us";
    xkb.variant = "intl";
  };

  # Configure console keymap
  console.keyMap = "us-acentos";

#  # Enable CUPS to print documents.
  services.printing.enable = true;
  #services.printing.drivers = [ pkgs.brlaser ];
  services.printing.browsedConf = ''
  BrowseDNSSDSubTypes _cups,_print
  BrowseLocalProtocols all
  BrowseRemoteProtocols all
  CreateIPPPrinterQueues All
  BrowseProtocols all
    '';

  services.printing.drivers = [ pkgs.cups-dymo ];
  services.avahi.enable = true;
  services.avahi.nssmdns4 = true;
  services.avahi.openFirewall = true;
  # lobos.local op het LAN (zoals mpenzi); zonder publish kon alleen lobos zelf anderen vinden.
  services.avahi.settings.publish = { disable-publishing = false; publish-addresses = true; };


  services.pulseaudio.enable = false;


  # Lock Sandberg 126-40 microphone volume - prevent apps (Zoom, Teams, Slack) from permanently changing it
  services.pipewire.wireplumber.extraConfig."51-sandberg-volume-lock" = {
    "monitor.alsa.rules" = [
      {
        matches = [{ "node.name" = "alsa_input.usb-MUSIC-BOOST_Sandberg_126-40_MB-306-00.mono-fallback"; }];
        actions = {
          "update-props" = {
            "node.volume" = 0.77;
            "node.mute" = false;
          };
        };
      }
    ];
  };

  # Systemd user services to enforce Sandberg mic volume after login and resume
  systemd.user.services.sandberg-mic-volume = {
    description = "Lock Sandberg 126-40 microphone volume at 77%";
    after = [ "wireplumber.service" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "sandberg-mic-volume" ''
        sleep 2
        NODE_ID=$(${pkgs.wireplumber}/bin/wpctl status 2>/dev/null \
          | grep "Sandberg 126-40 Mono" | grep -o "[0-9]*\." | head -1 | tr -d '.')
        [ -n "$NODE_ID" ] && ${pkgs.wireplumber}/bin/wpctl set-volume "$NODE_ID" 0.77 || true
      '';
    };
  };

  systemd.user.services.sandberg-mic-volume-resume = {
    description = "Restore Sandberg 126-40 microphone volume after resume";
    wantedBy = [ "suspend.target" ];
    after = [ "suspend.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "sandberg-mic-volume-resume" ''
        sleep 3
        NODE_ID=$(${pkgs.wireplumber}/bin/wpctl status 2>/dev/null \
          | grep "Sandberg 126-40 Mono" | grep -o "[0-9]*\." | head -1 | tr -d '.')
        [ -n "$NODE_ID" ] && ${pkgs.wireplumber}/bin/wpctl set-volume "$NODE_ID" 0.77 || true
      '';
    };
  };

 # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.wtoorren = {
    isNormalUser = true;
    description = "Wouter van der Toorren";
    extraGroups = [ "networkmanager" "wheel" "keys" ];
    # `toorren-lobos-ed25519` uit de rbw-agent (vault), o.a. voor ssh over Nebula (10.77.0.2).
    # Zelfde sleutel als `wtoorrenKey` in modules/wtoorren-admin.nix. ~/.ssh/authorized_keys
    # blijft daarnaast gewoon gelezen.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFH+KiVBYLoBByXonUb7Hq7JfZpJJYag1eK5/EQEQKvp wtoorren@lobos"
    ];
    # packages = with pkgs; [
    #  thunderbird
    # ];
  };

  # Android dev: op nixpkgs 26.05 (systemd 258) worden de adb uaccess/udev-regels
  # voor een fysiek toestel (Nothing Phone) automatisch afgehandeld — programs.adb
  # en de adbusers-group zijn niet meer nodig. adb komt via pkgs.android-tools
  # (zie hosts/lobos/programs.nix).

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Workaround: python3.12-doc bouwt niet in nixpkgs 26.05 (sphinx-9.x vereist Python 3.13)
  # Verwijderen zodra nixpkgs dit fixt
  documentation.doc.enable = false;

    # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
   programs.mtr.enable = true;
#   programs.gnupg.agent = {
#     enable = true;
#     enableSSHSupport = true;
#   };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  services.openssh.enable = true;
  services.openssh.settings = {
    # CIS Distribution Independent Linux 5.2.x (Wazuh SCA).
    PermitRootLogin = "no";
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
    PermitEmptyPasswords = false;
    PermitUserEnvironment = false;
    MaxAuthTries = 4;
    MaxSessions = 4;
    MaxStartups = "10:30:60";
    LoginGraceTime = 60;
    LogLevel = "VERBOSE";
    IgnoreRhosts = true;
    HostbasedAuthentication = false;
    AllowTcpForwarding = false;
    X11Forwarding = false;
    UsePAM = true;
    ClientAliveInterval = 300;
    ClientAliveCountMax = 3;
    AllowUsers = [ "wtoorren" ];
    Banner = "/etc/issue.net";
  };
  # Let op: de sshd -T-gebaseerde SCA-checks blijven falen omdat
  # wazuh-modulesd onprivileged de private hostkeys niet kan lezen; de
  # rechtenchecks op de store-symlink /etc/ssh/sshd_config zijn eveneens
  # NixOS-eigenaardigheden. Config hierboven is wel de effectieve hardening.
  environment.etc."issue.net".text = ''
    Authorized access only. Disconnect if you are not an authorized user.
  '';
  services.gnome.gnome-keyring.enable = true;
programs.seahorse.enable = true;
security.pam.services.login.enableGnomeKeyring = true;
security.pam.services.greetd.enableGnomeKeyring = true;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "23.11"; # Did you read the comment?

  environment.etc = {
    "zshrc.local" = {
      text = ''
        PROMPT="%(?:%{$fg_bold[green]%}➜:%{$fg_bold[red]%}➜) %F{magenta}%n%f%{$fg[blue]%}@%M %{$fg[cyan]%}%c%{$reset_color%}"
        PROMPT+=' $(git_prompt_info)'
        ZSH_THEME_GIT_PROMPT_PREFIX="%{$fg_bold[blue]%}(%{$fg[red]%}"
        ZSH_THEME_GIT_PROMPT_SUFFIX="%{$reset_color%} "
        ZSH_THEME_GIT_PROMPT_DIRTY="%{$fg[blue]%}) %{$fg[yellow]%}✗"
        ZSH_THEME_GIT_PROMPT_CLEAN="%{$fg[blue]%})"
      '';
    };
  };

  users.groups.docker.members = [ "wtoorren"  ];

  users.defaultUserShell = pkgs.zsh;
  users.users.root = {
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;

  virtualisation.docker.enable = true;
  # Geen autostart: docker.socket start de daemon bij het eerste `docker`-commando.
  virtualisation.docker.enableOnBoot = false;

  # TeamViewer niet bij boot starten; handmatig: `sudo systemctl start teamviewerd`.
  systemd.services.teamviewerd.wantedBy = lib.mkForce [ ];

  programs.gnupg.agent = {
  enable = true;
  pinentryPackage = pkgs.pinentry-tty;
};

  programs.openvpn3 = {
    enable = true;
  };

  programs.evolution = {
    enable = true;
    plugins = [ pkgs.evolution-ews ];
  };

  age.secrets.secret1.file = ../../secrets/secret1.age;
  age.secrets.ssh-hosts-customer-prod = {
    file = ../../secrets/ssh-hosts-customer-prod.json.age;
    path = "/run/secrets/ssh-hosts-customer-prod";
    owner = "wtoorren";
    mode = "0400";
  };
  age.secretsDir = "/run/keys/wouter";
  users.users.user1 = {
    isNormalUser = true;
    hashedPasswordFile = config.age.secrets.secret1.path;
  };

  nix.settings.trusted-public-keys= [
    "cache-key:XR6zauyKza9AMuNDgp7eo91xxCpXaU4D8SKvZw/Mu0Q="
  ];

  nix.settings.trusted-users = [
  "root"
  "wtoorren"
  "@wheel"
];

nixpkgs.config.permittedInsecurePackages = [
    "qtwebkit-5.212.0-alpha"
    "electron-41.10.7" # jitsi-meet-electron, verwijderen zodra nixpkgs jitsi-meet-electron upgradet naar nieuwere electron
  ];


## SAMBA START
services.samba = {
  enable = true;
  openFirewall = true;
  settings = {
    global = {
      "workgroup" = "WORKGROUP";
      "server string" = "smbnix";
      "netbios name" = "smbnix";
      "security" = "user";
      #"use sendfile" = "yes";
      #"max protocol" = "smb2";
      # note: localhost is the ipv6 localhost ::1
      "hosts allow" = "192.168.2. 127.0.0.1 localhost";
      "hosts deny" = "0.0.0.0/0";
      "guest account" = "nobody";
      "map to guest" = "bad user";
      # Niet meedingen naar master browser: 192.168.2.52 doet dat al, anders logt nmbd
      # elke 5 min "Multiple (2) responses ... WORKGROUP<1d>".
      "local master" = "no";
      "preferred master" = "no";
      "domain master" = "no";
    };
    "private" = {
    "path" = "/tmp/tmp";
    "browseable" = "yes";
    "read only" = "no";
    "guest ok" = "no";
    "create mask" = "0644";
    "directory mask" = "0755";
    "force user" = "wtoorren";
    "force group" = "users";
  };
"private2" = {
    "path" = "/tmp/tmp2";
    "browseable" = "yes";
    "read only" = "no";
    "guest ok" = "no";
    "create mask" = "0644";
    "directory mask" = "0755";
    "force user" = "wtoorren";
    "force group" = "users";
    };
"vince" = {
    "path" = "/tmp/vince";
    "browseable" = "yes";
    "read only" = "no";
    "guest ok" = "no";
    "create mask" = "2775";
    "directory mask" = "0755";
    "force user" = "wtoorren";
    "force group" = "users";
    };

    };
    };

services.samba-wsdd = {
  enable = true;
  openFirewall = true;
};

## SAMBA END


services.fwupd.enable = true;
#services.xscreensaver = {
#  enable = true;
#};
#  description = "Restart network services after sleep";
#  wantedBy = [ "sleep.target" "suspend.target" ];
#  before = [ "sleep.target" "suspend.target" ];
#  after = [ "network.target" ];
#  serviceConfig = {
#    Type = "oneshot";
#    ExecStartPre = "/run/current-system/sw/bin/modprobe -r ath11k_pci";
#    ExecStopPost = "/run/current-system/sw/bin/modprobe ath11k_pci";
#    ExecStop = ''
#      /run/current-system/sw/bin/systemctl stop NetworkManager.service systemd-networkd.service systemd-networkd.socket
#    '';
#    ExecStart = ''
#      if /run/current-system/sw/bin/systemctl is-enabled NetworkManager.service; then
#        /run/current-system/sw/bin/systemctl start NetworkManager.service
#      fi
#      if /run/current-system/sw/bin/systemctl is-enabled systemd-networkd.socket; then
#        /run/current-system/sw/bin/systemctl start systemd-networkd.socket
#      fi
#      if /run/current-system/sw/bin/systemctl is-enabled systemd-networkd.service; then
#        /run/current-system/sw/bin/systemctl start systemd-networkd.service
#      fi
#    '';
#  };
#};

networking.wg-quick.interfaces.tn_arkana = {
    address = [
      "10.0.0.3/32"
    ];
    peers = [
      {
        allowedIPs = [
          "0.0.0.0/0"
        ];
        endpoint = "82.172.137.171:51820";
        publicKey = "CWdPTt8t7bRVzStETmU8J/QimhdwPTGVH0R0Fn/nPFg=";
      }
    ];
    privateKeyFile = config.age.secrets.wg-tn_arkana-private-key.path;
    autostart = false;
    postUp = "iptables -A FORWARD -i tn_arkana -d 224.0.0.251/32 -j ACCEPT";
    postDown = "iptables -A FORWARD -o tn_arkana -d 224.0.0.251/32 -j ACCEPT";
  };



networking.wg-quick.interfaces.toorren = {
  address = [ "10.8.0.6/24" ];
  dns = [ "1.1.1.1" ];

  peers = [
    {
      publicKey = "MFE+s8GZbNLzbaQwMyb7AGSbdBg6rTPEYjpeaaJYiVY=";
      presharedKeyFile = config.age.secrets.wg-toorren-preshared-key.path;
      allowedIPs = [ "0.0.0.0/0" ];
      endpoint = "wg.toorren.net:51820";
      persistentKeepalive = 25;         # Cruciaal voor jouw Docker issue!
    }
  ];

  privateKeyFile = config.age.secrets.wg-toorren-private-key.path;
  autostart = false;
};


## Fingerprint
services.fprintd.enable = true;
# fprintd stopt normaal na ~30s ongebruikt. Die idle-timer loopt bij s2idle stil en vuurt direct na
# resume, precies wanneer hyprlock de sensor opnieuw claimt -> fingerprint dood op het lockscreen.
# Altijd laten draaien (~5 MB). Zie openspec change hyprlock-fingerprint-unlock.
systemd.services.fprintd.serviceConfig.ExecStart = [
  ""
  "${config.services.fprintd.package}/libexec/fprintd --no-timeout"
];
systemd.services.sshd.serviceConfig = {
  ProtectSystem = "strict";
  ProtectHome = "read-only";
  PrivateTmp = true;
};




# XDG portals en Wayland environment variables staan in gnome-wayland.nix


}
