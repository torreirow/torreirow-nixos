# Vuln radar (vulns.toorren.net)

Versiebewust CVE-dashboard op malandro. Leest een gedeclareerde inventaris, matcht per
package de geïnstalleerde versie tegen distro-/vendor-data en toont alleen CVE's waarvoor
`installed < fixed` geldt. FreshRSS wordt read-only gebruikt voor titel/link/context.

## Toegang

- URL: <https://vulns.toorren.net> (Authelia-forward-auth, groep `monitoring`)
- Service: `127.0.0.1:9101`, systemd-unit `vuln-radar`
- JSON: `https://vulns.toorren.net/vulns.json`
- Data/cache: `/var/lib/vuln-radar/cache.sqlite`
- FreshRSS-DB: `/var/lib/freshrss/users/wouter/db.sqlite` (read-only)

## Asset-schema

Eén host heeft een OS/release en packages per bron. Dezelfde package in meerdere bronnen is
een configuratiefout.

```nix
services.vuln-radar.assets.malandro = {
  os = "nixos";
  release = "26.05";
  nix = {
    nginx = "1.30.7";
    php = "8.4.27";
    linux = "6.18.63";
  };
};
```

Externe of gemengde host via JSON:

```json
{
  "klant-a": {
    "os": "debian",
    "release": "trixie",
    "esm": false,
    "dpkg": { "openssl": "3.5.7-1~deb13u3" },
    "nix": { "apache2": "2.4.67", "php": "8.3.37" },
    "upstream": {}
  }
}
```

`extraAssetsFile` wijst naar zo'n JSON; `extraAssets` is dezelfde vorm als attrs (gebruikt
door de flake voor de eigen hosts).

## Bronnen en matching

| Bron | Gebruikt voor |
|---|---|
| Debian Security Tracker | `dpkg` op Debian, fixed version per release |
| Ubuntu CVE/USN-API | `dpkg` op Ubuntu, ESM-pocket gerespecteerd |
| PHP-changelog | `php` (upstream/nix), fixed per minor |
| nginx security advisories | `nginx` (upstream/nix) |
| Apache httpd advisories | `apache2`/`httpd` (upstream/nix) |
| OpenSSL advisories | `openssl` (upstream/nix), fixed per branch (3.5, 3.6, 4.x) |
| CISA KEV | exploitatie-indicator |
| vulnix | NixOS-packages (als JSON aanwezig) |

Alleen `installed < fixed` wordt een treffer. Ontbreekt een fixed version of bron, dan gaat
het naar de teller **onbekend** en niet naar de groene lijst.

Voor `openssl` en `php` gaat de upstream-bron vóór vulnix: de advisoriespagina noemt per CVE
de getroffen branches als `from X before Y` (Y = eerstvolgende release met de fix), dus 3.5.9
levert alleen CVE's op die in 3.5.10 of later zijn gefixt. CVE's die de 3.5-tak nooit raakten
(bv. alleen 3.6/4.0) vallen daarmee af. Bij `php` voorkomt dat de valse vulnix-treffers
(naam-match op bv. `php-calendar` en `php-imap`). Alleen als de bron niet op te halen is valt
de matcher terug op de vulnix-lijst (fixed `onbekend`).

## Eigen hosts

De flake genereert bij de build de inventaris van lobos, mpenzi en farol; malandro vult zijn
eigen versies aan. Het is een snapshot van de gedeclareerde configuratie, geen runtime-scan.

## Klant toevoegen

1. Op de klant: `. /etc/os-release; echo "$ID $VERSION_CODENAME"`.
2. Package-versies: `dpkg-query -W -f='${source:Package}\t${Version}\n' | sort -u`.
3. Zet de regels om naar de `dpkg`-map in de JSON; voeg `esm` toe voor Ubuntu.
4. Valideer met `nixos-rebuild build` en daarna `/vulns.json`.

## Testassets

| Asset | Verwacht |
|---|---|
| `test-upstream` | nginx 1.30.7 → 0; PHP 8.3.36 → 13 |
| `test-debian` | PHP 8.3.37 → 0; Apache 2.4.67 → 50 (dec 2026, groeit met nieuwe advisories); kernel 6.12.74 → achter |

Assets met een naam die met `test-` begint staan niet op de pagina en tellen niet mee in de
kaarten; `?test=1` toont ze wel. In `/vulns.json` staan ze altijd.

`Debian-urgency: not yet assigned` wordt als **geen prioriteit** getoond en apart geteld; dat is
geen ernst maar een nog niet ingevulde triage (bij kernel-CVE's bijna altijd het geval).

## Onderhoud

- Verversen: elke 6 uur; de pagina toont `last_refresh`.
- Bronfouten blijven zichtbaar; een gefaalde bron breekt de pagina niet.
- `vulnix-json.service` staat op een **maandelijkse** timer en schrijft `/var/lib/vulnix/vulnix.json`
  (duurt ~5 min, ~3 GB geheugen). Na de `nix copy --derivation` hieronder handmatig starten:
  `ssh malandro sudo systemctl start vulnix-json.service`.
- `vulnix-exporter` (poort 9109, Prometheus-job `vulnix`) leest dezelfde JSON. Vulnix heeft geen
  `severity`-veld; de exporter deelt elke CVE in op `cvssv3_basescore` (≥9 critical, ≥7 high,
  ≥4 medium, >0 low, anders unknown). `vulnix_vulnerabilities_total` telt package×CVE,
  `vulnix_packages_affected` het aantal packages. Tot 2026-12-11 stonden de ernst-metrics
  altijd op 0 doordat de exporter een niet-bestaand `severity`-veld las.
- Na een deploy moet de systeem-derivatie naar malandro worden gekopieerd
  (`nix copy --derivation --to ssh://wtoorren@malandro .#nixosConfigurations.malandro.config.system.build.toplevel`),
  anders kan `vulnix` de closure niet herleiden en valt de matcher terug op vendor/unknown.
  `rebuild-remote malandro` (home/module/rebuild-remote) doet die copy automatisch na switch/boot.
- Rollback: `services.vuln-radar.enable = false;` en de vhost/Authelia-regel verwijderen.
