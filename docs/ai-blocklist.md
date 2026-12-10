# AI-crawler-blokkade (malandro)

Module: `modules/ai-blocklist/` (`default.nix` + `update-ai-blocklist.py`), sites in
`hosts/malandro/configuration.nix` onder `services.aiBlocklist.sites`. Sinds 2026-11-02.

## Wat het doet

- `ai-blocklist.service` (oneshot, dagelijks via `ai-blocklist.timer`, ook bij boot) haalt
  `ai-robots-txt/ai.robots.txt` `robots.json` op en schrijft naar `/var/lib/ai-blocklist/`:
  - `ai-bots-map.conf` — `map $http_user_agent $ai_bot`, geïncludeerd in `commonHttpConfig`
  - `robots/<vhost>.txt` — de **bestaande** `robots.txt` uit de webroot, aangevuld met een
    Disallow-groep voor elke AI-bot die er nog niet in staat
  - `robots.json` — cache van de laatst geslaagde lijst
- Per site: `location = /robots.txt` (alias naar het gegenereerde bestand, ook bereikbaar voor
  AI-bots) en `if ($ai_bot) { return 403; }` in `/` en de `extraLocations`.
- Per site ook `probeLocations`: `return 444` voor dotfiles (`/.env`, `/.git/...`,
  `/.aws/...`) en bekende scannerpaden (`wp-config`, `xmlrpc.php`, `phpmyadmin`, `cgi-bin`,
  `actuator`, `owa`, ...). `/.well-known/` en `/.within.website/` (Anubis) blijven vrij via een
  negatieve lookahead. Sinds 2026-12-10; de 444's tellen mee in de fail2ban-jail
  `nginx-scanner` (zie `docs/fail2ban.md`).
- **Zoekmachines** (`services.aiBlocklist.searchBots`, standaard Googlebot, bingbot,
  DuckDuckBot, Applebot, YandexBot, Baiduspider, PetalBot, SeznamBot, Qwantbot, Sogou en
  Slurp) krijgen op elke site 403. Die staan niet in de ai.robots.txt-bronlijst, dus de module
  zet een eigen `map $http_user_agent $search_bot` in `commonHttpConfig`; de dagelijkse update
  overschrijft alleen `ai-bots-map.conf`. Gevolg: de sites verdwijnen uit de index. Uitzetten:
  `services.aiBlocklist.searchBots = [ ];`. `robots.txt` blijft voor ze bereikbaar (eigen
  location, buiten de blokkade).
- Per site `allowAgents = [ ... ]`: die bots krijgen op díe site geen 403 en geen Disallow in
  `robots.txt`. De module zet daarvoor in `commonHttpConfig` een afgeleide map
  `$ai_bot_<vhost>` (`default $ai_bot;` + de vrijgegeven namen → `0`) en de site toetst die
  variabele. Sites zonder `allowAgents` gebruiken gewoon `$ai_bot`. Een naam die niet in de
  botlijst staat geeft een waarschuwing in het journal.
- `ai-blocklist.path` draait de service opnieuw zodra een `robots.txt` in een webroot wordt
  herschreven (release.sh). `touch` alleen triggert niet (`PathChanged` = close-after-write).

## Sites

| vhost                     | sitemap | noindex | extra                                             |
| ------------------------- | ------- | ------- | ------------------------------------------------- |
| toorren.net               | ja      | nee     | `~ \.php$`, `~* ^/errors/.*\.png$`                 |
| wereldvanbegrip.nl        | ja      | nee     |                                                   |
| cckafe.com                | nee     | nee     | `allowAgents`: facebookexternalhit; asset-regexen |
| test.cckafe.com           | nee     | **ja**  | asset-regexen                                     |
| boaz.toorren.net          | nee     | **ja**  | `X-Robots-Tag: noindex, nofollow`                 |
| cv-jolijn.toorren.net     | nee     | **ja**  | `X-Robots-Tag: noindex, nofollow`                 |
| noraly.toorren.net        | nee     | **ja**  | `X-Robots-Tag: noindex, nofollow`                 |
| wouter-resume.toorren.net | nee     | **ja**  | `X-Robots-Tag: noindex, nofollow`                 |
| grainwork.dutchyland.net  | nee     | nee     | publieke paden (`/welkom/`, assets)               |

Bewust niet: alles achter Authelia (wouter), de catch-all `_`, mailer, nxc.

## Valkuilen

- **Regex-locations erven de `if` niet.** De blokkade staat in `location /` en in de locations
  uit `extraLocations`. Een `location ~ …` / `~* …` gaat in nginx vóór `location /` en heeft de
  `if` dus niet: die bestanden gaan gewoon met 200 naar AI-bots. Daarom staan de asset-locations
  van cckafe.com/test.cckafe.com (uit `modules/cckafe.nix`) en `~* ^/errors/.*\.png$` van
  toorren.net expliciet in `extraLocations`. Komt er een regex-location bij op een geblokkeerde
  vhost, zet die daar dan ook bij; controleer met
  `curl -A 'GPTBot/1.2' https://<host>/<asset>` → 403 en met een browser-UA → 200.
- **Open `User-agent: *`-groep.** toorren.net had alleen `User-agent: *` zonder regel. Direct
  daarachter `User-agent: GPTBot` + `Disallow: /` maakt er één groep van → Google ook geblokkeerd.
  Het script sluit zo'n groep af met `Allow: /`.
- **Geen extra `User-agent: *` als die al bestaat** — Google voegt dubbele groepen samen en
  `Allow: /` wint dan van `Disallow: /` (zou cv-jolijn openzetten).
- **Hoofdletterduplicaten in de bronlijst** (`Webzio-Extended`/`webzio-extended`): ontdubbelen op
  kleine letters met vaste sortering, anders verschilt de uitvoer per run (hash-randomisatie) en
  herlaadt nginx elke dag.
- `facebookexternalhit` staat in de bronlijst → link-previews op Facebook/Messenger/Instagram
  krijgen 403. Per site vrijgeven met `allowAgents` (zo gedaan voor cckafe.com), **niet** via
  `ALLOWLIST` in het script: die geldt voor alle sites. `meta-externalagent`/`FacebookBot`
  blijven geblokkeerd. Facebook cachet een eerdere 403: na de switch in de
  [Sharing Debugger](https://developers.facebook.com/tools/debug/) "Scrape Again" doen.
- Gebruikersagenten met generieke namen in de lijst (`Code`, `Dot`, `Spider`, `Cursor`) matchen
  met `\b…\b`; gewone browsers raken ze niet (getest met Firefox/Chrome).

## Commando's

```bash
sudo systemctl start ai-blocklist.service
journalctl -u ai-blocklist.service -n 20
systemctl list-timers ai-blocklist.timer
curl -s -o /dev/null -w '%{http_code}\n' -A 'GPTBot/1.2' https://toorren.net/   # 403
curl -s -A 'GPTBot/1.2' https://toorren.net/robots.txt | head                  # 200
# allowAgents (cckafe.com): na switch eerst de service draaien voor de nieuwe robots.txt
curl -s -o /dev/null -w '%{http_code}\n' -A 'facebookexternalhit/1.1' https://cckafe.com/  # 200
curl -s -o /dev/null -w '%{http_code}\n' -A 'facebookexternalhit/1.1' https://toorren.net/ # 403
curl -s https://cckafe.com/robots.txt | grep -i facebookexternalhit             # niets
# assets: regex-locations staan in extraLocations, anders 200 i.p.v. 403
asset=$(curl -s https://cckafe.com/ | grep -oE '/css/[^"]+\.css' | head -1)
curl -s -o /dev/null -w '%{http_code}\n' -A 'GPTBot/1.2' "https://cckafe.com$asset"    # 403
curl -s -o /dev/null -w '%{http_code}\n' -A 'Mozilla/5.0' "https://cckafe.com$asset"   # 200
```

## Terugdraaien

`../../modules/ai-blocklist` en het `services.aiBlocklist.sites`-blok uit
`hosts/malandro/configuration.nix` halen, `nixos-rebuild switch`, daarna
`sudo rm -rf /var/lib/ai-blocklist`. De robots.txt-bestanden in de webroots zijn nooit aangeraakt.
