# IT-Tools (ittools.toorren.net) eigen image

Eigen sharevb-fork image, container-poort 8085:8080, figlet-fonts, uitrollen/terugrollen.

> Verplaatst uit CLAUDE.md (Huidige Status) om de sessie-context slank te houden.

### Sessie 2026-10-02 - IT-Tools naar eigen image (sharevb-fork) - LIVE EN GETEST

**Doel:** `ittools.toorren.net` van het stilgevallen `corentinth/it-tools` naar een eigen build.
OpenSpec change `ittools-own-image`, PR #95.

**Ketting:** repo `torreirow/it-tools` is een fork van `sharevb/it-tools` (default branch
`chore/all-my-stuffs`). Elke push daarop bouwt via `.github/workflows/torreirow-docker-ghcr.yml`
het image `ghcr.io/torreirow/it-tools:latest` (+ `sha-<short>`), publiek, alleen amd64. De
sharevb-workflows staan in die fork uit (repo-instelling, niet in git). Zie `FORK.md` daar.

**Doorgevoerd in `modules/ittools.nix`:**
- `image = "ghcr.io/torreirow/it-tools:latest"`, `pull = "always"`.
- `ports = [ "127.0.0.1:8085:8080" ]`. Het sharevb-image draait `nginx-unprivileged` op **8080**.
  Loopback, want Docker-poorten omzeilen de NixOS-firewall: met `0.0.0.0` was it-tools op het LAN
  bereikbaar **zonder Authelia**.
- De `sub_filter`-location (`*.js`) en de `/figlet-fonts/`-proxy naar unpkg zijn weg. Het image
  levert de figlet-fonts zelf onder `/figlet-fonts`, en de oude proxy zou die onderscheppen.
- Toegang: Authelia-regel `group:office`, `two_factor` (uit de RBAC-redesign, #96).

**Uitrollen van een nieuwe it-tools-build:** `sudo systemctl restart docker-it-tools`. Een
`nixos-rebuild switch` zonder wijziging in de container-definitie herstart hem niet. Terugrollen:
zet tijdelijk `image = "ghcr.io/torreirow/it-tools:sha-<vorige>"` en switch.

**Geverifieerd vóór de deploy:** de generatie op malandro was bit-voor-bit gelijk aan de build van
`main` (`f9b1072`). `diff -rq` tussen main en de branch: alleen `docker-it-tools.service`, nginx en
`status-page/configured.json` (image + poort).

**Gedeployed:** `nixos-rebuild switch --flake .#malandro` op `5737dca`, generatie **564**. Daarbij
werd alleen `nginx` herstart en `docker-it-tools` gestart. Live geverifieerd:
- `docker ps`: `ghcr.io/torreirow/it-tools:latest  127.0.0.1:8085->8080/tcp`
- `https://ittools.toorren.net/` → 302 naar `auth.toorren.net`
- loopback `:8085` → 200, met `Cross-Origin-Embedder-Policy: require-corp`
- vanaf de laptop op het LAN (`192.168.2.25`): `http://192.168.2.52:8085/` → timeout (`:443` wel bereikbaar)
- via een ssh-tunnel met Playwright: de argon2-hash heeft het Authelia-formaat, ASCII-art wordt
  getekend, en de fonts komen uit het image zelf (`/figlet-fonts/Standard.flf` 200), niet van unpkg

### Sessie 2026-12-07 - Refresh-lus: statische assets buiten auth_request

**Symptoom:** de pagina herlaadt zichzelf doorlopend, "vooral als je iets typt in de zoekbalk"
(de command palette). Soms zie je de app, soms de loginpagina.

**Bewijs (nginx access.log + `journalctl -u authelia-main`, 07-12 10:25):** alle subresource-
requests van de browser (Firefox 161, `82.170.93.180`) kregen `302` naar
`auth.toorren.net/?rd=...`; Authelia logde `not authorized to user <anonymous>` voor
`/assets/*.js`, `/sw.js`, `/tools-*.json` en `/home.custom.md`. De `GET /` zelf staat niet in de
log: die kwam uit de service worker (NavigationRoute op de geprecachte `index.html`). In ~4
seconden vier pagina-loads met telkens dezelfde 8 icoonchunks, daarna stopte het serververkeer
maar ging de lus client-side door.

**Keten:**
1. Authelia-sessie valt weg (`session.cookies[].inactivity = "5m"`, `modules/authelia.nix`).
2. `auth_request` op de it-tools-vhost geeft elke chunk een 401 → `error_page 401` → 302 naar de
   portal.
3. De service worker (`vite-plugin-pwa`, `CacheFirst` op `request.destination === 'script'` met
   `cacheableResponse.statuses: [0, 200]`) volgt die redirect, krijgt de login-HTML (200) en
   cachet die onder de `.js`-URL. Vanaf dat moment is die chunk permanent "stuk", ook na
   opnieuw inloggen.
4. Elke mislukte dynamische import dispatcht `vite:preloadError`; `src/main.ts` van de fork doet
   dan `setTimeout(() => window.location.reload(), 100)`. De SW serveert de oude shell opnieuw →
   oneindige refresh-lus. Typen in de palette rendert nieuwe icoonchunks en triggert de import
   (en dus de reload) meteen.

**Fix in `modules/ittools.nix`:** de statische build-output staat buiten `auth_request` in een
regex-location (`/assets/`, `/figlet-fonts/`, `/sw.js`, `/workbox-*.js`, `manifest.webmanifest`,
favicons, `tools-filter.json`, `tools-settings.json`, `external-tools.json`, `home.custom.md`).
`/` en onbekende paden blijven achter Authelia (gecontroleerd met een losse nginx op 18099:
`/` → 302, `/assets/index-*.js` → 200). `sw.js` heeft een exacte location met
`Cache-Control: no-store` zodat een nieuwe build altijd door de SW-updatecheck komt.

**Eenmalig per browser:** site-data van `ittools.toorren.net` wissen (F12 → Storage →
"Clear site data", of Instellingen → Privacy → Cookies en websitegegevens → Gegevens beheren).
De vergiftigde `app-chunks`-cache overleeft de serverfix anders gewoon.

**Niet gedaan (bewust):** de fork patchen (reload-cooldown op `vite:preloadError`, of niet-JS-
responsen niet cachen). De nginx-fix haalt de trigger weg; een cooldown in de fork zou de lus
alleen dempen. Wel een kandidaat als dit nog eens via een andere route (bijv. een chunk-404
tijdens een deploy) optreedt.

