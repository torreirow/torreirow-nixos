# Changelog

All notable changes to this NixOS configuration.

Format based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## NEXT VERSION

### Changed
- **linny-mcp gaat op lobos rechtstreeks over nebula i.p.v. door een ssh-tunnel** (`modules/linny-mcp.nix`,
  `modules/nebula.nix`, `home/module/opencode.nix`, `home/linux-desktop.nix`). De tunnel
  (`services.linny-mcp-tunnel`) hing aan de rbw-agent en viel stil zodra de vault lockte
  (`lock_timeout: 7200`) — `Load key ...: invalid format` + `Permission denied`, in een
  herstart-lus. Nu: `listenAddress = "10.77.0.1"` op malandro (nieuwe optie, default loopback),
  nginx' `proxyPass` volgt dat adres, en `firewall.inbound` in de nebula-mesh opent `8096/tcp`
  alleen voor `lobos`. De SDK-bescherming tegen DNS-rebinding vervalt daarmee (listener is niet
  meer loopback); het bearer-token blijft het slot. De unit ordent nu op `nebula@toorren.service`,
  anders faalt de bind bij boot met EADDRNOTAVAIL en blijft de unit in `failed` staan.

### Fixed
- **it-tools bleef zichzelf herladen, vooral bij typen in de zoekbalk** (`modules/ittools.nix`).
  De SPA draait achter een service worker en laadt ~460 tool- en icoonchunks lazy. Zodra de
  Authelia-sessie wegvalt (`inactivity = 5m`), gaf `auth_request` op elke chunk een 401 → 302
  naar de portal. De service worker cachete dat HTML-antwoord onder de `.js`-URL
  (`CacheFirst`, `statuses: [0, 200]`), de dynamische import mislukte en de app antwoordt daarop
  met `window.location.reload()`: een refresh-lus die ook na opnieuw inloggen bleef, omdat de
  vergiftigde cache bleef staan. De statische build-output (`/assets/`, `/sw.js`,
  `workbox-*.js`, favicons, de JSON/markdown-config en `/figlet-fonts/`) valt nu buiten
  `auth_request`; de documenten zelf blijven achter Authelia. `sw.js` krijgt
  `Cache-Control: no-store`. Een browser die de lus al had, moet één keer zijn site-data voor
  `ittools.toorren.net` wissen.
- **solidtime-queue en -scheduler stonden permanent op "unhealthy"** (`modules/solidtime.nix`).
  De healthcheck in het image test Caddy's metrics-poort 2019, die alleen de http-container
  draait; de worker en scheduler kregen daardoor elke 30 seconden een fail. Beide hebben nu
  een eigen healthcheck op het supervisor-proces (`worker_0` resp. `scheduler_0`), met een
  gedeelde `commonExtra` voor netwerk en host-gateway.
- **Immich 502 na een rebuild: JuiceFS-mount herstelt van een kapotte FUSE-mount**
  (`modules/juicefs-immich.nix`, `modules/immich.nix`). Een mislukte umount liet
  `/data/juicefs-immich` achter als "Transport endpoint is not connected"; een volgende start
  kon niet meer direct mounten en viel terug op `fusermount`, dat buiten de minimale
  systemd-PATH staat (`/bin/fusermount: no such file`) — een herstart-lus en 502 op
  `photos.toorren.net`. De unit ruimt nu bij de start een kapotte mount lazy op, gebruikt bij
  het stoppen een lazy umount als fallback en heeft `fuse3` in de PATH. Immich heeft
  `PartOf=juicefs-immich.service`, zodat een mount-restart Immich mee herstart.

### Changed
- **CV-sites: PDF-download alleen via de Cap-broker, noraly naar malandro**
  (`modules/cv-download.nix`, `modules/nginx-noraly.nix`, `modules/nginx-cv-jolijn.nix`).
  - De downloadbroker is generiek, met één instantie per site.
  - wouter-resume, cv-jolijn en noraly leveren hun CV-PDF alleen na een server-side
    geverifieerd Cap-token. Het directe PDF-pad geeft 404.
  - noraly.toorren.net verhuist van Cloudflare Pages naar malandro, achter Anubis. Zie
    `docs/cv-sites.md`.
- **Container-images bijgewerkt (Diun-signalen van 2026-12-03)** (`modules/cap.nix`,
  `modules/docseal.nix`). Tag-gebaseerd (pull + restart): bentopdf 1.31.9, wallos 5.13.0,
  signal-cli, valkey 9-alpine, mosquitto 2.1.4, zigbee2mqtt 2.14.4, paperless-ngx 3.5.1
  (+ redis 8), home-assistant 2026.12.0. Gepind: cap 4.0.12 → 4.0.23 (vooraf getest op de
  J3455: DuckDB opent zonder "Illegal instruction") en DocuSeal 2.5.1 → 3.4.1, waarvan de
  overschreven views byte-identiek bleken, dus `docseal-custom/templates` ongewijzigd;
  `upstream-2.5.1/` vervangen door `upstream-3.4.1/`. Vooraf een `pg_dump` van de
  docseal-database naar `/data/external/docseal/`.
- **Lobos: roterende bureaubladachtergrond** (`home/hyprland/wayle.nix`). De achtergrond wisselt
  elke 15 minuten naar een willekeurig plaatje uit `~/Pictures/_backgrounds/biblical`, met een
  crossfade, en elk scherm kiest een eigen plaatje. Wayle's ingebouwde wallpaper-engine (awww)
  vervangt hyprpaper. Zie `docs/wallpaper-rotatie.md`.
  - `awww-daemon` draait als eigen user-dienst en start vóór wayle; anders bleef het scherm na
    het inloggen zwart tot de eerste wissel.
  - Een tijdens de sessie aangesloten scherm (dock, of een andere DP-naam na resume) krijgt
    meteen een plaatje, via een patch van `wayle-wallpaper` in de wayle-fork
    (`patches/wayle-wallpaper/`).
  - De bar houdt zijn vaste kleuren; het inlogscherm (ReGreet) houdt het vaste plaatje.
- **Hyprland-config in Lua voor Hyprland 0.57 (nixpkgs 26.11)** (`home/hyprland/`). 0.57 leest
  alleen nog `hyprland.lua`; de config gebruikt nu `configType = "lua"` met helpers in
  `home/hyprland/lib.nix`.
  - Scripts roepen `hyprctl eval`/`dispatch` aan via de wrapper `hypr-lua`, die Lua-fouten als
    exit 1 meldt.
  - De build controleert de gegenereerde config met `Hyprland --verify-config`.
  - De home-manager-systemd-integratie staat uit: die liet de uwsm-sessie direct na het
    inloggen stoppen. Zie `docs/hyprland-lua.md`.
- **Lobos: ReGreet als grafisch inlogscherm** (`hosts/lobos/gnome-wayland.nix`) in plaats van
  tuigreet.
  - Inloggen gaat met wachtwoord, zonder vingerafdruk, zodat de keyring opengaat.
  - Alleen "Hyprland (uwsm-managed)" staat in de lijst; Hyprland zonder uwsm, GNOME en awesome
    zijn verborgen.
  - Met de dock gaat eDP-1 in de greeter uit, zodat het scherm niet over twee monitoren valt.
    Zie `docs/login-greeter.md`.
- **Nebula: farol is nu de enige lighthouse en relay** (`modules/nebula.nix`). Malandro is een
  gewone node. Als lighthouse stond hij in de `static_host_map` van elke node, waardoor nodes
  hem direct dialden en farol nooit om zijn relay vroegen; achter NAT zonder UDP-forward bleef
  die tunnel dood. Farol heeft `am_relay: true`, alle nodes `relays: [10.77.0.4]`. Het
  lighthouse-endpoint is het EIP `18.184.203.107:4242` (DNS als fallback), zodat een
  DNS-storing de mesh niet blokkeert. Docs, spec en statuspagina-rollen bijgewerkt.

### Added
- **Anubis-honeypot-jail en 444 op scannerpaden** (`modules/fail2ban.nix`,
  `modules/ai-blocklist/default.nix`, `modules/nginx-wouter-resume.nix`). In vier dagen
  446 honeypot-hits van 260 IP's en 10.595 probes naar `/.env`, `/.git`, `.sql` en
  wp-config, die de bestaande jails misten: die kregen een 302 naar Authelia of de
  Anubis-challenge met 200, en `nginx-scanner` matchte alleen 400/401/403/404.
  - Nieuwe jail `anubis-honeypot`: één hit op de link in Anubis'
    `<script type="ignore">`-blok is genoeg voor een week ban. Zoekmachines zijn bewust
    **niet** uitgezonderd: ook Googlebot en bingbot volgen die link en worden geband.
  - `nginx-scanner` matcht nu ook status 444 en elk dotfile-pad behalve
    `/.well-known/` en `/.within.website/`.
  - Sites antwoorden met 444 in plaats van 404 op dotfiles en scannerpaden
    (`wp-config`, `xmlrpc.php`, `phpmyadmin`, `cgi-bin`, `actuator`, `owa`, ...).
  - Anubis strenger: `DIFFICULTY` 4 → 5, challenge-cookie 7 dagen → 24 uur en een
    expliciete DENY voor de AI/SEO-user-agents uit de ai-blocklist.
  Zie `docs/fail2ban.md` en `docs/ai-blocklist.md`.
- **Zoekmachines geweerd op alle sites en Prometheus-poort dicht.** Nieuwe optie
  `services.aiBlocklist.searchBots` (Googlebot, bingbot, DuckDuckBot, Applebot, YandexBot,
  Baiduspider, PetalBot, SeznamBot, Qwantbot, Sogou, Slurp) geeft elke crawler een 403 via een
  eigen `map`, naast de AI-lijst. `robots.txt` blijft bereikbaar. Gevolg: de sites verdwijnen
  uit de index; uit te zetten met `services.aiBlocklist.searchBots = [ ];`.
  Daarnaast is TCP 9090 niet meer open in de firewall: de Prometheus-UI loopt via
  `prometheus.toorren.net` (nginx → 127.0.0.1:9090) en Grafana praat via localhost.
- **Opruimtimer voor DocuSeal pg_dump-kopieën** (`modules/docseal.nix`). De dump die vóór een
  image-upgrade wordt gemaakt is een tijdelijk vangnet; `docseal-dump-cleanup.timer` verwijdert
  dagelijks (met 1 uur jitter) `docseal-pre-*.dump` in `/data/external/docseal` dat ouder is
  dan 7 dagen. Alleen op de bovenste map, niet-recursief, zodat de documenten in
  `docuseal/` buiten schot blijven.
- **vuln-radar: versiebewust CVE-dashboard op `vulns.toorren.net`** (`modules/vuln-radar.nix`,
  `modules/vuln-radar.py`, `docs/vuln-radar.md`). Leest een Nix+JSON-inventaris, matcht
  `dpkg`/`nix`/`upstream`-packages tegen Debian-/Ubuntu-trackers, NVD/vendor-changelogs en
  CISA KEV, en toont alleen `installed < fixed`. Achter Authelia (groep `monitoring`).
- **FreshRSS als security-feedreader op `feeds.toorren.net`** (`modules/freshrss.nix`,
  `modules/freshrss-security-feeds.opml`). Native NixOS-module (php-fpm + SQLite), Authelia
  forward-auth met `http_auth` (SSO, API buiten Authelia voor Readrops), feed-TTL 15 min, de
  streams Mijn stack/Kritiek/NGINX en feeds voor o.a. NCSC, AWS, CISA, NixOS, Debian, Ubuntu,
  Wiz en Rapid7. Zie `docs/freshrss.md`.
- **nginx 1.30.7 + HTTP/2 uit op malandro** (`modules/nginx.nix`,
  `modules/nginx-no-http2.nix`). De override bevat de fix voor CVE-2026-123633/123007; HTTP/2
  staat voor alle vhosts uit (assertion waarschuwt bij een nieuwe vhost).
- **tmux-agent-wizard (taw): alle coding agents in één tmux-popup** (`pkgs/tmux-agent-wizard`,
  `home/module/tmux-agent-wizard.nix`, geïmporteerd door `home/tmux.nix`). `prefix + A` opent de
  popup met per pane de status (blocked/error/working/done/idle), `prefix + O` springt naar de
  agent die wacht; `#{@agent_wizard_status}` staat achteraan `status-right`. De `taw`-binary komt
  uit de GitHub-release (0.1.7, musl, x86_64-linux), de plugin uit dezelfde tag,
  `@agent-wizard-auto-install off`. Geen `[machines]`: alleen de lokale tmux. De Claude-hook
  (sessie-id voor `taw session restore`) staat declaratief in
  `home/module/codevibing/claude.nix`, omdat `settings.json` een read-only symlink is.
- **dindoa: wedstrijdagenda van J4 op `toorren.net/dindoa`** (`modules/dindoa.nix`, flake-input
  `dindoa`). `dindoa-j4.timer` genereert de ics op maandag en donderdag om 06:00, met een foutmail
  via postfix/SES. Een Apps Script (`docs/dindoa/`) zet de feed elk uur over in de eigen
  Google-agenda. Zie `docs/dindoa.md`.
- **farol: Nebula-lighthouse op AWS EC2** (`hosts/farol/`, `modules/nebula.nix`). `t3a.nano`
  in `eu-central-1` op de officiële NixOS-AMI, Elastic IP `18.184.203.107` en
  `farol.toorren.net` (A, TTL 60), eigen certificaat (`10.77.0.4`). `lighthouses = [ "farol"
  "malandro" ]`: farol primair, malandro backup; relay blijft malandro. Bijwerken met
  `nixos-rebuild switch --flake .#farol --target-host root@farol.toorren.net`.
- **Nebula: meerdere lighthouses** (`modules/nebula.nix`). `lighthouses` is nu een lijst
  (eerste = primair, rest backup) met per host een `endpoints`-lijst; `relayHost` staat los
  van het lighthouse-zijn, zodat een tweede lighthouse geen relay (en dus geen egress) wordt.
  Gedrag met alleen malandro is ongewijzigd; de VM-test overschrijft het dynamische adres via
  `toorren.nebula.lighthouseEndpoints`.
- **Nebula-statuspagina op malandro** (`modules/status-page.py`, `modules/status-page.nix`).
  `https://status.toorren.net/nebula` pingt de drie mesh-hosts (ICMP, 1s timeout) op het
  moment dat de pagina opent — geen achtergrondpoll, geen extra service of poort. De hosts
  komen uit de `hosts`-tabel van `modules/nebula.nix`; die tabel is nu als interne optie
  `toorren.nebula.hosts` leesbaar.
- **Atuin Threads op lobos en malandro** (`home/shell-tools.nix`). De atuin-daemon legt de sessies
  van AI-agents (Claude Code, opencode, codex) vast in de encrypted record store, inclusief
  tool-calls (secrets geredigeerd). Via sync zijn ze op beide machines te doorzoeken met
  `atuin threads` en te hervatten met `atuin resume`.
- **Quiqr als alias en launcher-entry** (`home/hyprland/quiqr.nix`, `home/zsh.nix`).
  Quiqr 0.19.9 (AppImage, Electron 9) kent geen Wayland en stopte door de globale
  `GDK_BACKEND=wayland` met `cannot open display: :0`. Alias `quiqr` en de desktop-entry
  starten hem via `appimage-run` met `GDK_BACKEND=x11` (Xwayland), inclusief icoon.
- **Link-previews van cckafe.com op Facebook, Messenger en Instagram** (`modules/ai-blocklist`).
  Gedeelde links toonden geen afbeelding of tekst, omdat de AI-crawlerblokkade ook de
  preview-bot van Facebook (`facebookexternalhit`) weerde. Per site kunnen nu bots worden
  vrijgegeven met `services.aiBlocklist.sites.<vhost>.allowAgents`; voor cckafe.com is dat
  `facebookexternalhit`.
  - Alleen op die site: op de andere sites krijgt de bot nog steeds een 403.
  - De vrijgegeven bot staat niet meer in de Disallow-groep van de `robots.txt` van de site.
  - Andere AI-bots van Meta (`meta-externalagent`, `FacebookBot`) blijven geblokkeerd.
- **Eigen 404-pagina op cckafe.com** (`modules/cckafe.nix`). Een niet-bestaande pagina toont nu
  de 404 in de huisstijl van de site in plaats van de kale nginx-pagina.
- **Podcast opnemen op mpenzi met twee microfoons** (`modules/podcast-opname/`). De twee NZXT
  Capsule-microfoons hebben dezelfde naam en hetzelfde serienummer; ze heten nu "Podcast mic 1"
  en "Podcast mic 2" op basis van de USB-poort.
  - Audacity staat standaard op de bron "Podcast (2 mics)": mic 1 links, mic 2 rechts.
  - `podrec` neemt beide microfoons op als losse FLAC-bestanden in `~/Podcast/<datum-tijd>/` en
    meldt het als er een ontbreekt.
- **Nix-builds op lobos wijken voor interactief werk** (`hosts/lobos/configuration.nix`). Een
  `nix build`/`nixos-rebuild` liet de laptop thermisch terugvallen en maakte andere sessies traag.
  - De nix-daemon draait met CPU- en I/O-prioriteit `idle`.
  - Parallelisme begrensd: `max-jobs = 6`, `cores = 3`.
- **Statusdashboard op `status.toorren.net`** (`modules/status-page.nix`). Zet per applicatie op
  malandro wat geconfigureerd is af tegen wat echt draait (containers, services, poorten):
  gezond, kapot of orphan. Als HTML en als `/status.json`, achter Authelia.
- **Wallos op `subscriptions.toorren.net`** (`modules/wallos.nix`). Self-hosted overzicht van
  abonnementen en terugkerende uitgaven, met login via Authelia-OIDC.
- **Schermstand kiezen met SUPER+SHIFT+P** (lobos, Hyprland). Een menu met Uitgebreid, Klonen,
  Alleen extern en Alleen laptop, op elk scherm tegelijk. Zonder extern scherm verschijnt een
  melding; valt het externe scherm weg, dan gaat het laptopscherm vanzelf weer aan.
- **Planify in de wayle-balk.** Een badge met het aantal open taken en een dropdown met verlopen
  (rood), vandaag en komende taken.
- **Airco werkkamer met één knop op adviestemperatuur** (Home Assistant). De adviestemperatuur is
  buitentemperatuur min 4 graden, tussen 22 en 25 °C; de knop staat in de Airco-view van het
  Toorren-dashboard.
- **Solidtime in de wayle-balk op lobos.** Een knop met dropdown vervangt het oude
  `solidtime-waybar`-script: projecten kiezen en een timer starten en stoppen vanuit de balk,
  via de eigen `soltty`-CLI.
- **rbw-profiel in de tmux-statusbar.** Toont welke Bitwarden-kluis actief is en of die open is:
  `🔓WT` of `🔒TN`. Het profiel komt uit `$RBW_PROFILE` of anders uit het bestand dat `rbwsel`
  schrijft; nieuwe profielen voeg je toe in `rbwProfiles` in `home/tmux.nix`.
- **Contactformulier-mailer voor statische sites** (`modules/mailer.nix`, `mailer.toorren.net`).
  Verstuurt formulieren van wereldvanbegrip.nl, cckafe.com, devos en noraly per mail naar een
  adres per domein. Afgeschermd met een origin-whitelist, Cap-captcha, een honeypot en een
  limiet van 5 verzoeken per minuut per IP.
- **MIDI-piano op lobos** (`hosts/lobos/midi.nix`). FluidSynth met de Salamander Grand
  Piano-soundfont en het commando `piano`, met PipeWire op lage latency voor live spelen met het
  Nektar Impact GX61-keyboard.

### Removed
- **tmux: `prefix + J` (lazyjj) weg** (`home/tmux.nix`). De popup sloot direct buiten een
  jj-repo, omdat `display-popup -E` bij exit meegaat en lazyjj met "No jj repository found"
  stopt. `lazyjj` blijft in `home/jj.nix` staan voor gebruik vanaf de CLI.

### Changed
- **tmux 3.8 uit unstable** (`home/tmux.nix`, ook in de systemd-unit). In 3.7b geeft
  `display-message -c <client> -p '#{client_width} #{client_height}'` een lege
  `client_height`, waarop taw de popup-maat berekent; `prefix + A` faalde daardoor met
  "could not open the popup". Vereist eenmalig een herstart van de tmux-server, omdat
  client en server dezelfde versie moeten zijn.
- **`meetrec transcribe` draait op de GPU via whisper.cpp/Vulkan** (`home/module/meeting-record`,
  `hosts/lobos/programs.nix`). `openai-whisper` is PyTorch en heeft op de AMD 780M geen GPU-pad,
  dus transcriptie liep volledig op de CPU (0,23× realtime). De module roept nu `whisper-cli` uit
  `whisper-cpp-vulkan` aan, met `ggml-large-v3-turbo` (f16, vastgepind op hash, 1,6 GB in de
  store). Gemeten op 60 s echte audio: **5,5 s** in plaats van 4 m 18 s (~11× realtime), kwaliteit
  gelijk -- zelfde segmenten, tijdstempels op 20 ms na. Nieuwe opties `whisperModel` (pad naar een
  ggml-model) en `whisperGpu` (`false` = `-ng`, terugval op CPU); Opus wordt voor whisper.cpp
  eerst omgezet naar 16 kHz mono WAV.
- **cckafe.com: cache-headers en gefingerprinte JS** (`modules/cckafe.nix`). De
  Hugo-site stuurt nu `Cache-Control` mee: `site.min.<hash>.css` en
  `app.min.<hash>.js` een jaar `immutable`, HTML `no-cache` (release.sh rsynct
  imperatief, dus een oude pagina mag niet blijven hangen) en fonts/afbeeldingen/
  audio een week. Daarvoor fingerprint de site nu ook `app.js`; dat gebeurde in de
  repo `cckafe-website`.
- **Cap van 3.1.15 naar 4.0.12** (`modules/cap.nix`). De pin op de digest van 2026-10-12 was nodig
  omdat elke 4.0-build met `Illegal instruction` crashte op malandro's Celeron J3455: niet Bun,
  maar de meegeleverde DuckDB 2.0 vereist AVX2+FMA. Sinds 4.0.10 gebruikt capd DuckDB 1.4.5 en
  draait het hier; getest vóór de upgrade (HTTP 200, 52 MB) en daarna (healthy, 199 MB).
  - v4 hernoemt `REDIS_URL` naar `VALKEY_URL`; zonder die regel start capd zonder Valkey en zonder
    foutmelding.
  - Nieuw event-volume `/data/external/cap/events` → `/usr/src/app/data` (uid 1000) voor de
    DuckDB-analytics, met `DUCKDB_MEMORY_LIMIT=128MB`.
  - **Breaking**: v4 hasht secrets opnieuw, dus beide site-keys (`eaa5abea30` mailer,
    `92c7e198d7` filedrop) zijn gereset en `cap-mailer-secret.age` + `CAP_SECRET` in
    `filedrop-env.age` zijn bijgewerkt; dashboardsessies van v3 zijn vervallen.
  - nginx stuurt nu `X-Forwarded-For $remote_addr` (was `$proxy_add_x_forwarded_for`, door de
    client aan te vullen); de proxy moet in het dashboard onder *Visitor location* op nginx staan.
  - Valkey-snapshot als terugweg staat in `docs/filedrop.md`, samen met het roteren van een
    site-secret.

### Removed
- **`openai-whisper` van lobos** (`hosts/lobos/programs.nix`): vervangen door `whisper-cpp-vulkan`
  (zie *Changed*). Op malandro blijft het pakket staan.
- **Restanten uit de repo**: de host `karlapi` uit `flake.nix` (de map bestond al niet meer, waardoor
  `nix flake check` faalde), `hosts/malandro.new/`, `hosts/mealhada/`, `hosts/lobos/programs.wouter`
  en de lege `modules/general-desktop.nix`. `system = "x86_64-linux"` staat nog maar één keer in
  `flake.nix`. Geen gedragsverandering: alle hosts, home-configs en checks bouwen exact hetzelfde.
- **formrelay en `forms.toorren.net`** (`modules/formrelay.nix`, `pkgs/formrelay/`). De
  form-to-email-relay met hCaptcha is nooit in gebruik genomen (de tokens stonden nog op
  `VERVANG_MET_TOKEN_…`); de contactformulier-mailer (`mailer.toorren.net`) doet dit werk. Het
  hCaptcha-secret is ook weg.
- **Headless Nextcloud-sync en staleness-monitor op lobos** (`home/module/nextcloud-sync/`,
  `home/module/staleness-monitor/`). `/Documents` stond dubbel lokaal (GUI-client in `~/Documents`
  én headless in `~/Nextcloud/Documents`, 6,9 GB); de rest van de server hoeft niet naar lobos.
  Alleen de GUI-client blijft (single-instance-wrapper nu in `home/module/nextcloud-gui/`).
  `remarkable-sync` schrijft naar `~/Documents/reMarkable`; de servermap is verplaatst naar
  `/Documents/reMarkable`.

### Fixed
- **AI-blokkade dekt nu ook regex-locations** (`hosts/malandro/configuration.nix`). De
  403-`if` stond alleen in `location /` en in de opgegeven `extraLocations`, maar een
  `location ~ …` gaat in nginx vóór `/`: AI-bots kregen op cckafe.com/test.cckafe.com
  de CSS/JS en op toorren.net `/errors/*.png` gewoon met 200. Die locations staan nu
  in `extraLocations`; cache-headers en de facebook-uitzondering blijven werken. Zie
  `docs/ai-blocklist.md`.
- **Contactformulier-mailer geeft een CORS-header** (`modules/mailer.nix`) voor
  origins uit de whitelist. Een site die het formulier met `fetch` verstuurt, kan
  daardoor de status van het antwoord lezen en zelf de melding tonen als de limiet
  bereikt is (HTTP 429), in plaats van de foutpagina van de mailer.
- **linny-mcp archiveert met `archive: true`** (`flake.nix`, input `linny-mcp`). De
  input wijst nu naar de fork `torreirow/linny-mcp-server`. Daar leest de `archive`-tool
  het veld uit `lindenConfig/notebook.yml` (`archive.field`). Voorheen schreef hij
  `archived: true`, wat linny.vim en linny-web niet als gearchiveerd zien.
- **linny-mcp `search` met koppelteken** (`flake.lock`, input `linny-mcp`). Een
  zoekterm als `Connector-test` gaf `SQL logic error: no such column: test`. De fork
  probeert een door FTS5 geweigerde query nu opnieuw als letterlijke tekst.
- **linny-mcp verbergt het archief** (`flake.lock`, input `linny-mcp`). Omdat
  `notebook.yml` `archive.default_hidden: true` zet, laten `search`, `docs_by_term`,
  `starred_docs` en `changed_since` documenten met `archive: true` weg;
  `include_archived: true` toont ze toch. `get_doc` blijft ze gewoon openen.
- **Locale op malandro**: `LC_MEASUREMENT` stond op het niet-bestaande `nl.UTF-8`; nu `nl_NL.UTF-8`.
- **Aan/uit-knop op lobos: korte druk is standby, wekken zet hem niet meer uit.** Wekken met de
  knop zette de laptop uit, doordat een kernelmodule (`tiny_power_button`) bij elke druk zelf
  afsloot. Die staat nu op de blacklist, en een korte druk zet lobos in standby in plaats van uit.
  Lang indrukken blijft de harde uitschakeling van de firmware.
- **Eigen 403/404-pagina's op alle sites** (`modules/nginx-error-pages.nix`). De foutpagina's uit
  `modules/nginx.nix` werkten alleen op de catch-all en toorren.net; elders gaf een door nginx
  geweigerd verzoek een kale pagina of een verkeerde statuscode (een GET op
  `mailer.toorren.net/send` gaf 404 in plaats van 403). Elke vhost heeft nu een interne
  location `/_nginx-errors/`. Sites met een eigen `error_page`, zoals cckafe.com, houden die.
- **mpenzi gaat niet meer uit bij het wekken uit de slaapstand**. Met de aan/uit-knop wakker
  maken zette de laptop uit en bleef daarbij hangen op "power off". Een kernelmodule die bij elke
  druk op de knop meteen uitzette staat nu uit; de knop werkt weer via Plasma.
- **Magister-overzichtspagina toont tekens weer goed**. Op `agenda.toorren.net` stond
  "Toevoegen â†’ Via URL" in plaats van "Toevoegen → Via URL". De pagina meldt nu dat ze UTF-8
  is, zowel in de HTML als in de nginx-header.
- **ATAG One-dashboards kloppen weer** (Grafana + Prometheus). De gas-, temperatuur- en
  rendementsgrafieken van de CV-ketel toonden onzin; dat is rechtgezet op basis van 14 dagen
  live-data.
  - **Gasverbruik**: de grafieken draaiden op de ketel-eigen gasschatting, die ~11× te laag was
    (1 m³ in 2 weken terwijl de echte meter 11,5 m³ telde). Ze gebruiken nu de slimme meter (P1).
  - **Buitentemperatuur**: een bogus meting van −100 °C haalde gemiddelden en minimums onderuit;
    elke buitentemp-grafiek filtert nu waarden onder −40 °C weg.
  - **Dode panelen weg**: panelen voor sensoren die de ketel niet levert (branderstarts,
    opwarmtijd, warmwaterdoorstroming) zijn verwijderd, net als een alert die nooit kon afgaan.
  - **Rendement** wordt nu uitsluitend aan de CV-retourtemperatuur afgemeten (lagere retour =
    beter condenseren); de verwarrende aanvoer-minus-retour-indicator is weg.
  - **Periode-keuze**: de "(24u)"-panelen op het Thermal-dashboard volgen nu de gekozen tijdsperiode
    en zijn dus ook over meerdere weken te bekijken.

### Added
- **App-standaarden van Maaike, met één commando terug te zetten** (mpenzi). Raakt een app-instelling
  kwijt, dan draait Wouter `sudo herstel-app maaike <app>`; Maaike voert daarna hooguit een
  wachtwoord in of scant een QR-code.
  - Nextcloud (`nxc.toorren.net`), Bitwarden (`vw.toorren.net`), ZapZap en SMPlayer krijgen bij
    een nieuwe installatie hun standaard; wat Maaike zelf wijzigt blijft staan. De oude versie
    blijft als `.bak-<datum>` bewaard.
  - Spotify blijft ingelogd via een versleuteld bestand in de repo; een deploy zet het terug.
  - Firefox en Chrome installeren altijd Bitwarden en uBlock.
  - `scripts/vastleggen-app-defaults.sh` legt een nieuwe gouden config vast, zonder geheimen en
    pas na een diff.
- **wtoorren-admin: Wouters shell op andere hosts** (`modules/wtoorren-admin.nix`,
  `homeConfigurations."wtoorren@admin"`). Eén home-manager-profiel met zsh, tmux, nixvim, rbw,
  atuin, bmc en race, voor NixOS-hosts (één regel: `toorren.admin.enable = true`) en voor
  niet-NixOS-hosts zoals nixhost.
  - mpenzi gebruikt het al; het account `wtoorren` komt nu uit de module (wheel, ssh-sleutel,
    zsh). sudo vraagt nog steeds een wachtwoord.
  - Via ssh ingelogd blijft de doorgestuurde ssh-agent werken; lokaal is rbw de agent.
  - De AWS-commando's (`bmc`-functie, `bmcp`, `aws-switch`, `tfplan`…) verschijnen pas als
    `~/.aws/credentials` op de host staat. `~/.aws/config` alleen met `toorren.admin.aws.enable`.
  - bmc-MFA kopieert de code via tmux/OSC 52 naar het clipboard van lobos in plaats van wl-copy.
  - lobos en malandro veranderen niet; atuin/fzf/direnv/jq en `rbwsel` zijn gedeeld
    (`home/shell-tools.nix`, `home/zsh-rbwsel.nix`).
- **mpenzi, de laptop van Maaike** (nieuwe host). Een NixOS-laptop voor iemand die van Windows
  komt: Plasma 6 met Windows-achtige defaults en de vertrouwde apps.
  - Plasma 6 + SDDM. Win+E, Win+L en Win+Shift+S doen wat ze onder Windows doen, je opent met
    dubbelklik en Firefox is de standaardbrowser. Maaike kan dit allemaal zelf overschrijven.
  - Firefox, Chrome, OnlyOffice (met Microsoft-fonts), Nextcloud (start mee), Thunderbird, Zoom
    en Bitwarden. Canva en Jitsi Meet staan als los Chrome-venster in het menu. Andere apps
    installeert ze zelf via Discover + Flathub.
  - `maaike` zit niet in wheel. Wouter beheert de laptop via ssh (alleen met sleutel) en deployt
    vanaf lobos met `--target-host`. Er is geen automatische upgrade.
- **Nebula-mesh `toorren`** (`modules/nebula.nix`, 10.77.0.0/24). Een privénetwerk tussen
  malandro (lighthouse/relay), lobos en mpenzi, ook als mpenzi niet thuis is.
  - Op mpenzi mag alleen lobos bij ssh (22) en RustDesk (21118); op wifi/LAN blijft alles dicht.
  - Nebula gaat pas aan als de certificaten als `.age` in de repo staan; tot die tijd bouwt elke
    host gewoon. VM-test: `nix build .#checks.x86_64-linux.nebula`.
- **RustDesk zonder publieke relay**. mpenzi draait RustDesk als systeemservice met directe
  IP-toegang; lobos heeft de client. Verbinden gaat via het Nebula-IP `10.77.0.3`.
- **Fotoserver Immich op `photos.toorren.net`**. Automatische backup van de foto's op de
  telefoon, en foto's kiezen in de reisapps MarkMySteps en OwnSteps. Inloggen gaat met het
  gewone Authelia-account. De originelen staan versleuteld in de eigen cloudopslag.
- **EGH-huisstijl op de uploadpagina** (`eghupload.toorren.net`). De pagina lijkt nu op de
  EGH-presentaties.
  - De titel "upload" staat in Blenda Script, alle andere tekst in Letter Gothic Std. Die laatste
    staat vanwege de licentie alleen op malandro, niet in de repo; zonder het bestand valt de
    pagina terug op het meegeleverde Roboto.
  - De kop heeft de EGH-achtergrond "Dusk To Dawn 1b".
  - Lettertypes en achtergrond komen van de eigen dienst, niet van een CDN.
  - Het contactadres voor inzendingen boven 25 MB is nu het kortere
    `eghmedia@evangelischegemeente.org`.
- **Duidelijke melding als de EGH-upload niet kan opslaan** (`eghupload.toorren.net`). De opslag
  staat elke nacht van 23:00 tot 09:00 uit; wie dan instuurt, krijgt nu te horen dat het daarna
  weer lukt, in plaats van een algemene fout.
  - Of de opslag uit staat, leidt de dienst af uit het antwoord van de opslag, niet uit de klok.
  - Elke opslagfout noemt het contactadres, met een kleine "klik hier"-link die een mail opent.
  - Roboto wordt meegeleverd, zodat de pagina ook zonder lokaal lettertype netjes oogt.
- **Bezoekmeting voor de websites** (`stats.toorren.net`, Umami). Eén dashboard met
  paginaweergaven, verwijzers en land/stad voor 10 sites: zes op malandro (toorren.net,
  wereldvanbegrip.nl, cckafe.com, cv-jolijn, boaz, eghupload) en vier op Cloudflare Pages
  (noraly, devos, recepten, stichtingwittevelden).
  - Anoniem en zonder cookies: IP-adressen worden niet bewaard, dus geen cookiebanner nodig.
  - Dashboard achter Authelia plus Umami-login met tweestapsverificatie.
  - Apps, inlogdiensten en DocuSeal worden bewust niet gemeten.
- **LocalSend op lobos**. Bestanden, tekst en het klembord delen tussen telefoon en laptop via het
  eigen netwerk, zonder cloud. De NixOS-module zet poort 53317 (TCP en UDP) open in de firewall,
  zodat de telefoon lobos ook zelf kan vinden.
- **Media-upload voor de Evangelische Gemeente Harderwijk** (`upload.toorren.net`). Een
  eenvoudige pagina waar mensen foto's, filmpjes en videolinks naar het Scherm Team sturen. Alles
  komt in een Nextcloud-map waar inzenders niets van anderen zien.
  - Verplicht naam en e-mail, een "Ik ben geen robot"-controle en limieten tegen misbruik.
  - Videolinks van YouTube, Facebook, Instagram en Vimeo komen in `video-links.txt`, met de
    titel erbij (YouTube en Vimeo zoeken die zelf op).
  - Optioneel bericht als `bericht.txt`. Elke inzending krijgt een eigen map per maand en
    tijdstip, met `_afzender.txt`.
  - Signal-melding per inzending. Groter dan 25 MB: contact met het Scherm Team voor een
    persoonlijke link.
  - Gemaakt voor niet-technische gebruikers: logo, genummerde stappen, uitklapbare handleiding
    en duidelijke popups.
- **Magister: sessieleeftijd zichtbaar**. De overzichtspagina op `agenda.toorren.net` laat nu zien
  hoe gezond de Magister-login is, in plaats van alleen "Laatste update".
  - "Ingelogd sinds" (met het aantal dagen) en "Laatste refresh". Het moment van inloggen komt uit
    het access-token zelf.
  - "Token-verloop: onbekend". Magister geeft niet prijs wanneer de login verloopt, dus de pagina
    verzint ook geen datum.
  - Dezelfde gegevens als Prometheus-metrics (`magister_auth_time_seconds`,
    `magister_last_refresh_seconds`), zonder alert zolang de grens onbekend is.
- **Prometheus-alerts voor blocky DNS**. Prometheus scrapet nu blocky's metrics (`:4000`) en
  waarschuwt bij overmatig DNS-gebruik.
  - Totaal >50 queries/s of één client >20 queries/s, beide 10 min aanhoudend (voorlopige
    drempels; bijstellen zodra er een baseline is).
  - Kritiek bij queries van een adres buiten het LAN: vangt een terugkeer van het
    open-resolver/amplificatie-lek van 2026-10-15. Daarnaast een alert op ANY-queries en op
    blocky die niet meer te scrapen is.

### Removed
- **Device-tracker-alerts voor de A059-telefoon** (stale, batterij, afwezig, netwerk, herstart).
  De Waze-sensoralert blijft.

- **Neerslag-indicator afgerond met lokale regensensor**. De HA-indicator `sensor.neerslag_indicator`
  combineert nu de Buienradar-nowcast én je fysieke HOBEIAN-regensensor: "Regent" verschijnt ook bij
  een lokale bui die de regionale radar mist (Buienradar heeft geen station dicht bij Ermelo).
  - De mist-/verzadigingsdrempel is datagedreven versoepeld (dauwpunt-spread ≤ 2 °C i.p.v. ≤ 1 °C,
    want ≤ 1 vuurde in 14 dagen nooit); de "Regent"-drempel (0,1 mm/h) is bevestigd.
  - De regensensor wordt nu bewaard, zodat radar-versus-lokaal over tijd te vergelijken is.
- **Home Assistant-commando's werken nu ook via Signal** (naast Telegram). Dezelfde commando's
  (`/wto`, `/werk`, `/hitte`, `/afvalack`, `/adventkerst`, `/aircraft`, `/wazewtotooffice`,
  `/start`) kun je nu als Signal-bericht naar het bot-nummer sturen en krijgen een Signal-antwoord.
  - Onder water één **gedeelde commando-router** (`script.command_router`) die beide kanalen bedient,
    zodat een commando maar op één plek gedefinieerd staat; de Telegram-handler is daarop afgeslankt.
  - Signal heeft geen inkomend event zoals Telegram, dus HA **pollt** zelf de signal-cli-ontvangst
    (~elke 30s) en filtert op een afzender-whitelist; alleen jouw nummer kan commando's geven.
    Antwoorden lopen via het bestaande `notify.signal_maria`.
- **ATAG One: extra inzicht-panelen en condensatie-alert**.
  - **Warmhoud-paneel**: toont de warmtewisselaartemperatuur (comfort/eco-stand), die de korte
    warmhoud-brandjes verklaart — ook zonder dat er iemand doucht.
  - **CV-aanvoersetpoint** in de temperatuurgrafiek: zie of de aanvoer condensatie-vriendelijk laag
    (~40 °C) blijft.
  - **Kalibratiepaneel** (kamer − buitensensor): volg de afwijking terwijl de buitensensor nog
    binnen hangt.
  - **Condensatie-alert**: waarschuwt wanneer de CV-retour langdurig boven 55 °C komt en de ketel
    dus niet meer condenseert.
- **GrainWork-hosting klaar om in fasen aan te zetten** (`grainwork.dutchyland.net`, `id.dutchyland.net`). Nieuwe module `modules/grainwork.nix` voor de besloten bijbelstudiesite, met **Pocket ID** als eigen inlogserver: deelnemers loggen in met een passkey of een inlogcode per mail, en accounts beheer je in een GUI in plaats van in Nix. Authelia en de homelab-accounts blijven daar helemaal los van.
  - Drie schakelaars, elk na een handmatige stap: het wildcard-certificaat `*.dutchyland.net` (na de CNAME bij OpenProvider), Pocket ID (na het DB-secret) en de site achter oauth2-proxy (na het aanmaken van de OIDC-client).
  - **Setup-slot:** zolang er nog geen beheerder is, is `id.dutchyland.net` alleen vanaf thuis en WireGuard bereikbaar, zodat niemand anders via `/setup` beheerder kan worden.
  - Alleen leden van de Pocket ID-groep `grainwork` komen op de site; `/welkom/` (uitleg over inloggen) en de opmaak zijn zonder inlog bereikbaar.
  - Getest met een VM-test (`nix build .#checks.x86_64-linux.grainwork -L`) en `modules/grainwork_test.py`; met alle schakelaars uit is de malandro-build identiek aan die zonder module.
  - **Toegang intrekken werkt binnen een uur.** De inlog op de site wordt elk uur stilletjes bij Pocket ID ververst; wie uit de groep `grainwork` is gehaald of wiens account uit staat, komt daarna niet meer binnen. Deelnemers blijven gewoon 30 dagen ingelogd.
  - Pocket ID vraagt maar één keer om toestemming, en uitloggen op de site logt ook bij Pocket ID uit.
  - **Herstel als je je passkey kwijt bent:** `sudo grainwork-login-link <gebruiker>` op malandro maakt een eenmalige inloglink.
- **Nextcloud toont een nette slaappagina als de server uit staat** (`nxc.toorren.net`). De Nextcloud-host (bobadela1) gaat elke avond 23:00 bewust uit en wordt 09:00 weer gewekt; daartussen was de cloud onbereikbaar met een kale nginx-foutmelding.
  - In plaats daarvan verschijnt nu een vriendelijke pagina die **weet hoe laat het is**: tussen 23:00 en 09:00 meldt hij dat de cloud slaapt en rond 09:00 terugkomt, daarbuiten dat de cloud onverwacht onbereikbaar is.
  - De pagina verschijnt **vrijwel direct** (binnen ~3 seconden) in plaats van tot een uur te blijven hangen: de verbindings-timeout naar de uitgeschakelde host is kort gezet, terwijl de lange timeouts voor grote uploads ongewijzigd blijven.
  - Technisch een HTTP 503 met een `Retry-After`-hint, zodat Nextcloud-sync-apps netjes afbacken en het later opnieuw proberen. De afvang geldt alleen voor Nextcloud; andere diensten houden hun eigen foutgedrag.

### Changed
- **IT-Tools draait nu vanuit een eigen, bijgehouden build** (`ghcr.io/torreirow/it-tools`). Het oude image van `corentinth/it-tools` werd sinds oktober 2024 niet meer bijgewerkt; de eigen fork is gebaseerd op de actieve community-fork `sharevb/it-tools`.
  - Ongeveer 480 tools in plaats van 90, waaronder een **argon2-hasher die Authelia-wachtwoordhashes maakt én controleert**: standaard met precies de instellingen van `authelia crypto hash generate argon2`, zodat je zonder Authelia-CLI een hash voor `users_database.yml` hebt, en zonder dat het wachtwoord in je shell-history belandt.
  - Een nieuwe build uitrollen: `systemctl restart docker-it-tools` — de container haalt bij elke start de nieuwste `latest` op.
  - **Niet meer rechtstreeks bereikbaar op het LAN.** Poort 8085 stond open op alle netwerkkaarten, en Docker zet daar eigen firewallregels voor die om de NixOS-firewall heen gaan: wie op het thuisnetwerk `http://malandro:8085` opende, kwam er zonder inlog in. Hij luistert nu alleen nog lokaal; IT-Tools is alleen via `https://ittools.toorren.net` te gebruiken, achter de inlog (groep `office`).
  - De omweg die de ASCII-art-fonts van unpkg.com haalde is weg: de nieuwe build levert ze zelf mee.
- **Toegang tot de diensten is herzien naar een expliciet, multi-user-klaar model.** De oude opzet gaf één `admins`-groep via een `*.toorren.net`-wildcard toegang tot álles; een nieuwe subdomein was zo automatisch admin-bereikbaar.
  - Elke dienst achter de inlog heeft nu een **eigen regel** op een betekenisvolle groep (`monitoring`, `network`, `operations`, `office`, `linny`, `personal-wouter`). Niets is meer impliciet open: een nieuwe dienst staat standaard dicht tot je 'm bewust toevoegt. Twee diensten die per ongeluk alleen via de wildcard bereikbaar waren (alertmanager, de agenda-feeds) zijn meteen goedgezet.
  - **Een apart admin-account.** `wouteradmin` is nu de beheerder (infra, monitoring, netwerk); het dagelijkse account `wouter` kan daar niet meer bij. Zo gebruik je voor beheer een andere inlog dan voor alledaags werk.
  - **Grafana kent nu rollen.** Voorheen werd iederéén die binnenkwam Grafana-beheerder. Nu logt Grafana zelf in via de inlogserver en volgt de rol uit je groep: beheerder, bewerker of alleen-lezen. `wouter` is bewerker, `wouteradmin` beheerder.
  - De Linny-groep heet nu `linny` (was `LinnyWouter`).
- **Claude Code op de laptop mag nu alle notities bewerken.** Via de ssh-tunnel kon de agent alleen eigen concepten maken en bijwerken; het token draagt nu volledige schrijfrechten, zodat hij ook bestaande, met de hand geschreven notities kan aanpassen. Geldt alleen voor de tunnel (laptop, thuis of via WireGuard op het werk), los van de publieke route.
- **De Claude-connector blijft gekoppeld.** Hij vroeg meerdere keren per dag om opnieuw te autoriseren — vijf keer op 29 september, tegen eens per twee weken voor de andere toepassing op dezelfde inlogserver. Twee instellingen veroorzaakten dat en geen van beide was ooit gekozen: de refresh-token stond op de standaard van 90 minuten, en het toestemmingsscherm was blijven staan uit een eerder ontwerp dat is losgelaten.
  - De refresh-token gaat naar 30 dagen. Omdat die bij elk gebruik ververst wordt, is dat geen maximale sessieduur maar een maximale *stilteperiode*: bij dagelijks gebruik merk je er niets van.
  - **De toegangstoken is bewust niet verlengd.** Dat is de enige die bij elk verzoek over de lijn gaat.
  - Toestemming wordt een maand onthouden, en opnieuw gevraagd zodra de gevraagde rechten wijzigen — juist dan hoort het op te vallen.
  - De browsersessie blijft ongemoeid; wie die te krap vindt gebruikt het "onthoud mij"-vinkje bij het inloggen.

### Added
- **Blocky als DNS-adblocker met een eigen beheer-dashboard** (`blocky.toorren.net`). Een snelle DNS-proxy die advertentie- en tracking-domeinen wegfiltert (StevenBlack, AdGuard, KADhosts), met Cloudflare/Google als upstreams.
  - Een **beheer-UI** ([blocky-ui](https://github.com/GabeDuarteM/blocky-ui)) achter de inlog (groep `operations`, tweede factor): live overzichtskaarten (queries, geblokkeerd, cache-hitrate), blocking aan/uit, en een **historische query-log** uit een gedeelde database. Blocky zelf heeft geen dashboard — de UI is het publieke gezicht; blocky's eigen API en statistieken blijven intern en zijn nergens van buitenaf te bereiken.
  - Draait op blocky 0.35 (uit de unstable-kanaal), omdat de statistieken-API voor die overzichtskaarten pas vanaf 0.30 bestaat.
- **Blocky-lijsten als bestanden, met een snelle overlay.** De blocky-configuratie is opgesplitst (`modules/blocky/`: service los van beleid) en domeinlijsten staan nu als platte tekst in git in plaats van als inline blokken.
  - Per groep gelden twee bronnen die blocky samenvoegt: een **baseline** in git (`modules/blocky/lists/`) én een **overlay-bestand** op `/data/external/blocky` dat je met `sudo` bewerkt. Met `blocky-refresh` is een wijziging meteen actief — geen rebuild of herstart. Er is ook een allowlist-overlay om een domein juist live vrij te geven.
  - De overlays staan op de externe schijf en gaan mee in de rustic-backup; de baseline zit al in git en kan nooit kwijt.
  - **Voorzichtig opgezet:** de DNS luistert voorlopig alleen lokaal op de server (poort 53 op loopback, geen opening naar het thuisnetwerk). Het thuisnetwerk blijft dus zijn huidige DNS gebruiken tot je blocky bewust als resolver aanzet — een omkeerbare, latere stap zonder risico voor de rest van het netwerk.
  - Het database-wachtwoord staat **niet in de nix-store**: blocky krijgt zijn verbindingsgegevens bij het starten aangereikt via een systemd-credential, de UI leest alleen het wachtwoord uit een apart, read-only aangekoppeld bestand.
- **Lockscreen ontgrendelen met vingerafdruk** (lobos, hyprlock): leg een geregistreerde vinger op de sensor, of typ gewoon je wachtwoord. Beide werken tegelijk en het wachtwoord wacht nooit op de sensor.
  - Loopt via hyprlock's eigen koppeling met fprintd, niet via PAM. `pam_fprintd` blijft bewust uit: dat blokkeerde het wachtwoord tot ~30s, en dat was de reden dat vingerafdruk eerder helemaal uit stond.
  - Een vingerafdruk-icoon onder het invoerveld als hint, zonder statustekst.
  - **Roterende lock-teksten**: elke vergrendeling krijgt een willekeurige placeholder en fouttekst uit een DevOps/Nix-lijst (bijv. `[sudo] password for $USER:` en `error: hash mismatch in supplied credentials`). De lijsten staan bovenin `home/hyprland/hyprlock.nix`.
    - hyprlock leest die teksten alleen bij de start. Daarom schrijft `hyprlock-rotate-texts` na elke unlock (hypridle `on_unlock_cmd`) en bij de HM-activatie een nieuw `~/.local/state/hyprlock/texts.conf`, dat hyprlock `source`t. Geen wrapper om hyprlock: vergrendelen blijft werken, ook als het script faalt.
  - Werkt ook na vergrendelen + suspend en bij snel opnieuw vergrendelen, dankzij een eigen patch op hyprlock 0.9.5 (`overlays/patches/hyprlock-fprint-reclaim.patch`: na wake opnieuw claimen, port van upstream PR #1049, plus Claim-retry met backoff) en fprintd op `--no-timeout`. Zonder die twee probeerde hyprlock de sensor één keer te claimen en gaf het na een fout voor de hele lock-sessie op.
- **Schrijven vanaf Claude Mobile en Online** (`services.linny-mcp-host.publicWrite`): de publieke route naar het notitieboek kon alleen lezen; met deze schakelaar mag Claude via je telefoon of de webversie ook notities aanmaken en bestaande notities wijzigen. Op malandro staat hij aan.
  - Het is een echte schakelaar, geen eenrichtingsdeur: nginx kiest op bouwtijd tussen een lees- en een schrijf-token, en terugzetten op `false` ontneemt de publieke route meteen weer alle schrijfrechten — het schrijf-token ligt dan niet eens meer op schijf.
  - De route zit achter een scherper slot dan voorheen. Waar elk account met een tweede factor een token kreeg, moet je nu lid zijn van een toegewijde groep `LinnyWouter` (de benoemde Authelia-policy `linny-mcp-write`). Die groep ontsluit uitsluitend de Linny-diensten — de notities-webview en de MCP-route — en niets anders, zodat iemand het notitieboek kan gebruiken zonder beheerder te zijn.
  - **Let op de keerzijde:** schrijven over de publieke route betekent dat Claude ook je met de hand geschreven notities kan aanpassen — de bescherming die agent-schrijfsels tot hun eigen concepten beperkte, vervalt op dat pad. Daarom staat de schakelaar standaard uit en zit de route achter een tweede factor én de groep `LinnyWouter`.
- **Controle op de frontmatter van het notitieboek** (`modules/linny-web-frontmatter/`): stelt vast of taxonomie-termen de canonieke vorm hebben die de indexer hanteert (kleine letters, streepjes in plaats van spaties), en of er notities zonder `customer` of zonder frontmatter zijn.
  - Die laatste zijn geen schoonheidsfoutje: een notitie zonder frontmatter belandt niet in de index en is daarmee onvindbaar voor de agent, terwijl de site hem gewoon toont.
  - Leest alleen en blokkeert de publicatie niet — een notitieboek met een afwijking hoort gewoon gebouwd te worden.
  - Vervangt een eenmalig scriptje dat een YAML-lijst als één term las en geen uitzonderingen kende: op hetzelfde notitieboek gaf dat 9 meldingen waarvan 7 onterecht, tegen 2 echte nu.
  - Merkt ook witruimte rond een waarde op. Een YAML-lezer strijkt die weg, dus niemand ziet het — terwijl er dan in de bron iets anders staat dan je typt. In het notitieboek stond één zo'n geval.
- **Notitieboek als schrijfbaar tweede brein voor Claude** (`modules/linny-mcp.nix`, malandro): dezelfde torrlinny-notities die op `linny.toorren.net` te lezen zijn, zijn nu ook via MCP te doorzoeken en aan te vullen vanuit Claude Online en Mobile, op `https://linny-mcp.toorren.net`.
  - **De agent kan je bestaande notities niet wijzigen.** Wat hij aanmaakt krijgt `status: agent-draft` en blijft zijn eigen terrein; promoveren doe je met de hand door die regel weg te halen, en daarna kan hij er niet meer bij. Dat is geen smaakkwestie maar een verdediging: de inhoud van een notitieboek is onvertrouwde invoer, en een notitie kan een agent aansturen — zeker zodra er vergadertranscripten in belanden.
  - **Een eigen werkmap, los van de Hugo-build.** Die build doet elke drie minuten `reset --hard` + `clean -fdx` op zíjn checkout; een net geschreven agent-notitie is daar een untracked bestand en zou stil gewist worden. Beide werkmappen praten via GitHub, waardoor een agent-notitie binnen ongeveer vier minuten ook op de website staat.
  - Bidirectionele git-sync met een aparte read/write deploy key — de sleutel van de Hugo-build blijft bewust read-only, want een proces dat zijn werkmap leegveegt hoort niet te kunnen pushen.
  - Bearer-tokens per client (`claude-web`, `claude-mobile`), gehasht opgeslagen, apart in te trekken. De vhost staat bewust niet achter Authelia: een MCP-client stuurt alleen een token en volgt geen loginredirect.
  - De nginx-vhost zet `Host` bewust op `localhost`. De MCP-SDK zet DNS-rebinding-bescherming automatisch aan voor een server die op loopback luistert en antwoordt anders 403 op elke `/mcp`-call, ook met een geldig token — terwijl `/healthz` gewoon 200 blijft.
  - **Bereikbaar via een ssh-tunnel, niet publiek.** Custom connectors mogen in de organisatie alleen door een admin worden aangezet; zolang dat niet kan vervalt de reden voor een publiek endpoint. De vhost staat achter `publicEndpoint` (standaard uit) en lokale clients praten met `127.0.0.1:8096` via `linny-mcp-tunnel.service` op lobos. Toegangsbewijs is ssh-toegang tot malandro plus het token.
  - **Bereikbaar vanaf Claude Mobile en Online, met je eigen Authelia-inlog als slot.** De connector doorloopt een OAuth-flow tegen Authelia (tweede factor, expliciete toestemming); nginx laat elk token valideren door `linny-mcp-authz` en wisselt het daarna om voor een **leestoken**. Wat er via je telefoon binnenkomt kan dus niets wijzigen — schrijven blijft voorbehouden aan de ssh-tunnel. Een collega die de connector aanzet komt op jouw inlogscherm en niet verder.
  - Achtergrond, valkuilen en het roteren van tokens: `docs/linny-mcp.md`.
- **Meeting-opname** (`home/module/meeting-record/`, lobos): `meetrec` neemt beide kanten van een gesprek (Teams, Slack, Jitsi) op als twee gescheiden sporen.
  - `meetrec start|stop|status|list|mix|transcribe|summarize`; een map per gesprek onder `~/Meetings/`.
  - Inkomende audio via `stream.capture.sink=true` en de microfoon via de default source: geen apparaatnamen of node-id's in het script, dus een device-wissel midden in een gesprek wordt gevolgd.
  - Rauwe WAV tijdens het gesprek, Opus 32k mono bij `stop` (~15 MB/uur in plaats van ~350 MB/uur), met `nice`/`ionice`.
  - `mix` voegt de sporen desgewenst samen tot één bestand; de sporen blijven de bron van waarheid.
  - `transcribe` draait whisper per spoor en levert één tijdgeordend transcript met sprekerlabels — sprekerscheiding komt uit de opnamestructuur, niet uit een diarisatiemodel.
  - **Overspraak van de speakers wordt uit het transcript gefilterd.** Zat je op speakers, dan pikt je microfoon de tegenpartij op en stond elke zin van de ander twee keer in het transcript — een keer goed, een keer als "ik". Een `ik`-regel valt nu af als hij in de tijd overlapt met wat de ander zegt én grotendeels uit dezelfde woorden bestaat. Het gaat maar één kant op, dus er verdwijnt nooit iets van de tegenpartij; de losse `.srt`-bestanden blijven bovendien ongefilterd staan. Het is een heuristiek op tekst en geen echo-onderdrukking op de audio: korte bevestigingen ("ja", "oké") zijn niet van overspraak te onderscheiden en verdwijnen mee. Uit te zetten met `echoFilter.enable = false`.
  - **`meetrec summarize` vat het transcript samen** tot `summary.md` — onderwerp, besluiten en actiepunten. Let op: de standaard (`claude -p`) stuurt de inhoud van je gesprek naar een externe dienst. Het draait alleen als je het zelf aanroept, en `summarizeCommand`/`summarizeArgs` laten een lokaal model toe.
  - `mix`, `transcribe` en `summarize` accepteren nu ook de kale naam die `meetrec list` toont, niet alleen een pad.
  - Neemt nooit uit zichzelf op: `start` is altijd een expliciete handeling.
- **Neerslag-indicator op het "Temperatuur & Luchtvochtigheid"-dashboard** (malandro): het dashboard toont nu ook regen, naast temperatuur en vocht.
  - Nieuwe rij **Neerslag** met "Neerslag nu" (mm/h), "Verwacht komende 2u" (mm) en een neerslag-verloopgrafiek, gevoed door de gratis **Buienradar**-integratie (radar-nowcast op de eigen locatie, dus geldig voor Ermelo zonder meetstation dichtbij).
  - Een lokaal berekend **dauwpunt** (Magnus-formule uit de buiten-sensor) is als extra lijn aan de temperatuurgrafiek toegevoegd, en voedt samen met de radar een samengestelde `sensor.neerslag_indicator` in Home Assistant met de toestanden **Regent / Bui op komst / Verzadigd / Droog**.
- **JuiceFS-metadata-dump in de rustic-backup** (`modules/rustic-backup.nix`, malandro): een engine-onafhankelijke, `juicefs load`-bare plaintext JSON-export van de JuiceFS/Nextcloud-metadata landt nu in de dagelijkse rustic→S3-snapshot — de tweede, format-onafhankelijke representatie die de spec al eiste maar die ontbrak (rustic had enkel de Postgres-schema-specifieke replica-dump).
  - Nieuwe oneshot `juicefs-meta-dump.service` draait `juicefs dump` tegen de lokale `juicefs_meta_replica`-DB (unix-socket peer-auth als `postgres`, géén nieuw secret) en schrijft `/var/backup/db/juicefs-meta-dump.json`.
  - Bewust niet live tegen bobadela1 (staat om 03:00 uit) en niet de `--backup-meta`-export uit S3 (die is client-side versleuteld → onbruikbare ciphertext). De Postgres-metadata is onversleuteld, dus de dump is schone JSON; juicefs scrubt zelf de S3-secret-key.
  - Faalt de dump (replica onbereikbaar), dan blokkeert dat de backup niet (`Wants=`, geen `Requires=`) en volgt een Signal-melding via `OnFailure=`.

- **meet.jit.si-links openen in de Jitsi desktop-app** (`home/module/jitsi-open-in-app/`, lobos): een meeting-link uit Outlook Web of Slack landt nu in `jitsi-meet-electron` in plaats van in een Firefox-tab.
  - **Firefox kan dit niet zelf.** Hij handelt `https` altijd zelf af en kent geen per-domein externe handler, dus geen enkele pref, policy of `handlers.json`-truc lost dit op — de omzetting moet ín de pagina gebeuren. Vandaar een Tampermonkey-userscript; Tampermonkey stond al declaratief in de Firefox-policy, dus er kwam geen extensie bij. De rest van de keten bestond al: `jitsi-meet-electron.desktop` is geregistreerd voor `x-scheme-handler/jitsi-meet`, en de app pakt een tweede aanroep op via zijn singleInstanceLock.
  - **Eén mechanisme dekt beide bronnen.** Slack heeft geen eigen uitgang maar doet `xdg-open`, wat via `x-scheme-handler/https` bij Firefox uitkomt. Outlook Web zit al in een tab. Beide eindigen dus in dezelfde Firefox-tab, waardoor een OS-dispatcher als standaardbrowser overbodig is.
  - **`window.stop()` vóórdat de SPA laadt**, anders vraagt Firefox óók de camera op en geef je twee keer toestemming voor dezelfde meeting.
  - **Alleen een pad van één segment geldt als kamernaam**, zodat de inlogpagina van meet.jit.si (`/v1/_cdn/auth-static/.../signin.html`) met rust blijft — daar omleiden breekt de inlogflow.
  - **Tussenpagina met twee knoppen** in plaats van blind vertrouwen op de automatische start: Firefox mág een protocol-start zonder gebruikersactie weigeren, en een echte klik werkt altijd. De tweede knop joint alsnog in de browser, nodig voor de agenda-tab van meet.jit.si — die zet de Electron-app hardcoded uit (`enableCalendarIntegration: false`), terwijl de server hem juist aan heeft staan.
  - **`policies.Handlers` voor het `jitsi-meet://`-schema** (`hosts/lobos/programs.nix`) haalt de eenmalige "welke applicatie?"-dialoog weg. Die registratie stond in maar één van de twee Firefox-profielen; een policy geldt voor alle.
  - Het userscript zelf moet éénmalig handmatig in Tampermonkey geïnstalleerd worden — userscripts leven in de extensie-opslag van de browser en zijn niet declaratief te plaatsen. Zie de README van de module.
- **Staleness-bewaking van periodiek werk** (`home/module/staleness-monitor/`, lobos): meldt dagelijks via Signal wanneer werk te lang niet is geslaagd, in plaats van bij elke losse mislukking.
  - **Twee drempels per item.** Binnen 24-48 uur wordt er alleen gemeld als een opgegeven readiness-commando slaagt, zodat het ochtendgat waarin de Nextcloud-server nog uit staat stil blijft. Na 48 uur wordt er altijd gemeld, zodat een server die dagen uit blijft alsnog een herinnering oplevert. Zonder readiness-commando vallen beide drempels samen.
  - **`nextcloud-sync` legt zijn succesmoment vast** via `ExecStartPost=` — dat draait per definitie alleen ná een geslaagde run, dus een mislukte sync laat het vorige moment ongemoeid. De mtime van dat bestand is de state; er wordt niets geparseerd.
  - **De per-mislukking-melding op `nextcloud-sync` is vervallen.** De server (bobadela1) gaat 's nachts uit om stroom te besparen en wordt 's ochtends handmatig gewekt; dat gaf elke ochtend loos alarm, met bovendien wisselende oorzaken (DNS-fout omdat de laptop zelf nog geen netwerk had, en een 502 omdat de nginx vóór Nextcloud wél draaide maar de backend niet). `remarkable-sync` houdt zijn melding per mislukking wél, want daar geeft afwezigheid al exit 0.
  - **Het meldkanaal is herbruikbaar geworden**: het verzendgedeelte van `notify-signal` is losgetrokken als `sendCommand`, zodat een melding die géén unit-fout is niet zijn eigen token-lezing en curl-implementatie nodig heeft.
  - Samenspel met de bobadela1-ochtend-wake hieronder: die dicht het ochtendgat grotendeels, maar de readiness-check blijft nuttig tijdens het 30-minuten retry-venster en wanneer de wake zelf niet slaagt.
  - Achtergrond, de reden voor twee drempels en waarom het readiness-commando op inhoud toetst in plaats van op een statuscode: `home/module/staleness-monitor/README.md`.

- **Faalmeldingen van user-services naar Signal** (`home/module/notify-signal/`, lobos): één template-unit `notify-signal@.service` die je via `Unit.OnFailure` aan elke systemd user-service hangt. Bij een fout gaat er een Signal-bericht uit met de unitnaam en de laatste vijf logregels, zodat je niet pas na een week ontdekt dat iets stilstaat.
  - Loopt via de REST API van Home Assistant (`notify.signal_maria`) in plaats van rechtstreeks via signal-cli: die REST API op malandro luistert alleen op `127.0.0.1:8088` en is vanaf lobos onbereikbaar. Een SSH-hop naar malandro was het alternatief, maar leunt op de rbw-agent — die kan gelockt zijn, en dan faalt juist de meldingsweg.
  - Token via agenix (`age.secrets.ha-token`), nooit in de nix-store.
  - Aangesloten op `remarkable-sync`. (Aanvankelijk ook op `nextcloud-sync`; dat is later dezelfde release vervangen door staleness-bewaking, zie hierboven.)

- **reMarkable-sync naar Nextcloud** (`home/module/remarkable-sync/`, lobos): een via USB aangesloten reMarkable 2 wordt elke twee minuten opgehaald naar `~/Nextcloud/reMarkable/`, waar de bestaande Nextcloud-sync het meeneemt.
  - **Ruwe backup** van de `xochitl`-map over SSH (`backup/xochitl/`): exact herstelbaar. Wordt via tar opgehaald en lokaal met rsync weggeschreven, zodat ongewijzigde bestanden niet worden aangeraakt en Nextcloud ze niet opnieuw upload.
  - **PDF-export** per document via de USB-webinterface (`documenten/`), inclusief de handgeschreven inkt — het apparaat rendert zelf, dus er is geen eigen `.rm`-renderer nodig. De mappenboom wordt gereconstrueerd uit de `parent`-verwijzingen; alleen documenten met een gewijzigde `ModifiedClient` worden opnieuw opgehaald.
  - Afwezigheid is normaal gedrag: slaapt de tablet (dan verdwijnt de complete USB-gadget) of ligt de kabel eruit, dan eindigt de sync stil met exit 0 in plaats van te falen.
  - `hosts/lobos/remarkable-network.nix` voegt een NetworkManager-profiel toe dat op **MAC-adres** is vastgezet. NetworkManager laat de gadget-interface anders op `disconnected` staan, en een kaal `nmcli device connect` kan het profiel van een andere interface afpakken.
  - Achtergrond en valkuilen staan in `docs/remarkable.md`: een afgebroken download legt de webserver van xochitl plat tot die herstart, en `error -71` in de kernellog betekent een defecte USB-kabel, geen softwareprobleem.

- **bobadela1 ochtend-wake** (`modules/wake-bobadela1/`, malandro): malandro wekt bobadela1 elke ochtend 09:00 automatisch via Wake-on-LAN — het complement van de bestaande 23:00-shutdown, zodat Nextcloud 's ochtends vanzelf beschikbaar is (voorheen handwerk).
  - Doorzettend: 30 minuten lang proberen met een WoL-burst elke 5 minuten (`systemd`-timer, `Persistent=true`, dagelijks incl. weekend).
  - Succescriterium is **Nextcloud zelf**, niet alleen ping: pas klaar als `status.php` HTTP 200 geeft met `installed:true` en `maintenance:false`. Idempotent — al gezond → geen packet.
  - **Signal-melding bij falen** met onderscheid: host kwam niet op (geen ping) versus host op maar Nextcloud niet gezond. Best-effort via de bestaande signal-cli REST API.
  - Eén gedeelde bron: de root-service gebruikt het store-pad; `wake-bobadela1` staat ook in `~/bin` (home-manager) voor handmatig wekken.
- **Lynis-beveiligingsbaseline voor lobos** (`hosts/lobos/security-hardening.nix`): hardening-index van 64 naar 72.
  - `nftables` toegevoegd aan de systeempakketten, waardoor audittooling de al draaiende firewall weer detecteert (was een vals negatief: NixOS bouwt iptables als kernelmodule en het `nft`-binary ontbrak in PATH). Het filtergedrag is ongewijzigd.
  - `security.audit.rules` met gerichte watches op `/etc/passwd`, `/etc/shadow`, `/etc/group`, `/etc/sudoers` en op het laden van kernelmodules. De audit-daemon draaide voorheen met een lege regelset: wel overhead, geen opbrengst.
  - Twaalf gehardende kernelparameters via `boot.kernel.sysctl` (bestandsbescherming, suid-coredumps, kernel-pointer-restrictie, BPF-JIT-hardening, ICMP-redirects en martian-logging). Vijf parameters uit het scanprofiel zijn bewust niet gezet en staan met reden gedocumenteerd in de module -- twee ervan zouden de WiFi-resume-hack en het Docker-containernetwerk breken.
- **tmux notepad-shortcut**: Nieuwe tmux-binding `prefix + N` toggelt tussen de smug `notepad`-werkomgeving (vim/LinnyStart + git-sync + hugo op poort 1314) en de hoofdsessie `main`. Zit je in notepad → terug naar `main`; zit je elders → naar notepad (idempotent gestart via `smug start notepad --detach` als de sessie nog niet draait). Gebruikt `switch-client` (blijvende sessie) i.p.v. een popup, en richt zich op de echte sessienaam `TorrLinny` die `notepad.yml` aanmaakt.
- **Nextcloud op JuiceFS/S3** (`nxc.toorren.net`, host bobadela1): de Nextcloud AIO-datadir draait nu op een JuiceFS-filesystem met de bestandsdata in AWS S3 (`s3://wto-s3-bucket/juicefs/`) en de metadata in een lokale PostgreSQL 16. JuiceFS levert echte POSIX-semantiek (atomic rename, flock) — veilig als datadir, anders dan naïef S3-via-FUSE.
  - **Client-side encryptie** (`aes256gcm-rsa`): alle data staat versleuteld in S3 (geverifieerd ciphertext).
  - **Metadata-DR via PostgreSQL logical replication**: bobadela1 (publisher) → malandro (subscriber, db `juicefs_meta_replica`), live gesynct. Automatisch mee in de rustic-backup via `pg_dumpall`, plus JuiceFS' eigen `--backup-meta` uur-dump naar S3.
  - Eigen IAM-user (`juicefs-nextcloud`) write-scoped op de `juicefs/`-prefix; secrets via agenix (`secrets/juicefs-*.age`). systemd-mount met boot-ordering vóór de AIO-containers (geen split-brain).
  - Migratie van 4,2 GiB byte-perfect (`files:scan`: 0 verschillen). Runbook + provisioning in `hosts/bobadela1/`.
- **S3-bucket dichtgezet**: Block Public Access aangezet op `wto-s3-bucket` — persoonlijke data en backups zijn niet langer anoniem publiek leesbaar (eerdere `DirectReads`-policy stond bucket-breed open).
- **Torrlinny notities-web** (`linny.toorren.net`): de privé Hugo-repo `torreirow/torrlinny` wordt ontsloten als een strakke, doorzoekbare statische site achter Authelia, die automatisch herbouwt bij een push naar `main`.
  - Gebouwd met de gedeelde **[linny-web-theme](https://github.com/torreirow/linny-web-theme)** Hugo-module (bundelt geekdoc + de Linny-layouts: taxonomie-zijbalk, Created/Updated-datums, overzichtspagina's). Torrlinny's `hugo-web.yaml` importeert de module; de build haalt 'm met `hugo mod get` (Go in de service-PATH). Géén eigen overlay meer op malandro.
  - **Full-text zoeken** (geekdoc, ingebouwd) + taxonomie-navigatie (customer/project/type/tags) + twee paginated overzichten (op titel/datum) + per-notitie Created (`crdate`) + Updated (git `.Lastmod`).
  - **fence.py**: box-drawing CLI-output (bv. `aws … --output table`) wordt in een ```text-fence gewikkeld (in-place op de wegwerp-checkout, `.git` intact voor `enableGitInfo`).
  - Runtime build-service (git → `hugo mod get` → fence → `hugo --minify` → **atomic symlink-swap**, **keep-last-good**) met een timer + change-detectie; géén `nixos-rebuild` per notitie-wijziging.
  - Read-only SSH deploy key via agenix (`secrets/torrlinny-deploy-key.age`); nginx-vhost achter Authelia.
- **linny-web-theme** (nieuwe repo `github.com/torreirow/linny-web-theme`, publiek, Hugo-Module): de torrlinny-web-view als herbruikbare Hugo-theme voor álle Linny-notebooks. Vendort geekdoc's prebuilt release (MIT) + de Linny-layouts/overzichtspagina's; één `hugo mod get`. Opgenomen in `linden-project/linny-notebook-template` (PR) zodat elk nieuw notebook de web-view out-of-the-box heeft.
- **Nextcloud sync (home-manager)**: Nieuwe module `services.nextcloud-sync` (`home/module/nextcloud-sync/`) om per user een headless Nextcloud-sync in te regelen met `nextcloudcmd`. Elk sync-paar onder `syncs.<naam>` levert een oneshot `systemd.user.service` + `.timer`. Geïmporteerd in `wtoorren@linuxdesktop`; standaard uit (`enable = false`).
  - Auth via `nextcloudcmd --non-interactive` dat `$NC_USER`/`$NC_PASSWORD` uit een handmatig EnvironmentFile (`~/.config/nextcloud-sync/credentials`, 0600) leest — nooit in de nix-store of git
  - Timer-cadans via `OnUnitActiveSec` (default 10 min, geen overlap) + eerste run 2 min na login
  - Opties per sync: `serverUrl`, `localPath` (`~/` wordt geëxpandeerd), `remotePath` (`--path`), `interval`, `excludeFile`, `trust`, `extraArgs`
  - Activeren vereist eenmalig een handmatig credentials-bestand met een Nextcloud **app-password**
- **Wayle clipboard dropdown**: Clipboard history icoon in de wayle-bar rechtsboven, naast planify. Klikken opent een native GTK4 dropdown met alle entries van `cliphist`. Klik op een entry → gekopieerd naar clipboard en dropdown sluit. Vervangt niet de `Ctrl+Super+C` fuzzel picker — beide bestaan naast elkaar.
  - Nieuw Rust/Relm4 component in de wayle fork (`crates/wayle-shell/src/shell/bar/dropdowns/clipboard/`)
  - Entries worden geladen via `cliphist list` op popover open-event (geen polling)
  - Selectie via `cliphist decode | wl-copy` zonder shell-escaping problemen
  - `edit-copy-symbolic` icoon in de bar layout
- **Hyprland font scaling**: X11/XWayland apps tonen nu dezelfde tekstgrootte als Wayland apps via `Xft.dpi = 120` (96 × monitor scale 1.25). Daarnaast zijn er drie keybindings voor runtime tekstgrootte-aanpassing via `gsettings text-scaling-factor` met visuele feedback:
  - `Super+Ctrl+Shift+=` — tekst groter (+0.1, max 2.0)
  - `Super+Ctrl+Shift+-` — tekst kleiner (-0.1, min 0.8)
  - `Super+Ctrl+Shift+0` — reset naar standaard (1.0)
- **Hyprland workspace-monitor binding**: Workspaces 1-10 zijn persistent en worden dynamisch aan de externe monitor gekoppeld. WS 1, 4, 6, 8, 10 landen op het externe scherm; WS 2, 3, 5, 7, 9 op de laptop. Werkt automatisch thuis én op kantoor ongeacht de poortnaam (HDMI-A-1, DP-10, etc.) via een `workspace-binder` service die monitor-events afluistert. Apps Slack/Teams → WS 3, Firefox → WS 4.
- **Wayle weather `location-name` override**: Voeg `location-name` config optie toe aan de wayle weather module via een lokale fork. Hiermee is het mogelijk coördinaten te gebruiken voor accurate weerdata terwijl een leesbare naam in de dropdown header wordt getoond (bijv. `location-name = "Ermelo"`). Oplossing voor het probleem dat coördinaten een lege/incorrecte naam gaven, en een stadsnaam de verkeerde stad opleverde (Open-Meteo geocoding geeft de Zuidafrikaanse Ermelo vóór de Nederlandse).
  - Nix overlay toegevoegd (`overlays/wayle.nix`) voor lokale wayle fork
  - `location-name` veld toegevoegd aan `WeatherConfig` schema in de fork
  - Weather dropdown header toont nu geconfigureerde naam i.p.v. API-resultaat

### Removed
- **Dode `configuration.nix` in de repo-root** (205 regels): werd nergens geïmporteerd — `flake.nix` gebruikt `hosts/<host>/configuration.nix` — en bevatte bovendien een syntaxfout (`wireplumber.enable = true;A`), dus hij zou niet eens evalueren. Had al twee keer tot verwarring geleid, o.a. rond een `alsa-card-profiles`-instelling en een systeembrede `atuin` die nooit actief zijn geweest.
- **OpenSpec-change `jitsi-meet-malandro` geannuleerd** (gearchiveerd als `2026-09-18-jitsi-meet-malandro`): Jitsi zelf hosten op malandro gaat niet door wegens onvoldoende resources; de desktop-client op lobos blijft. De delta-specs zijn bewust **niet** naar de hoofdspecs gesynct — ze beschrijven een capability die niet draait. Op malandro draait geen enkele jitsi-component meer (geverifieerd op units, containers, poorten, nginx-vhost en firewall); wel staan er nog dode state-dirs `/var/lib/jitsi-meet/` en `/var/lib/prosody/` met secrets uit de teruggedraaide deploy van 2026-08-28.
- **`modules/hardening.nix`**: werd nergens geimporteerd en was bovendien onbouwbaar geworden -- `chkrootkit` is uit nixpkgs verwijderd ("unmaintained and archived upstream and didn't even work on NixOS") en `rkhunter` bestaat er evenmin nog. Er is bewust geen malware-scanner voor in de plaats gekomen.

### Fixed
- **Atuin-versie vastgezet op wat de history-database aankan**: de `unstable`-input stond gepind op een nixpkgs van 10 september met atuin 18.19.0, terwijl de draaiende generatie 18.21.0 gebruikte en de database al had gemigreerd (`migration 20260818000000`). Elke `home-manager switch` viel daardoor terug op 18.19.0, waarop de atuin-daemon crashte en de terminal onbruikbaar werd. `unstable` bijgewerkt naar 20 september, dat weer atuin 18.21.0 levert.
- **Dode netwerk-afhankelijkheid in de Nextcloud-sync-unit** (`home/module/nextcloud-sync/`): `After`/`Wants=network-online.target` stond in de user-unit, maar die target bestaat daar niet (`LoadState=not-found`) en deed dus niets. Het suggereerde een wachtgedrag dat er niet was — de sync vuurde op dezelfde seconde als het ontwaken uit suspend, met de wifi nog niet geassocieerd.
- **Nextcloud-sync logde niets bij een fout** (`home/module/nextcloud-sync/`): `--silent` stond hardgecodeerd aan, waardoor `nextcloudcmd` ook bij mislukking zweeg. Daardoor bleef de sync op lobos van 9 tot 16 september onopgemerkt kapot — 419 mislukte runs, nul geslaagde, en in de journal alleen "Failed to start" zonder reden. De vlag zit nu achter een nieuwe optie `quiet` die standaard uit staat, en er is een `onFailure`-haak bijgekomen.
- **Dode wachtwoordbeleid-configuratie in `hosts/lobos/configuration.nix`**: een uitgecommentarieerd `security.pam.loginLimits`-blok met `PASS_MAX_DAYS`/`PASS_MIN_DAYS` verwijderd. Die optie schrijft naar `limits.conf` (ulimits) en nooit naar `login.defs`, dus het zou ook actief niets gedaan hebben.
- **Wayle weather crash bij Refresh**: `trigger_refresh()` in de wayle fork gebruikte `LocationQuery::city()` ongeacht de locatie-invoer, waardoor coördinaten (`"52.2983,5.6222"`) werden doorgegeven aan de Open-Meteo geocoding API als plaatsnaam — resulterend in `location not found`. De fix past dezelfde coördinatendetectie toe (`split_once(',')` → `parse::<f64>()`) als de rest van de codebase.
- **SubtitleEdit Ctrl-X/Ctrl-V clipboard**: `autocutsel` toegevoegd aan Hyprland exec-once om de X11 clipboard actief te houden. SubtitleEdit draait via Mono/XWayland en verliest de clipboard selection zodra de muisknop wordt losgelaten; `autocutsel` synchroniseert de X11 PRIMARY selection naar de clipboard continu.
