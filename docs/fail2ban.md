# Fail2ban (malandro)

modules/fail2ban.nix, de jails en de NixOS 25.11-opties die NIET op top-level bestaan.

> Verplaatst uit CLAUDE.md (Huidige Status) om de sessie-context slank te houden.

#### 2. Fail2ban configuratie (malandro)
- **Nieuw bestand:** `modules/fail2ban.nix`
- **Status:** Module aangemaakt en toegevoegd aan malandro configuratie

**Configuratie details:**
- SSH jail: 5 pogingen binnen 10 min → 10 min ban
- Nginx jails: Automatisch actief als nginx enabled is
- Whitelist: 192.168.2.0/24 (lokaal netwerk)
- Backend: systemd (automatisch, geen expliciete configuratie nodig)

**NixOS 25.11 specifiek:**
- ❌ `services.fail2ban.backend` bestaat niet meer
- ❌ `services.fail2ban.maxretry` bestaat niet op top-level
- ❌ `services.fail2ban.bantime` bestaat niet op top-level
- ❌ `services.fail2ban.findtime` bestaat niet op top-level
- ✅ Deze opties werken WEL binnen jail configuraties
- ✅ `ignoreIP`, `banaction`, `banaction-allports` werken op top-level

#### 3. Jail `nginx-scanner` (2026-10-19)
Aanleiding: scanner 45.61.187.50 probeerde op 8 sep, 16 sep en 18 okt Joomla-exploits (JCE, SP Page
Builder). De bestaande nginx-jails zagen niets: die matchen auth-/limit-fouten uit de journal
(`error_log stderr`), geen 404-scans in het access-log.

- **Bron:** `/var/log/nginx/access.log` als bestand → `backend = auto` in de jail (de rest staat
  op `systemd`, het access-log komt niet in de journal).
- **Filter:** 4xx op `.php`, `wp-`, `xmlrpc`, `/administrator/`, `com_`, `/.env`, `/.git/`, ... plus
  elke `POST /index.php?option=com_jce|sppagebuilder|...`. 5 hits in 10 min → ban van 1 dag.
- **Valkuil (getoetst op 5 maanden log):** de eigen Nextcloud-client krijgt legitiem 404's op
  `/ocs/v2.php/apps/terms_of_service/...`. Daarom tellen alleen requests zonder ingelogde gebruiker
  (`- - [`) en zijn `/ocs`, `/remote.php`, `/index.php/`, `/status.php`, `/public.php`, `/apps/`
  uitgezonderd.
- **Logformaat:** nginx logt sinds dezelfde wijziging `combined` + `host=$host` **aan het eind** van
  de regel (`modules/nginx.nix`). Zet de host nooit vooraan: dan breken de `^<HOST>`-regexen.
- **Testen:** `fail2ban-regex /var/log/nginx/access.log /etc/fail2ban/filter.d/nginx-scanner.conf`
- **Evaluatie 2026-11-09 (3 weken live):** 427 bans, 353 unieke IP's, 86 tegelijk gebanned. Geen
  eigen IP's (82.170.93.180 thuis-WAN, 82.172.137.171, LAN, Nebula) en geen HA-`ip_bans.yaml`.
  "Legitiem" ogende 2xx/3xx van gebande IP's waren scanners die redirects volgen of de Authelia-
  loginpagina laden; de Googlebot/DuckAssistBot-user-agents kwamen van GCP/hosting (34.x, 45.138.x),
  niet van echte crawlers. Meest getroffen vhosts: toorren.net, auth, stichtingwittevelden.nl,
  grafana.dutchyland.net, docs. Conclusie: jail ongewijzigd laten.

#### 4. Jail `anubis-honeypot` + 444 voor scannerpaden (2026-12-10)
Aanleiding: 446 honeypot-hits van 260 unieke IP's in 4 dagen (alle op toorren.net), en
10.595 requests naar `/.env`, `/.git`, `.sql`, `.zip` en wp-config. De bestaande jails zagen
die probes niet: ze kregen een **302** naar Authelia (of de Anubis-challenge met 200), en
`nginx-scanner` matchte alleen 400/401/403/404.

- **`anubis-honeypot`:** elke hit op `/.within.website/x/cmd/anubis/api/honeypot/` is
  `maxretry = 1` → 1 week ban. Anubis zet die link in een `<script type="ignore">`-blok; een
  browser parseert dat nooit, een HTML-parser volgt hem wel. **Ook zoekmachines zijn niet
  uitgezonderd:** evergreen Googlebot/bingbot voeren JavaScript uit en volgen de link, dus die
  belanden in dezelfde ban. Gevolg: de sites verdwijnen op termijn uit de index. Wil je dat
  niet, zet dan een `ignoreregex` op de crawler-UA's (bewust niet gedaan).
- **`nginx-scanner` uitgebreid:** matcht nu ook status **444** en elk dotfile-pad behalve
  `/.well-known/` en `/.within.website/` (Anubis zelf).
- **nginx geeft 444 i.p.v. 404** op dotfiles en bekende scannerpaden
  (`wp-config`, `xmlrpc.php`, `phpmyadmin`, `cgi-bin`, `actuator`, `owa`, ...), via
  `probeLocations` in `modules/ai-blocklist/default.nix`. Zo krijgt een scanner geen
  antwoord én telt de hit meteen mee voor de jail.
- **Anubis strenger** (`modules/nginx-wouter-resume.nix`): `DIFFICULTY` 4 → 5,
  `COOKIE_EXPIRATION_TIME = "24h"` (was 7 dagen) en een expliciete DENY-regel voor de
  AI/SEO-user-agents uit de ai-blocklist.

**Valkuil:** de dotfile-regex gebruikt een negatieve lookahead
(`^/\.(?!well-known(?:/|$)|within\.website(?:/|$))`). Zonder die uitzondering blokkeer je
`/.well-known/` én Anubis' eigen `/.within.website/`-paden, waardoor de challengepagina het
niet meer doet.

**Testen:** `sudo fail2ban-regex /var/log/nginx/access.log /etc/fail2ban/filter.d/anubis-honeypot.conf`
en `curl -sk -o /dev/null -w '%{http_code}\n' https://toorren.net/.env` (lege reply = 444).

## Commandos


### Fail2ban (malandro)
```bash
# Status van alle jails
sudo fail2ban-client status

# Details van specifieke jail
sudo fail2ban-client status sshd
sudo fail2ban-client status nginx-http-auth

# Gebande IPs
sudo fail2ban-client banned

# Logs volgen
sudo journalctl -u fail2ban -f

# IP handmatig bannen/unbannen
sudo fail2ban-client set sshd banip 1.2.3.4
sudo fail2ban-client set sshd unbanip 1.2.3.4
```
