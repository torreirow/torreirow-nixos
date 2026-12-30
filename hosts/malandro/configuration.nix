{config, lib, pkgs,  agenix, vulnRadarOtherAssets ? null, ... }:


{
  imports =
    [ # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./programs.nix
    ./fonts.nix
    ./python.nix
    ../../modules/mariadb.nix
   #./gnome.nix
 ../../modules/acme.nix
 ../../modules/authelia-users.nix
 ../../modules/authelia.nix
 ../../modules/baikal.nix
 ../../modules/chhoto-urlshortner.nix
 ../../modules/claude.nix
 ../../modules/cockpit.nix
 ../../modules/erugo.nix
 ../../modules/filedrop.nix
 ../../modules/freshrss.nix
 ../../modules/vuln-radar.nix
 ../../modules/nginx-no-http2.nix
 ../../modules/fail2ban.nix
 ../../modules/fail2bancontrol.nix
 ../../modules/hassio
 ../../modules/signal-cli.nix
 ../../modules/ittools.nix
 ../../modules/kpn.nix
 ../../modules/mails-redirect.nix
 ../../modules/stichtingwittevelden-redirect.nix
 ../../modules/magister/magister-service.nix
 ../../modules/wake-bobadela1
 ../../modules/monitoring
 ../../modules/mqtt.nix
 ../../modules/nfs.nix
 ../../modules/nginx-boaz.nix
 ../../modules/nginx-portal.nix
 ../../modules/nginx-cv-jolijn.nix
 ../../modules/nginx-noraly.nix
 ../../modules/nginx-wouter-resume.nix
 ../../modules/mailer.nix
 ../../modules/nginx-wereldvanbegrip.nix
 ../../modules/nginx-wouter.nix
 ../../modules/nginx.nix
 ../../modules/cckafe.nix
 ../../modules/cckafe-photos
 ../../modules/nextcloud-proxy.nix
 ../../modules/ai-blocklist
 ../../modules/blocky
 ../../modules/opsknight.nix
 ../../modules/paperless.nix
 ../../modules/postgres.nix
 ../../modules/postfix.nix
 ../../modules/vaultwarden.nix
 ../../modules/wg.nix
 ../../modules/bento-pdf.nix
 ../../modules/cap.nix
 ../../modules/docseal.nix
 ../../modules/invoiceplane-docker.nix
 ../../modules/vikunja.nix
 ../../modules/vikunja-signal
 ../../modules/diun.nix
 ../../modules/docker-registry-mirror.nix
 ../../modules/wallos.nix
 ../../modules/solidtime.nix
 ../../modules/atuin.nix
 ../../modules/status-page.nix
 ../../modules/umami.nix
 ../../modules/ownsteps.nix
 ../../modules/markmysteps.nix
 ../../modules/rustic-backup.nix
 ../../modules/juicefs-nextcloud-mount.nix
 ../../modules/juicefs-immich.nix
 ../../modules/immich.nix
 ../../modules/immich-ml-catchup
 ../../modules/torrlinny.nix
 ../../modules/linny-mcp.nix
 ../../modules/dindoa.nix
 ../../modules/grainwork.nix
 ../../modules/nebula.nix
 ./malandro-secrets.nix
# ../../modules/gitea.nix

# ../../modules/castopod.nix
# ../../modules/crowdsec.nix
   # ../../modules/teamviewer.nix
 ];

  # Safety check: prevent building wrong config on wrong host
  assertions = [{
    assertion = config.networking.hostName == "malandro";
    message = "ERROR: Deze configuratie is voor 'malandro', maar hostname is '${config.networking.hostName}'. Gebruik --flake .#${config.networking.hostName}";
  }];

  services.torrlinny.enable = true;

  # Centraal zicht en compliance: Wazuh manager + indexer + dashboard op
  # malandro (nixendpoint-protection/modules/wazuh.nix). PKI en credentials
  # worden eenmalig gegenereerd in /var/lib/secrets/wazuh.
  services.endpointProtection.wazuh = {
    enable = true;
    # Malandro heeft 8 GB RAM; houd de JVM-heap klein.
    heapSize = "256m";
    extraCertificateSans = [
      "DNS:malandro.home"
      "IP:192.168.2.52"
      "IP:10.77.0.1"
    ];
  };

  # Solidtime tijdregistratie (modules/solidtime.nix): app + scheduler + queue +
  # gotenberg in containers, nginx op solidtime.toorren.net. Database is de
  # inheemse PostgreSQL van malandro (geen db-container); DB_HOST in het
  # env-bestand is 192.168.2.52. Migraties lopen bij start.
  services.solidtime = {
    enable = true;
    enableDatabase = false;
    manageLocalDatabase = true;
  };

  # Atuin shell-history sync (modules/atuin.nix), lokaal op 127.0.0.1:8888
  # achter nginx op atuin.toorren.net. Registratie dicht; accounts aanmaken
  # tijdelijk met openRegistration = true en daarna weer uitzetten.
  services.atuin = {
    enable = true;
    nginx.enable = true;
    openRegistration = true;
  };

  # Version-aware CVE-dashboard (openspec/changes/vuln-radar). Eigen hosts komen
  # uit de flake; de testassets hieronder dekken upstream en Debian+Nix.
  services.vuln-radar = {
    enable = true;
    extraAssets = if vulnRadarOtherAssets == null then { } else vulnRadarOtherAssets;
    assets.malandro = {
      os = "nixos";
      release = config.system.nixos.release;
      nix = {
        nginx = config.services.nginx.package.version;
        php = config.services.phpfpm.phpPackage.version;
        linux = config.boot.kernelPackages.kernel.version;
        openssl = pkgs.openssl.version;
      };
    };
    assets.test-upstream = {
      os = "upstream";
      release = "upstream";
      upstream = {
        nginx = "1.30.7";
        php = "8.3.36";
      };
    };
    assets.test-debian = {
      os = "debian";
      release = "trixie";
      esm = false;
      dpkg = {
        openssl = "3.5.7-1~deb13u3";
        mariadb = "1:11.8.6-0+deb13u1";
        linux = "6.12.74-2";
      };
      nix = {
        apache2 = "2.4.67";
        php = "8.3.37";
      };
    };
  };

  # GrainWork (modules/grainwork.nix): besloten studiesite achter Pocket ID. Elke schakelaar
  # gaat pas aan na de handmatige stap ervoor (zie de module-header):
  #   enable           ← CNAME _acme-challenge.dutchyland.net bij OpenProvider
  #   pocketId.enable  ← secrets/grainwork-pocket-id-db.age (agenix -e)
  #   site.enable      ← Pocket ID-setup in de GUI + secrets/grainwork-oauth2-proxy-client.age;
  #                      daarna pocketId.setupLock = false
  services.grainwork = {
    enable = true;          # CNAME staat sinds 2026-10-05
    pocketId.enable = true;
    # Admin bestaat sinds 2026-10-05 (Pocket ID schakelt /setup dan zelf uit); deelnemers moeten
    # van buitenaf kunnen inloggen. Opnieuw aanzetten kan; thuisverkeer komt via hairpin-NAT binnen
    # met het eigen publieke IP, dus zet dat dan in pocketId.allowedNetworks.
    pocketId.setupLock = false;
    site.enable = true;     # OIDC-client "GrainWork" + groep grainwork staan in Pocket ID
  };

  # AI-crawlers weren (modules/ai-blocklist): 403 in nginx + aanvulling op de bestaande
  # robots.txt. Alleen publieke sites; achter Authelia en de catch-all blijven buiten.
  #
  # Let op: de blokkade staat in "/" en in de locations uit extraLocations. Een
  # regex-location gaat in nginx vóór "/" en erft de if niet, dus elke regex-location
  # van een geblokkeerde vhost moet hier expliciet bij (anders serveert nginx die
  # bestanden gewoon aan AI-bots).
  services.aiBlocklist.sites = {
    "toorren.net" = {
      sitemap = true;
      # De portal loopt via Anubis (modules/nginx-portal.nix): PHP en assets zitten
      # daarachter, dus geen losse regex-locations meer om te blokkeren. Alleen
      # /errors/, /landing.png en /dindoa/ gaan buiten Anubis om (bewust).
      extraLocations = [ ];
    };
    "wereldvanbegrip.nl".sitemap = true;
    # facebookexternalhit staat in de AI-lijst, maar zonder krijgen gedeelde links op
    # Facebook/Messenger/Instagram geen Open Graph-preview.
    "cckafe.com" = {
      allowAgents = [ "facebookexternalhit" ];
      # Asset-locations van de Hugo-vhost in modules/cckafe.nix.
      extraLocations = [ "~* \\.(css|js)$" "~* \\.(woff2|png|jpe?g|webp|svg|ico|mp3)$" ];
    };
    "test.cckafe.com" = {
      noindex = true;
      extraLocations = [ "~* \\.(css|js)$" "~* \\.(woff2|png|jpe?g|webp|svg|ico|mp3)$" ];
    };
    # Niet indexeerbaar, ook niet voor gewone zoekmachines.
    "boaz.toorren.net".noindex = true;
    "cv-jolijn.toorren.net".noindex = true;
    "noraly.toorren.net".noindex = true;
    "wouter-resume.toorren.net".noindex = true;
    # Publieke paden van grainwork (publicLocations in modules/grainwork.nix); de rest
    # staat achter Pocket ID.
    "grainwork.dutchyland.net".extraLocations = [
      "/welkom/"
      "~ ^/(css|js|img|fontawesome|webfonts)/"
      "~ ^/style\\.main\\.[^/]+\\.css$"
      "= /favicon.ico"
    ];
  };

  # linny-mcp: hetzelfde notitieboek, maar schrijfbaar voor Claude via MCP.
  # Eigen corpus-clone -- NIET de checkout van torrlinny, die wordt periodiek
  # met `reset --hard` + `clean -fdx` opgeruimd. Zie modules/linny-mcp.nix.
  services.linny-mcp-host = {
    enable = true;
    # Publiek endpoint met Authelia ervoor als OIDC-provider, voor de
    # Claude-connector op mobiel.
    publicEndpoint = true;
    oidc.enable = true;
    # Lokale clients (opencode op lobos) verbinden rechtstreeks over nebula op
    # 10.77.0.1:8096 -- geen ssh-tunnel meer, dus geen rbw-afhankelijkheid.
    # Nebula is een trusted interface, dus de host-firewall laat dit toe; het
    # bearer-token blijft het slot. Zie de optie `listenAddress`.
    listenAddress = "10.77.0.1";
    # Publieke route schrijfbaar: Claude Mobile/Online mag bestaande notities
    # wijzigen (nginx injecteert het schrijf-token read:*,write:*). Bewust aan;
    # gegate achter Authelia 2FA + de policy linny-mcp-write (group:admins).
    # Terugzetten op false + switch ontneemt de publieke route direct schrijven.
    publicWrite = true;
  };

  services.magister-sync = {
    enable = true;
    nginx = {
      enable = true;
      domain = "agenda.toorren.net";
      acmeHost = "toorren.net";
    };
  };



  services.contactMailer = {
    enable = true;
    recipients = {
      "wereldvanbegrip.nl" = "wereldvanbegrip@toorren.net";
      # LET OP: pas dit ontvangstadres aan indien gewenst.
      "cckafe.com" = "hello@cckafe.com";
      # Testomgeving: aparte bestemming, zodat testberichten niet tussen de echte
      # post zitten. Het onderwerp is "Contactformulier - test.cckafe.com".
      "test.cckafe.com" = "cckafe@dutchyland.net";
      "devos.dutchyland.net" = "dailydevo@dutchyland.net";
      "noraly.toorren.net" = "noraly@toorren.net";
      "wouter-resume.toorren.net" = "wouter@toorren.net";
    };
    # Self-hosted Cap CAPTCHA i.p.v. Cloudflare Turnstile.
    capSiteKey = "eaa5abea30";
    capSecretFile = config.age.secrets.cap-mailer-secret.path;
  };

  nix.extraOptions = ''
    experimental-features = nix-command flakes
    '';

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.initrd.luks.devices."luks-0d63b3e4-41ea-4a66-b020-c1f162b8a944"= {
    device = "/dev/disk/by-uuid/0d63b3e4-41ea-4a66-b020-c1f162b8a944";
    crypttabExtraOpts = [ "tpm2-device=auto" ];
  };
  boot.kernelParams = [ "fsck.repair=yes" ];
#  boot.kernelParams = [ "pci=nomsi" "acpi=off" ];
#  boot.kernelPackages = pkgs.linuxKernel.packages.linux_6_1;
  boot.supportedFilesystems = [ "ntfs" ];
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  security.tpm2.enable = true;
  security.sudo = {
    wheelNeedsPassword = false;
  };

  fileSystems."/data/external" = {
    device = "/dev/disk/by-uuid/bb0a5762-c7d8-4bf9-a350-0eb87379c880";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.device-timeout=10"
    ];
  };

	systemd.tmpfiles.rules = [
		"d /data/external 2775 root wheel -"
	];

  ########## NETWORKING ##########
  # Enable networking
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  networking.hostName = "malandro"; # Define your hostname.
  networking.networkmanager = {
    enable = true;
    dhcp = "internal";
    wifi.powersave = false;

    # Statisch IPv4 op de LAN-poort. Een DHCP-reservering in de router geeft
    # wel steeds hetzelfde adres, maar blijft een lease: op 2026-10-17 05:52
    # verliep die (renews 12u onbeantwoord) en haalde NM het adres weg, waarna
    # alle diensten onbereikbaar waren. Zonder lease kan dat niet meer.
    # De reservering in de router blijft staan zodat niemand anders .52 krijgt.
    ensureProfiles.profiles.lan = {
      connection = {
        id = "lan";
        type = "ethernet";
        interface-name = "enp3s0";
        autoconnect = true;
        autoconnect-priority = 100;
      };
      ipv4 = {
        method = "manual";
        address1 = "192.168.2.52/24,192.168.2.254";
        dns = "192.168.2.254;";
        dns-search = "home;";
      };
      ipv6.method = "disabled";
    };
  };

  # IPv6 uitgeschakeld: malandro heeft geen werkende IPv6 (geen route/adres,
  # accept_ra=0) maar het systeem loste wel AAAA-records op en probeerde IPv6,
  # waardoor cloud-integraties (Tuya MQTT-push mqe.tuyaeu.com, SmartThings) op
  # dode IPv6-verbindingen bleven hangen. Alles forceren op IPv4.
  networking.enableIPv6 = false;


  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";
  
  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Nebula-node (geen lighthouse); de module zet UDP 4242 open (docs/mpenzi.md).
  toorren.nebula.enable = true;

  ## Spotify discovery devices
  networking.firewall.allowedUDPPorts = [ 111 2049  5353 ]; # Spotify Connect
  networking.firewall.allowedTCPPorts = [ 111 2049 57621 ]; # Sync local tracks

  # PostgreSQL: alleen toegankelijk vanuit lokaal subnet
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -s 192.168.2.0/24 -p tcp --dport 5432 -j nixos-fw-accept
  '';


  # Enable bluetooth
  hardware.bluetooth.enable = true; # enables support for Bluetooth
  hardware.bluetooth.package = pkgs.bluez;
  hardware.bluetooth.powerOnBoot = true;
#  services.blueman.enable = true;

  # Set your time zone.
  time.timeZone = "Europe/Amsterdam";

  # Select internationalisation properties.
  i18n = {
    defaultLocale = "en_US.UTF-8";
    supportedLocales = [
      "en_US.UTF-8/UTF-8"
      "nl_NL.UTF-8/UTF-8"
    ];
  };

  environment = {
    sessionVariables = {
      LD_LIBRARY_PATH = "${pkgs.stdenv.cc.cc.lib}/lib";
    };
  };

   environment.variables = {
    LANG = "en_US.UTF-8";
    LC_ALL = "";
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


environment.variables.EDITOR = "vim";


#  i18n.extraLocaleSettings = {
#    LANG = "nl_NL.UTF-8";
#    LANGUAGE = "en_US.utf8";
#    LC_ADDRESS = "nl_NL.UTF-8";
#    LC_ALL = "en_US.utf8";
#    LC_IDENTIFICATION = "nl_NL.UTF-8";
#    LC_MEASUREMENT = "nl_NL.UTF-8";
#    LC_MONETARY = "nl_NL.UTF-8";
#    LC_NAME = "nl_NL.UTF-8";
#    LC_NUMERIC = "nl_NL.UTF-8";
#    LC_PAPER = "nl_NL.UTF-8";
#    LC_TELEPHONE = "nl_NL.UTF-8";
#    LC_TIME = "nl_NL.UTF-8";
#
#  };
#
  # Enable the X11 windowing system.
#  services.mysql = {
#    enable = true;
#    package = pkgs.mariadb;
#  };


  ## NEW CONFIG



	  # Configure keymap in X11
  services.xserver = {
    xkb.layout = "us";
    xkb.variant = "intl";
  };

  # Configure console keymap
  console.keyMap = "us-acentos";

  services.avahi.enable = true;
  services.avahi.nssmdns4 = true;
  services.avahi.openFirewall = true;


  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.wtoorren = {
    isNormalUser = true;
    description = "Wouter van der Toorren";
    # linger: houd de systemd user-manager persistent draaiend, ook zonder
    # actieve login-sessie. Nodig op deze headless server zodat user-services
    # (o.a. tmux.service met de 'main'-sessie) na logout blijven draaien.
    linger = true;
    extraGroups = [ "wheel" "keys"];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFH+KiVBYLoBByXonUb7Hq7JfZpJJYag1eK5/EQEQKvp wtoorren@lobos"
    ];
    # packages = with pkgs; [
    #  thunderbird
    # ];
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

    # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
   programs.mtr.enable = true;
#   programs.gnupg.agent = {
#     enable = true;
#     enableSSHSupport = true;
#   };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  services.openssh = {
    enable = true;
    extraConfig = "LoginGracetime=2m";
    settings = {
      Banner = toString (pkgs.writeText "sshd-banner" ''
 __  __         _                    _
|  \/  |  __ _ | |  __ _  _ __    __| | _ __  ___
| |\/| | / _` || | / _` || '_ \  / _` || '__|/ _ \
| |  | || (_| || || (_| || | | || (_| || |  | (_) |
|_|  |_| \__,_||_| \__,_||_| |_| \__,_||_|   \___/
'');
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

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

  virtualisation.docker = {
    enable = true;
        daemon.settings = {
      data-root = "/data/external/dockerlibs";
    };
  };
  # data-root staat op de externe schijf (nofail). Zonder deze eis startte docker
  # op 2026-10-17 op de lege mountpoint-map op de root-fs en bleef daarna in een
  # kapotte staat hangen ("invalid output path ... overlay2") toen de schijf er
  # weer was. Nu blijft docker uit zolang de schijf ontbreekt.
  systemd.services.docker.unitConfig.RequiresMountsFor = [ "/data/external/dockerlibs" ];

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-tty;
  };


  programs.openvpn3 = {
    enable = true;
  };


  age.secrets.secret1.file = ../../secrets/secret1.age;
  age.secretsDir = "/run/keys/wouter";
  users.users.user1 = {
    isNormalUser = true;
    hashedPasswordFile = config.age.secrets.secret1.path;
  };

  # Authelia gebruikers configuratie
  # Genereer password hash met: authelia crypto hash generate argon2 --password 'jouwwachtwoord'
  # Zie modules/authelia-users-README.md voor meer informatie
  
  nix.settings.trusted-public-keys= [
    "cache-key:XR6zauyKza9AMuNDgp7eo91xxCpXaU4D8SKvZw/Mu0Q="
    "wazuh.cachix.org-1:NflEnqc62gXNPSzRtdOmuzDyfGK7yrTc6C2znraX3B8="
  ];
  nix.settings.substituters = [ "https://wazuh.cachix.org" ];

  nix.settings.trusted-users = [
  "root"
  "wtoorren"
  "@wheel"
];

nixpkgs.config.permittedInsecurePackages = [
    "qtwebkit-5.212.0-alpha"
  ];


## SAMBA START
services.samba = {
  enable = true;
  openFirewall = true;
  settings = {
      global = {
      "workgroup" = "WORKGROUP";
      "server string" = "malandro";
      "netbios name" = "malandro";
      "security" = "user";
      #"use sendfile" = "yes";
      #"max protocol" = "smb2";
      # note: localhost is the ipv6 localhost ::1
      "hosts allow" = "192.168.2. 127.0.0.1 localhost";
      "hosts deny" = "0.0.0.0/0";
      "guest account" = "nobody";
      "map to guest" = "bad user";
    };
      "private" = {
      "path" = "/data/backup";
      "browseable" = "yes";
      "read only" = "no";
      "guest ok" = "no";
      "create mask" = "0644";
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
# Geen Secure Boot db/dbx-updates: die veranderen PCR 7, waaraan de LUKS-TPM2-
# sleutel gebonden is, waardoor de automatische unlock breekt (2026-10-16:
# `update-system update` → UEFI CA 2023 + dbx 20260402). Secure Boot staat uit
# op malandro, dus deze updates leveren hier niets op.
services.fwupd.daemonSettings.DisabledPlugins = [ "uefi_db" "uefi_dbx" ];
#services.xscreensaver = {
#  enable = true;
#};
services.xscreensaver = {
  enable = true;
};

#systemd.services."restart-network-on-sleep" = {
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

services.authelia.users = [
  # Privileged admin-account, gescheiden van dagelijks gebruik. Komt bij de
  # infra/ops/monitoring/netwerk-diensten + is Grafana-Admin (grafana-admins) +
  # Paperless-superuser (runtime, DB). Zie openspec/changes/best-practice-authelia-rbac.
  {
    username = "wouteradmin";
    displayname = "Wouter van der Toorren (admin)";
    email = "wouteradmin@toorren.net";
    groups = [ "monitoring" "network" "operations" "office" "grafana-admins" ];
    disabled = false;
  }
  # Dagelijks account -- sinds 2026-10-20 weer met dezelfde admin-groepen als
  # wouteradmin (monitoring/network/operations/grafana-admins).
  {
    username = "wouter";
    displayname = "Wouter van der Toorren";
    email = "wouter@toorren.net";
    groups = [ "monitoring" "network" "operations" "office" "linny" "personal-wouter" "grafana-admins" "invoiceplane" ];
    disabled = false;
  }
  {
    username = "wouteruser";
    displayname = "WouteruseR van der Toorren";
    email = "wouteruser@toorren.net";
    groups = [ "office" "linny" ];
    disabled = false;
  }
  # Wereld van Begrip: alleen InvoicePlane (invoices.wereldvanbegrip.nl)
  {
    username = "maaike";
    displayname = "Maaike van der Toorren";
    email = "maaike@wereldvanbegrip.nl";
    groups = [ "invoiceplane" ];
    disabled = false;
  }
];



}
