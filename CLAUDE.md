# Claude Code Werkdocument - torreirow-nixos

**Laatst bijgewerkt:** 2026-10-16

> Dit bestand wordt elke sessie volledig geladen en blijft daarom bewust kort. De details per
> onderwerp staan in `docs/` en worden **on-demand** gelezen zodra je over dat onderwerp nadenkt
> (zie de index hieronder). Bij nieuw substantieel sessiewerk: schrijf de uitwerking in het
> passende `docs/`-bestand (of maak een nieuw bestand + indexregel), niet in dit bestand.

## Contextbestanden (lees on-demand)

- **Vragen over USB dongle, Zigbee dongle, DSMR adapter, `/dev/zigbee`, `/dev/dsmr` of ttyUSB-poorten die verwisselen** → lees `docs/usb-dongles.md`
- **Vragen over Magister, de agenda-sync, het token/refresh-token, `magister-sync.service`, `token.json`, iCal-feeds op `agenda.toorren.net` of opnieuw inloggen** → lees `docs/magister.md`
- **Vragen over Torrlinny, `linny.toorren.net`, de notities-web, `torrlinny-build.service`, de Hugo/Pagefind-overlay of de deploy key** → lees `docs/torrlinny.md`
- **Vragen over linny-mcp, `linny-mcp.toorren.net`, het notitieboek als MCP-server voor Claude, de publieke schrijfroute/`publicWrite`, `status: agent-draft`/quarantine, de bearer-tokens of waarom er twee corpus-werkmappen zijn** → lees `docs/linny-mcp.md`
- **Vragen over de Vaultwarden restore-test, `vaultwarden-restoretest.sh`, `--rbw`/`--destroy`, de wegwerp-container op poort 8199 of de rbw-crypto-test** → lees `docs/vaultwarden-restore-test.md`
- **Vragen over de reMarkable, `remarkable-sync`, `10.11.99.1`, de USB-webinterface van xochitl, `.rm`-bestanden, `error -71` op USB of PDF-export naar Nextcloud** → lees `docs/remarkable.md`
- **Vragen over het opnemen van een meeting, `meetrec`, `~/Meetings`, de twee sporen (`anderen`/`ik`), `stream.capture.sink`, de Opus-encoding of het whisper-transcript** → lees `home/module/meeting-record/README.md`
- **Vragen over de HA-recorder, welke entities wel/niet bewaard worden, retentie/`purge_keep_days` of neerslag/plantwater-opslag** → lees `docs/homeassistant-data-retention.md`
- **Vragen over de HA→Prometheus-export, `include_domains`, metricnamen of waarom een entity niet in Prometheus staat** → lees `docs/homeassistant-prometheus-setup.md`
- **Vragen over opstarten na een stroomstoring, de volgorde van diensten of handmatig herstel** → lees `docs/na-stroomstoring.md`
- **Vragen over hyprlock, de vingerafdruk-unlock op lobos, `fprintAuth`, de claim-retry-patch (PR #1049) of de roterende lock-teksten** → lees `docs/hyprlock-fingerprint.md`
- **Vragen over IT-Tools, `ittools.toorren.net`, het eigen sharevb-fork image, container-poort 8085 of figlet-fonts** → lees `docs/ittools.md`
- **Vragen over Authelia RBAC, `access_control`, de groepen (monitoring/network/operations/office/linny), de gescheiden accounts (wouteradmin/wouter/wouteruser) of Grafana-via-OIDC (de vier 'Viewer i.p.v. Admin'-valkuilen)** → lees `docs/authelia-rbac.md`
- **Vragen over de neerslag-indicator, het Temperatuur/Vocht-dashboard, het Weerstation Ermelo-dashboard, Buienradar in HA, de lokale regensensor (`binary_sensor.regensensor_regent`), het dauwpunt of `sensor.neerslag_indicator`** → lees `docs/neerslag-indicator.md`
- **Vragen over lynis-hardening op lobos, de hardening-index, `security-hardening.nix`, auditregels of sysctls** → lees `docs/lynis-hardening-lobos.md`
- **Vragen over trage/vastlopende sessies tijdens een `nix build`/`nixos-rebuild`, de nix-daemon-throttling (SCHED_IDLE), `max-jobs`/`cores` of de eval-fase-alias** → lees `docs/nix-build-throttling.md`
- **Vragen over de rustic S3-backup, `rustic-backup.service/.timer`, de pg/mariadb/vaultwarden-dumps, het repo-wachtwoord of de backup-manifest** → lees `docs/rustic-s3-backup.md`
- **Vragen over HA-automations die buiten de repo leven (aircraft-monitor/`/aircraft`, geurhal/WC, centrale afzuiging, woon-werk-melding, aankomst met de auto/`zone.home`, Telegram-meldingen), timer `restore: true` of de `.storage` stop-edit-start-werkwijze** → lees `docs/ha-automations.md`
- **Vragen over msmtp, mail versturen via SES, of waarom een agenix-secret niet op `/run/secrets/<naam>` verschijnt (`path` vereist)** → lees `docs/msmtp-agenix.md`
- **Vragen over de speedtest, `ookla_speedtest`, `sensor.speedtest_*`, `SpeedtestStale`/`InternetKapot` of waarom de speedtest-metrics een device_class-customize nodig hebben** → lees `docs/speedtest.md`
- **Vragen over de plantwater-sensor (vrouwentong), `sensor.plantwater_*`, de droog-drempel, de Helpers-view/achterdeurkaart in HA, het Grafana-dashboard `plantwater` of de `Plantwater*`-alerts** → lees `docs/plantwater.md`
- **Vragen over InvoicePlane, `invoices.toorren.net`, de OCI-container op poort 8092 of de `.htaccess`-workaround** → lees `docs/invoiceplane.md`
- **Vragen over suspend/standby op lobos, S0ix/s2idle vs S3, de (verwijderde) `power-management.nix`, de resume-services of de ath11k_pci-wifi-hack** → lees `docs/power-management-lobos.md`
- **Vragen over de CV-sites (wouter-resume, cv-jolijn, noraly), de Cap-downloadbroker (`cv-download*`, `/download`, `toorren.cvDownload`), PDF's die 404/403 geven, Anubis voor de CV's, `release.sh` van de CV-repo's of noraly (voorheen Cloudflare Pages)** → lees `docs/cv-sites.md`
- **Vragen over het inlogscherm op lobos, greetd, ReGreet/tuigreet, waarom inloggen zonder vingerafdruk gaat (keyring), welke sessies de greeter toont, ReGreet over twee schermen/`wlr-randr` in cage of waarom een switch de greeter niet vernieuwt** → lees `docs/login-greeter.md`
- **Vragen over de Hyprland-config op lobos, `hyprland.lua`/Lua-config, `home/hyprland/lib.nix`, `hyprctl dispatch`/`eval` in scripts, `hypr-lua`, de verify-check, "autogenerated config" of een uwsm-sessie die meteen na inloggen stopt** → lees `docs/hyprland-lua.md`
- **Vragen over Qt/Wayland/GNOME op lobos, `QT_QPA_PLATFORM`, Electron op Wayland, `gnome-wayland.nix`, de Super+L-keybinding, MuseScore of Strawberry (muziekspeler/radiostreams)** → lees `docs/qt-wayland-gnome.md`
- **Vragen over de ATAG One-ketel, pendelen/branderstarts, `climate.atag_one`, `temperatuurinvloed`, nachtverlaging of het `atag-boiler`-dashboard** → lees `docs/atag-ketel.md`
- **Vragen over fail2ban op malandro, `modules/fail2ban.nix`, de jails of de NixOS 25.11-opties die niet op top-level bestaan** → lees `docs/fail2ban.md`
- **Vragen over Vikunja-webhooks naar Signal, `vikunja-signal.service`, poort 8100, herinneringen/verlopen taken via Signal of het webhook-geheim** → lees `docs/vikunja-signal.md`
- **Vragen over het Server Health Monitoring-dashboard, Last Boot Time, de fastfetch-systeeminfo (`fastfetch-textfile.service`, `node_fastfetch_info`), "Reboot REQUIRED" of een onverklaarde stijging in CPU/temperatuur** → lees `docs/server-health.md`
- **Vragen over Paperless (`docs.toorren.net`), de oci-containers `paperless-webserver`/`paperless-broker`, het `paperless`-netwerk (172.18.0.0/16), de herstart-lus na de reboot van 17 okt of de compose-restanten** → lees `docs/paperless.md`
- **Vragen over File Drop, `eghupload.toorren.net`, de Go-dienst `filedrop` (Cap-captcha, naam/e-mail verplicht, Signal-melding), de Nextcloud-share van `nxceghmedia`/`eghuploads`, het vervangen van share-token/Cap-sleutel of de huisstijl (Blenda Script, Letter Gothic alleen op malandro, hero-achtergrond)** → lees `docs/filedrop.md`
- **Vragen over Umami, `stats.toorren.net`, bezoekersaantallen/land/stad van de websites, het meetscript (`s.js`, `sub_filter`, `trackedSites`), de website-ID's of de Cloudflare-sites (noraly, devos, recepten, stichtingwittevelden)** → lees `docs/umami.md`
- **Vragen over OwnSteps, `reis.toorren.net`, de reisblog/Polarsteps-vervanger, `ownsteps-env.age` of waarom er geen Authelia voor staat** → lees `docs/ownsteps.md`
- **Vragen over mpenzi (laptop van Maaike), de Nebula-mesh (`modules/nebula.nix`, 10.77.0.0/24, lighthouse malandro), RustDesk via het Nebula-IP, de Plasma-defaults in `/etc/xdg` of deployen met `--target-host wtoorren@mpenzi`** → lees `docs/mpenzi.md`
- **Vragen over het wtoorren-admin-profiel, `toorren.admin.*`, `wtoorren@admin`/nixhost, Wouters shell op mpenzi, de bmc-config met `tmux load-buffer`/OSC 52, waarom AWS-wrappers ontbreken zonder `~/.aws/credentials` of waarom malandro het profiel (nog) niet heeft** → lees `docs/wtoorren-admin.md`
- **Vragen over de app-standaarden van Maaike op mpenzi, `herstel-app`, `toorren.maaike.*`, de seeds (Nextcloud/Bitwarden/ZapZap/SMPlayer), `spotify-maaike.age`, de Firefox/Chrome-extensiepolicies of `scripts/vastleggen-app-defaults.sh`** → lees `docs/maaike-app-defaults.md`
- **Een nieuwe eindgebruikers-laptop toevoegen (zoals mpenzi): installeren, eerste deploy vanaf lobos, Nebula-certificaat tekenen met de CA uit Vaultwarden, `sysadmin` weghalen, of de valkuilen (`command nixos-rebuild`, `ragenx -e` via stdin)** → lees `docs/nieuwe-laptop.md`
- **Vragen over de podcast op mpenzi, de twee NZXT Capsule-microfoons, `podrec`, "Podcast (2 mics)"/`podcast-2mics`, de poortindeling (`toorren.podcast`), Audacity-opname in twee sporen of noise gate/nabewerking** → lees `docs/podcast-mpenzi.md`
- **Vragen over Immich, `photos.toorren.net`, de telefoon-fotobackup, het JuiceFS-volume `immich` (`/data/juicefs-immich`, prefix `immich/`), de Authelia-OIDC-client `immich`, API-sleutels voor MarkMySteps/OwnSteps, de ML-dienst op lobos (`modules/immich-ml.nix`, poort 3003 via Nebula), VAAPI-videotranscode met de nv12-patch of waarom Immich uit unstable komt** → lees `docs/immich.md`
- **Vragen over de meet-upfoto's op cckafe.com, het album `meetup-<slug>`, `cckafe-photos.service`, waarom de foto's in `/var/lib/cckafe-photos` staan en niet in de webroot, of waarom de dienst zelf verkleint naar 1200px WebP** → lees `docs/cckafe-photos.md`
- **Vragen over AI-crawlers weren, `ai-blocklist.service/.timer/.path`, `$ai_bot`, de gegenereerde robots.txt per site (`/var/lib/ai-blocklist`), noindex van boaz/cv-jolijn of een bot die onterecht 403 krijgt** → lees `docs/ai-blocklist.md`
- **Vragen over Diun, meldingen over nieuwe container-images, `diun.service`, de `diun.*`-labels of waarom een gepinde tag geen melding geeft** → lees `docs/diun.md`
- **Vragen over de Dindoa-wedstrijdagenda, `toorren.net/dindoa`, `dindoa-j4.service/.timer`, de flake-input `dindoa`, de foutmail of het Google Apps Script dat de feed in de eigen agenda zet** → lees `docs/dindoa.md`
- **Vragen over FreshRSS, `feeds.toorren.net`, de security-feeds/OPML, de streams (Mijn stack/Kritiek/NGINX), de Google Reader-API voor Readrops, het API-wachtwoord of HTTP/2 dat uit staat op malandro** → lees `docs/freshrss.md`
- **Vragen over de bureaubladachtergrond op lobos, de wallpaper-rotatie, wayle's `[wallpaper]`-blok, awww/`awww-daemon`, de map `~/Pictures/_backgrounds/biblical` of het (verwijderde) hyprpaper** → lees `docs/wallpaper-rotatie.md`
- **Vragen over de Samsung-airco's (werkkamer/slaapkamer zolder), LocalThings, de SmartThings-integratie/het betaalde Developer Plan, `climate.airco_*_zolder` of de airco-IP's `.120`/`.121`** → lees `docs/samsung-airco-localthings.md`
- **Vragen over vuln-radar, `vulns.toorren.net`, het asset-schema, versiematching, Debian/Ubuntu/NVD/KEV-bronnen, de onbekend-telling of het toevoegen van een klant** → lees `docs/vuln-radar.md`

## Meetprincipe bij periodiek werk met geplande downtime

Meet het **resultaat**, niet de storing. Een melding per mislukte run vraagt om het onderscheiden
van oorzaken (geen netwerk / dienst uit / echt stuk) en is daardoor duur en broos. De vraag "is dit
werk de afgelopen N uur überhaupt geslaagd?" is zonder enige oorzaakkennis te beantwoorden.

Concreet bewijs waarom dat onderscheid duur is: op 2026-09-17 faalde de Nextcloud-sync twee keer
kort na elkaar met twee verschillende oorzaken — een DNS-fout omdat lobos zelf nog geen netwerk
had, en een `502 Bad Gateway` omdat de nginx vóór Nextcloud wél draaide maar de backend niet. Let
op dat tweede geval: **een reverse proxy antwoordt ook als de dienst erachter plat ligt**, dus een
poort- of ping-probe zegt ten onrechte "beschikbaar". Toets op inhoud (`status.php` → `installed`,
`maintenance`), niet op een statuscode.

## Systeem Informatie

### Lobos (ThinkPad, AMD Ryzen 7 PRO 7840U)
- **OS:** NixOS 26.05
- **Desktop:** Hyprland (voorheen GNOME 49.2 Wayland — zie `docs/qt-wayland-gnome.md` voor die historie)
- **Display:** Dual monitor (eDP-1 1920x1200 + DVI-I-1 1920x1080)
- **Muziekspeler:** Strawberry
- **Suspend:** ALLEEN S0ix/s2idle (geen S3 deep sleep) — zie `docs/power-management-lobos.md`

### Malandro (Server)
- **OS:** NixOS 26.05
- **Services:** Nginx, Home Assistant, Grafana, Paperless, Vaultwarden, Gitea, Authelia, fail2ban

## Veelgebruikte commando's

Per-onderwerp commando-cheatsheets staan in de bijbehorende `docs/`-bestanden (power, fail2ban,
Strawberry, Qt/Wayland). De basis:

```bash
# NixOS rebuild — lobos
sudo nixos-rebuild switch --flake .#lobos
# NixOS rebuild — malandro (remote)
sudo nixos-rebuild switch --flake .#malandro
# Debug / dry-run
sudo nixos-rebuild switch --flake .#malandro --show-trace
sudo nixos-rebuild dry-build --flake .#malandro
# Home-manager (lobos)
home-manager switch --flake .#wtoorren@linuxdesktop --extra-experimental-features nix-command -b backup-$(date +%s) --impure

# Git
git status
git diff --staged
git log --oneline -10
```

## File Locations

### Config bestanden
- **Lobos:** `hosts/lobos/`
  - `configuration.nix` - Main config
  - `gnome-wayland.nix` - GNOME/Wayland settings (historie, zie `docs/qt-wayland-gnome.md`)
  - `programs.nix` - Packages (GEBRUIKT)
- **Malandro:** `hosts/malandro/`
  - `configuration.nix` - Main config
  - `programs.nix` - Packages

### Modules
- `modules/fail2ban.nix` - Fail2ban configuratie (zie `docs/fail2ban.md`)
- `modules/monitoring/` - Grafana/Prometheus
- `modules/nginx.nix` - Nginx config
- Zie `hosts/malandro/configuration.nix` imports voor volledige lijst
