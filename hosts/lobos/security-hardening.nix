{ config, lib, pkgs, ... }:

# Beveiligingsbaseline voor lobos.
#
# Herkomst: OpenSpec change `harden-lobos-lynis`. Alle waarden hieronder zijn
# gekozen op basis van een lynis-audit (3.1.7) die op 2026-09-14 een
# hardening_index van 64 gaf (158/244 punten). Zie design.md van die change
# voor de onderbouwing per sleutel. Aangevuld met de audit- en sysctl-hardening
# uit de Wazuh SCA-scan (CIS Distribution Independent Linux v2.0.0, scan
# 784150831).

let
  # Eén bron voor zowel de geladen regels (security.audit.rules) als het
  # rules.d-bestand dat SCA-tooling op schijf verwacht. Paden die op NixOS niet
  # bestaan (/etc/gshadow, /etc/security/opasswd, /etc/pam.conf,
  # /etc/sudoers.d, /sbin/insmod, /var/run/faillock, ...) staan er bewust niet
  # in: auditctl weigert watches op niet-bestaande paden.
  auditRules = [
    ## Identiteit en sudo
    "-w /etc/passwd -p wa -k identity"
    "-w /etc/shadow -p wa -k identity"
    "-w /etc/group -p wa -k identity"
    "-w /etc/nsswitch.conf -p wa -k identity"
    "-w /etc/pam.d -p wa -k identity"
    "-w /etc/sudoers -p wa -k scope"

    ## Datum- en tijdbepaling
    "-a always,exit -F arch=b64 -S adjtimex,settimeofday -k time-change"
    "-a always,exit -F arch=b32 -S adjtimex,settimeofday,stime -k time-change"
    "-a always,exit -F arch=b64 -S clock_settime -F a0=0x0 -k time-change"
    "-a always,exit -F arch=b32 -S clock_settime -F a0=0x0 -k time-change"
    "-w /etc/localtime -p wa -k time-change"

    ## Laden en ontladen van kernelmodules
    "-a always,exit -F arch=b64 -S init_module,finit_module,delete_module -k modules"
    "-a always,exit -F arch=b32 -S init_module,finit_module,delete_module -k modules"

    ## DAC-permissiewijzigingen
    "-a always,exit -F arch=b64 -S chmod,fchmod,fchmodat -F auid>=1000 -F auid!=unset -F uid!=0 -k perm_mod"
    "-a always,exit -F arch=b32 -S chmod,fchmod,fchmodat -F auid>=1000 -F auid!=unset -F uid!=0 -k perm_mod"
    "-a always,exit -F arch=b64 -S chown,fchown,lchown,fchownat -F auid>=1000 -F auid!=unset -F uid!=0 -k perm_mod"
    "-a always,exit -F arch=b32 -S chown,fchown,lchown,fchownat -F auid>=1000 -F auid!=unset -F uid!=0 -k perm_mod"
    "-a always,exit -F arch=b64 -S setxattr,lsetxattr,fsetxattr,removexattr,lremovexattr,fremovexattr -F auid>=1000 -F auid!=unset -F uid!=0 -k perm_mod"
    "-a always,exit -F arch=b32 -S setxattr,lsetxattr,fsetxattr,removexattr,lremovexattr,fremovexattr -F auid>=1000 -F auid!=unset -F uid!=0 -k perm_mod"

    ## Mislukte bestandstoegang
    "-a always,exit -F arch=b64 -S creat,open,openat,truncate,ftruncate -F exit=-EACCES -F auid>=1000 -F auid!=unset -F uid!=0 -k access"
    "-a always,exit -F arch=b32 -S creat,open,openat,truncate,ftruncate -F exit=-EACCES -F auid>=1000 -F auid!=unset -F uid!=0 -k access"
    "-a always,exit -F arch=b64 -S creat,open,openat,truncate,ftruncate -F exit=-EPERM -F auid>=1000 -F auid!=unset -F uid!=0 -k access"
    "-a always,exit -F arch=b32 -S creat,open,openat,truncate,ftruncate -F exit=-EPERM -F auid>=1000 -F auid!=unset -F uid!=0 -k access"

    ## Mounts, verwijderen, login en sessies
    "-a always,exit -F arch=b64 -S mount -F auid>=1000 -F auid!=unset -F uid!=0 -k mounts"
    "-a always,exit -F arch=b32 -S mount -F auid>=1000 -F auid!=unset -F uid!=0 -k mounts"
    "-a always,exit -F arch=b64 -S unlink,unlinkat,rename,renameat -F auid>=1000 -F auid!=unset -F uid!=0 -k delete"
    "-a always,exit -F arch=b32 -S unlink,unlinkat,rename,renameat -F auid>=1000 -F auid!=unset -F uid!=0 -k delete"
    "-w /var/log/lastlog -p wa -k logins"
    "-w /var/log/btmp -p wa -k logins"
    "-w /var/log/wtmp -p wa -k session"
    "-w /var/run/utmp -p wa -k session"
  ];
in
{
  ## ------------------------------------------------------------------
  ## Firewall-zichtbaarheid (lynis FIRE-4536 / FIRE-4590)
  ## ------------------------------------------------------------------
  # De firewall op lobos draait al (`networking.firewall.enable = true` in
  # configuration.nix) en de kernel gebruikt nftables: `nf_tables` is geladen
  # en `iptables` is de nf_tables-variant. Audittooling kon dat alleen niet
  # vaststellen, omdat het `nft`-binary niet in PATH stond:
  #
  #   FIRE-4502  grept /proc/config.gz naar CONFIG_IP_NF_IPTABLES; NixOS bouwt
  #              dat als module, niet builtin  -> iptables-tests overgeslagen
  #   FIRE-4536  vereist `nft` in PATH als preconditie -> overgeslagen
  #   FIRE-4590  concludeert daardoor "geen firewall actief"
  #
  # Dit pakket maakt het meetinstrument beschikbaar. Het verandert NIETS aan
  # welk verkeer wordt toegelaten of geblokkeerd.
  #
  # Wazuh SCA-controles die `iptables -L`-policies inspecteren (default deny,
  # loopback, IPv6) zijn op NixOS eveneens niet representatief: de firewall
  # draait als nftables-hook (`nft list ruleset` toont nixos-fw), niet als
  # iptables filter-chain met policy DROP. Bewuste NixOS-afwijking; de
  # firewall zelf blijft ongewijzigd.
  environment.systemPackages = with pkgs; [
    nftables
  ];

  ## ------------------------------------------------------------------
  ## Ongebruikte kernelmodules/filesystems blokkeren (SCA 1.1.1.x / 3.4.x)
  ## ------------------------------------------------------------------
  # Alleen modules die op lobos niet nodig zijn. Bewust NIET geblokkeerd:
  # - usb_storage: USB-opslag is nodig op deze workstation
  # - vfat/FAT: EFI-/bootpartitie en USB-sticks gebruiken FAT; bovendien
  #   gebruikt de SCA-check /sbin/modprobe (bestaat niet op NixOS)
  # - squashfs: Flatpak (services.flatpak.enable) gebruikt squashfs
  # - Wi-Fi (ath11k/mt7921e): laptop heeft Wi-Fi nodig
  # De SCA-checks verwachten "install <module> /bin/false" (blacklist alleen
  # laat modprobe -n -v nog steeds insmod tonen).
  boot.extraModprobeConfig = ''
    install cramfs /bin/false
    install freevxfs /bin/false
    install hfs /bin/false
    install hfsplus /bin/false
    install jffs2 /bin/false
    install dccp /bin/false
    install sctp /bin/false
    install rds /bin/false
    install tipc /bin/false
  '';

  ## ------------------------------------------------------------------
  ## Wachtwoordbeleid (CIS 5.4.1.x / Wazuh SCA)
  ## ------------------------------------------------------------------
  # Geldt voor nieuwe accounts en als default voor useradd; bestaande
  # gebruiker wtoorren krijgt dezelfde waarden via chage (zie bean nixos-0knf).
  security.loginDefs.settings = {
    PASS_MAX_DAYS = 365;
    PASS_MIN_DAYS = 7;
    PASS_WARN_AGE = 7;
  };

  # /etc/default/useradd wordt door shadow.nix zonder INACTIVE gegenereerd;
  # override met INACTIVE=30 voor de SCA-check `useradd -D`.
  environment.etc."default/useradd" = lib.mkForce {
    text = ''
      GROUP=100
      HOME=${config.users.defaultUserHome}
      SHELL=/run/current-system/sw/bin/zsh
      INACTIVE=30
    '';
  };

  ## ------------------------------------------------------------------
  ## su beperken tot wheel (CIS 5.6 / SCA 36169)
  ## ------------------------------------------------------------------
  # rootok sufficient blijft ervoor staan, dus root kan altijd su'en;
  # gewone gebruikers alleen als ze in wheel zitten (nu wtoorren).
  security.pam.services.su.requireWheel = true;

  ## ------------------------------------------------------------------
  ## Bewuste uitzonderingen voor SCA-checks (bean nixos-uuga)
  ## ------------------------------------------------------------------
  # - X Window System (SCA "which Xorg"): Xorg is aanwezig voor o.a.
  #   DisplayLink/het X11-pad (services.xserver.enable); Wayland/Xwayland
  #   draaien daarnaast. Werkstation-uitzondering, niet verwijderd.
  # - xinetd: niet geinstalleerd/actief. De SCA-check (id 36056) is in de
  #   policy echter verkeerd bedraad: hij test met condition=none op
  #   `systemctl is-enabled systemd-timesyncd.service` en faalt daardoor
  #   omdat NixOS systemd-timesyncd gebruikt voor tijdsynchronisatie.
  # - Wi-Fi: radio wordt via hosts/lobos/wifi-cable-switch.nix uitgezet zodra
  #   ethernet actief is, maar moet aan kunnen als er geen kabel ligt.
  #   WWAN-radio staat uit (nmcli radio wwan off; geen WWAN-modem aanwezig).

  ## ------------------------------------------------------------------
  ## Audit-regels en auditd-configuratie (Wazuh SCA 4.1.5–4.1.18)
  ## ------------------------------------------------------------------
  # `security.auditd.enable = true` staat in configuration.nix en zet
  # `security.audit.enable` op mkDefault true. Zonder regels draaide de daemon
  # echter met een lege ruleset: wel de overhead, geen opbrengst.
  #
  # Uitgebreid naar de CIS-categorieën: tijd, identiteit/sudo, modules,
  # DAC-permissies, file deletion, mounts, login/sessies, mislukte toegang.
  # Bewust gehouden op bestaande NixOS-paden; zie `auditRules` hierboven.
  security.audit.rules = auditRules;

  # SCA controleert ook op een .rules-bestand onder /etc/audit/rules.d; NixOS
  # laadt de regels zelf via audit-rules-nixos uit de store. Zelfde bron.
  environment.etc."audit/rules.d/audit.rules".text =
    lib.concatStringsSep "\n" auditRules + "\n";

  security.auditd.settings = {
    # 50 MiB per auditlog; nooit automatisch oude logs verwijderen.
    max_log_file = 50;
    max_log_file_action = "keep_logs";

    # Bij weinig ruimte mailen en bij de laatste grens stoppen met loggen.
    space_left_action = "email";
    action_mail_acct = "root";
    admin_space_left_action = "halt";
  };

  ## ------------------------------------------------------------------
  ## Kernelparameters (lynis KRNL-6000)
  ## ------------------------------------------------------------------
  # Twaalf van de zeventien afwijkingen uit het lynis-scanprofiel. De vijf
  # overige staan hieronder toegelicht en worden BEWUST niet gezet.
  boot.kernel.sysctl = {
    # Bestandsbescherming in gedeelde directories (/tmp): voorkomt dat een
    # proces via een aangemaakte FIFO of regulier bestand een ander proces
    # laat schrijven naar iets wat het niet verwacht.
    "fs.protected_fifos" = 2;
    "fs.protected_regular" = 2;

    # Geen core dumps van setuid-programma's -- die kunnen geheime inhoud
    # (sleutels, hashes) op schijf achterlaten.
    "fs.suid_dumpable" = 0;

    # Geen automatisch laden van TTY line disciplines; historisch een bron
    # van lokale privilege-escalatie.
    "dev.tty.ldisc_autoload" = 0;

    # Kernel-pointers volledig verbergen. Merkbaar effect: niet-root
    # profiling-tooling (perf) ziet geen kerneladressen meer.
    "kernel.kptr_restrict" = 2;

    # Hardening van de BPF JIT-compiler tegen JIT-spraying.
    "net.core.bpf_jit_harden" = 2;

    # Pakketten met een onmogelijk bronadres loggen.
    "net.ipv4.conf.all.log_martians" = 1;
    "net.ipv4.conf.default.log_martians" = 1;

    # ICMP-redirects: niet versturen en niet accepteren. Een werkstation
    # hoort geen router te spelen en hoeft geen routewijzigingen van het
    # netwerk aan te nemen.
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;

    # Secure ICMP-redirects (alleen van bekende gateways) eveneens weigeren
    # (CIS 3.2.3; Wazuh SCA rule 36086).
    "net.ipv4.conf.all.secure_redirects" = 0;
    "net.ipv4.conf.default.secure_redirects" = 0;

    # IPv6-routeradvertenties niet accepteren (CIS 3.2.9; SCA rule 36092).
    # Lobos heeft geen global IPv6-adres/route, dus dit breekt geen bestaande
    # IPv6-connectiviteit.
    "net.ipv6.conf.all.accept_ra" = 0;
    "net.ipv6.conf.default.accept_ra" = 0;

    ## ----------------------------------------------------------------
    ## BEWUST NIET GEZET -- niet "vergeten", niet alsnog toevoegen
    ## ----------------------------------------------------------------
    #
    # "kernel.modules_disabled" = 1;
    #   Blokkeert het laden EN ontladen van kernelmodules tot de volgende
    #   reboot. Een eventuele ath11k_pci-reload na resume (de oude, inmiddels
    #   verwijderde power-management.nix) zou stukgaan, en ook
    #   `nixos-rebuild switch` kan modules nodig hebben.
    #
    # "net.ipv4.ip_forward" = 0 / "net.ipv4.conf.all.forwarding" = 0;
    #   Breekt Docker-containernetwerk. De huidige waarde 1 is niet per
    #   ongeluk: Docker zet die zelf. CIS 3.1.1 / SCA rule 36082 blijft
    #   daarom bewust open (gedocumenteerde uitzondering).
    #
    # "kernel.sysrq" = 0;
    #   Kost je Alt+SysRq (REISUB). Op een laptop met een gedocumenteerde
    #   suspend/S0ix-geschiedenis is een noodklep om een hangende machine
    #   netjes te syncen en rebooten meer waard dan een auditpunt.
    #
    # "net.ipv4.conf.all.rp_filter" = 1 (en default = 1);
    #   Strict reverse-path-filtering bijt met VPN-verkeer en asymmetrische
    #   routes. Kan later alsnog, maar hoort een bewuste netwerkkeuze te zijn.
    #   CIS 3.2.7 / SCA rule 36090 blijft daarom bewust open.
    #
    # "kernel.unprivileged_bpf_disabled" = 1;
    #   Staat op 2, het scanprofiel wil exact 1. Waarde 2 is in de praktijk
    #   niet zwakker; dit zou een cosmetisch auditpunt zijn, geen verbetering.
  };
}
