# Design

## Context

Huidige stand op malandro (geverifieerd 2026-12-10). Alle poorten luisteren op 127.0.0.1.

| Site          | Anubis | Backend | Broker | Webroot              | PDF                                  |
| ------------- | ------ | ------- | ------ | -------------------- | ------------------------------------ |
| wouter-resume | 9301   | 8182    | 8787   | `/var/www/cv-wouter` | via broker, direct = 404             |
| cv-jolijn     | 9302   | 8183    | —      | `/var/www/cv-jolijn` | direct: `uploads/resume-jolijn_…pdf` |
| noraly        | —      | —       | —      | Cloudflare Pages     | direct: `/CV-Noraly_…pdf`            |

**Broker (`modules/cv-download-broker.py`).** Python stdlib. De volgende waarden staan nu hard in
het script:
- `SITE_KEY` (`a9194a3d45`);
- het secret-pad;
- de PDF-map;
- een `lang → bestand`-map met nl/en.

De poort komt uit `CV_DOWNLOAD_PORT`. Het script verifieert bij
`https://cap.toorren.net/<key>/siteverify` en geeft `X-Real-IP` door voor de rate-limit van capd.

**Frontend (wouter-cv).**
- `layouts/_partials/hooks/body-end/cap-download.html` laadt `cap-widget` en lost de challenge op
  de achtergrond op.
- Bij een klik op `a[data-cap-download]` POST het `{token, lang}` naar `/download`.
- Bij een 403 lost het de challenge één keer opnieuw op.

**Sites.**
- `jolijn-cv/cv-jolijn` (HugoBlox, zelfde basis als wouter-cv, `release.sh` → malandro):
  - linkt in `content/_index.md` naar `uploads/cv-jolijn-van-der-toorren.pdf`;
  - live staat `uploads/resume-jolijn_van_der_toorren.pdf` (deploy van okt).
- `noraly-cv` (ander Hugo-thema, `HUGO_VERSION = 0.101.0` in `netlify.toml`, gebouwd door
  Cloudflare Pages):
  - linkt in `data/home.yml` naar `/CV-Noraly_van_der_Toorren.pdf`;
  - heeft een flipbook-viewer die `portfolio/pws-noraly-sport_in_india.pdf` client-side ophaalt;
  - het contactformulier gaat via `mailer.toorren.net`, met de ontvanger per domein in
    `services.contactMailer.recipients`.

**DNS.** `toorren.net` staat op Route53. Er is een wildcard naar malandro (82.170.93.180).
`noraly.toorren.net` heeft een eigen CNAME naar `noraly-cv.pages.dev`.

## Goals / Non-Goals

**Goals:**
- Eén broker-implementatie voor de drie sites, met een instantie per site.
- Dezelfde vhost-opbouw voor alle drie: publiek → Anubis → backend, met `/download` → broker.
- Een cutover van noraly waarbij het contactformulier en Umami blijven werken.

**Non-Goals:**
- Het profielwerkstuk-PDF van noraly (flipbook) achter de broker zetten. De flipbook haalt de PDF
  rechtstreeks op. Dit PDF blijft alleen achter Anubis.
- Andere PDF's op cv-jolijn (publicaties en papers) achter de broker. Alleen de CV-PDF.
- Een NixOS-optiemodule met validatie voor willekeurig veel sites. Een kleine interne helper is
  genoeg.
- Umami omzetten naar `trackedSites` (sub_filter). Noraly blijft zijn eigen script laden.

## Decisions

### D1. Broker configureerbaar via environment, één instantie per site
Het script leest de volgende variabelen uit de environment:
- `CAP_SITE_KEY`;
- `CAP_SECRET_FILE`;
- `PDF_DIR`;
- `PDFS` (JSON `{"nl": "…", "en": "…"}`, of één sleutel);
- `PORT`.

`modules/cv-download.nix` maakt per site een systemd-service `cv-download-<site>` met eigen
user/group, het agenix-secret en `ReadOnlyPaths` op de eigen PDF-map. Dezelfde hardening als nu.
`lang` is optioneel. Ontbreekt die en is er één PDF, dan levert de broker die ene PDF.

De service van Wouter heet nu `cv-download` met user `cv-download`. We hernoemen niets aan de
buitenkant: de site `wouter` krijgt `serviceName = "cv-download"`, zodat het secret-pad, de user
en de logs gelijk blijven.

Alternatieven:
- **Eén broker voor alle sites** (op Host-header): afgewezen. Dan deelt één proces alle secrets,
  en een fout in de routering levert de verkeerde PDF uit.
- **Het script per site kopiëren:** afgewezen, want dan ontstaan drie kopieën die uit elkaar lopen.

### D2. Eén Cap-site-key voor de drie CV-sites (gekozen door de gebruiker, 2026-12-10)
De bestaande key van wouter-resume (`a9194a3d45`) wordt hergebruikt. In het Cap-dashboard zijn de
URL's van cv-jolijn en noraly aan die key toegevoegd. Alle brokers lezen hetzelfde
agenix-secret `cap-cv-secret.age`. Er komen geen nieuwe secrets bij.

Gevolg: één rate-limit, één analytics-overzicht en één rotatie voor de drie sites. Een token dat op
de ene site is opgelost, is technisch ook op een andere site te gebruiken. Dat is acceptabel: het
token bewijst alleen dat er een proof-of-work is gedaan, en het is eenmalig.

Het alternatief, een eigen key per site, is afgewezen. Dat zou meer beheer opleveren zonder dat het
voor deze drie privé-CV's iets toevoegt.

### D3. Noraly naar malandro, in dezelfde opbouw als cv-jolijn
`modules/nginx-noraly.nix`:
- Anubis-instantie `noraly` op 9306 met `PUBLIC_URL`/`REDIRECT_DOMAINS` `noraly.toorren.net`,
  dezelfde catch-all-CHALLENGE-policy en `OG_PASSTHROUGH`;
- backend-vhost `noraly-backend` op 8185 met webroot `/var/www/noraly-cv`;
- `location = /download` → broker 8789;
- `location = /CV-Noraly_van_der_Toorren.pdf` → 404.

De publieke vhost gebruikt het wildcard-certificaat `toorren.net`. HTTP/2 staat uit (lijst in
`nginx-no-http2.nix`). De site gaat in `aiBlocklist.sites` (noindex), net als de andere CV's.

De Pages Function-gate (`functions/_middleware.js`) vervalt. Anubis doet hetzelfde, en de functie
draait alleen op Cloudflare.

**Bouwen en deployen.** Een nieuw `release.sh` in `noraly-cv`, naar het voorbeeld van jolijn-cv:
- `hugo --minify`, gebouwd met de Hugo uit een eigen `flake.nix` (devShell);
- rsync naar `/var/www/noraly-cv`;
- backups op malandro.

Cloudflare bouwde met Hugo 0.101.0. Bouwt het thema niet met de huidige Hugo uit nixpkgs, dan
pinnen we de devShell op een nixpkgs met een Hugo die het wel bouwt. Dat controleren we eerst.

### D4. Frontend: het Cap-script van Wouter hergebruiken
- **cv-jolijn:** hetzelfde HugoBlox-blok. De partial `cap-download.html` gaat mee, met de key van
  jolijn. De knop krijgt `data-cap-download` (zelfde aanpassing als in `resume-biography-3`).
- **noraly:** de knop uit `data/home.yml` wordt in de layout `data-cap-download` met `href`
  `/download`. Het script komt erbij als partial, met de key van noraly.

De bestandsnaam die de broker teruggeeft is per site de bestaande PDF-naam, zodat downloads er
hetzelfde uitzien als nu.

### D5. Cutover noraly in deze volgorde
1. Malandro klaarzetten: module, secret, eerste release naar `/var/www/noraly-cv`.
2. Lokaal testen met `curl --resolve noraly.toorren.net:443:82.170.93.180`: Anubis-challenge,
   `/CV-…pdf` → 404, en `POST /download` zonder token → 403.
3. Het CNAME-record in Route53 verwijderen. De wildcard naar malandro neemt het dan over.
   (**Werkelijk verloop:** het CNAME-record is op 2026-12-10 al vóór stap 1 verwijderd, dus
   noraly is tot stap 2 onbereikbaar. Daarom eerst noraly opzetten, vóór cv-jolijn.)
4. Na het verlopen van de TTL in de browser testen: site, download, contactformulier, Umami.
5. Het Cloudflare Pages-project op pauze zetten (niet verwijderen) en de Pages Function uit de
   repo halen.

Terugdraaien kan tot stap 5 door het CNAME-record terug te zetten.

## Risks / Trade-offs

- [Oud Hugo-thema van noraly bouwt niet met de huidige Hugo] → eerst een proefbuild; zo nodig de
  Hugo-versie pinnen in de devShell (D3).
- [Twee keer een proof-of-work (Anubis + Cap) maakt de download trager] → Cap lost alvast op de
  achtergrond op. Bij Wouter is dat in de praktijk ongemerkt.
- [Een DNS-wijziging in Route53 heeft een TTL] → laag zetten vóór de cutover, of de TTL afwachten.
  Het Pages-project blijft tot stap 5 bestaan.
- [Zoekmachines kunnen de sites niet indexeren] → is nu ook al zo, door de Pages-gate en noindex.
  Dit verandert niet.
- [Het profielwerkstuk-PDF blijft direct op te halen voor wie door Anubis komt] → bewust
  (Non-Goal); de flipbook heeft directe toegang nodig.

## Migration Plan

Zie D5 voor noraly. cv-jolijn en wouter kunnen eerder:
1. de broker generaliseren en wouter overzetten (gedrag gelijk, regressietest);
2. cv-jolijn: key en secret aanmaken, de module bijwerken, de site releasen met de nieuwe knop;
3. noraly volgens D5.

Terugdraaien kan per stap via git revert en een deploy van malandro. De sites rollen terug met de
backups van `release.sh`.

## Open Questions

- Geen.
