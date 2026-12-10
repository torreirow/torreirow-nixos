# Tasks

> **Volgorde:** het CNAME-record van noraly is al weg, dus noraly is nu onbereikbaar. Daarom eerst
> groep 1 (broker) en daarna groep 3 (noraly), vóór groep 2 (cv-jolijn).

## 1. Broker generiek maken (D1)

- [x] 1.1 `modules/cv-download-broker.py`:
  - de waarden uit de environment lezen: `CAP_SITE_KEY`, `CAP_SECRET_FILE`, `PDF_DIR`, `PDFS`
    (JSON) en `PORT`;
  - `lang` optioneel maken; bij één PDF is dat de standaard;
  - fail-fast bij ontbrekende environment.

  Verificatie: lokaal starten met een test-PDF en een nep-secret.
  - `GET /health` → 200;
  - `POST /download` zonder token → 403;
  - onbekende `lang` → 400.
- [x] 1.2 Nieuw `modules/cv-download.nix`:
  - per site een service `cv-download-<site>` (of `serviceName`), met eigen user/group, het
    agenix-secret op `/run/secrets/cap-<site>-secret`, `ReadOnlyPaths` op de PDF-map en de
    bestaande hardening;
  - wouter erin opnemen met `serviceName = "cv-download"`, key `a9194a3d45` en poort 8787;
  - het service-/user-blok uit `nginx-wouter-resume.nix` verwijderen.

  Verificatie: `nix build` van malandro slaagt, en `systemctl cat cv-download` toont dezelfde
  user en hetzelfde secret-pad als nu.
- [x] 1.3 Malandro deployen. Verificatie:
  - op wouter-resume werkt de download in de browser nog;
  - `curl -X POST https://wouter-resume.toorren.net/download` (door Anubis heen, of op de backend
    `127.0.0.1:8182`) zonder token → 403.

## 2. cv-jolijn achter de broker

- [x] 2.1 (gebruiker) De URL van cv-jolijn toevoegen aan de bestaande Cap-key `a9194a3d45`
  (D2: één key, secret `cap-cv-secret.age`). Gedaan op 2026-12-10.
- [x] 2.2 `modules/nginx-cv-jolijn.nix` en `modules/cv-download.nix`:
  - een broker-site `cv-jolijn` op 8788 (secret `cap-cv-secret`), met de PDF-map `/var/www/cv-jolijn/uploads` en één PDF
    (de naam uit 2.4);
  - op de backend `location = /download` naar de broker, met `client_max_body_size 8k` en
    `no-store`;
  - `location ~* ^/uploads/.*\.pdf$` → 404, en `absolute_redirect off` laten staan.

  Verificatie: `nix build` slaagt. Na de deploy geeft `curl 127.0.0.1:8183/uploads/<pdf>` een 404,
  en `POST 127.0.0.1:8183/download` zonder token een 403.
- [ ] 2.4 Repo `jolijn-cv/cv-jolijn`:
  - de PDF-naam gelijktrekken tussen `content/_index.md` en `static/uploads`;
  - `layouts/_partials/hooks/body-end/cap-download.html` overnemen van wouter-cv (zelfde key) en een fallback-bestandsnaam;
  - de knop in `layouts/_partials/hbx/blocks/resume-biography-3/block.html` krijgt
    `data-cap-download` en `href="/download"`;
  - releasen.

  Verificatie: in de browser levert "Download CV" de PDF, en het directe PDF-pad geeft 404.
  (2026-12-10: release gedaan. Via de backend: PDF 404, `/download` zonder token 403, knop live.
  Commits 636b48d en 23caa1c in cv-jolijn; die tweede is het eerdere werk aan de PDF-export.
  Browsertest nog open.)

## 3. noraly naar malandro (D3, D5)

- [x] 3.1 Repo `noraly-cv`:
  - proefbuild met de Hugo uit nixpkgs;
  - een `flake.nix` met een devShell (Hugo zo nodig gepind);
  - een `release.sh` naar `malandro:/var/www/noraly-cv`, naar het voorbeeld van jolijn-cv.

  Verificatie: `hugo --minify` bouwt zonder fouten. `public/` bevat `index.html`, de CV-PDF en de
  portfolio-PDF. (Hugo 0.170.1 uit nixpkgs bouwt het thema, met alleen deprecation-waarschuwingen,
  dus pinnen is niet nodig. Geen eigen `flake.nix`: `release.sh` valt terug op
  `nix shell nixpkgs#hugo`. Branch `malandro-hosting`, commit 0fb7d91.)
- [x] 3.2 (gebruiker) De URL van noraly toevoegen aan de Cap-key `a9194a3d45`. Gedaan op
  2026-12-10.
- [x] 3.3 Nieuw `modules/nginx-noraly.nix`:
  - Anubis `noraly` op 9306;
  - backend `noraly-backend` op 8185 (`/var/www/noraly-cv`);
  - `= /download` → broker 8789;
  - `= /CV-Noraly_van_der_Toorren.pdf` → 404;
  - een publieke vhost met `useACMEHost = "toorren.net"`.

  Verder:
  - de broker-site `noraly` in `cv-download.nix` (secret `cap-cv-secret`);
  - de import in `hosts/malandro/configuration.nix`;
  - `noraly.toorren.net` in `nginx-no-http2.nix` en in `aiBlocklist.sites` (noindex).

  Verificatie: `nix build` slaagt, en de assertion van `nginx-no-http2` blijft groen.
- [x] 3.4 De noraly-frontend:
  - de knop uit `data/home.yml` wordt in de layout `href="/download"` met `data-cap-download`;
  - een `cap-download`-partial met key `a9194a3d45`, ingeladen vóór `</body>`.

  Verificatie: de gebouwde `public/index.html` bevat `data-cap-download` en het script met de
  juiste key.
- [x] 3.5 Malandro deployen en de eerste release van noraly doen. Verificatie, vóór de
  DNS-wijziging, met `curl --resolve noraly.toorren.net:443:82.170.93.180`:
  - `/` geeft de Anubis-challenge;
  - via de backend `127.0.0.1:8185` geeft `/CV-Noraly_van_der_Toorren.pdf` een 404, en `POST
    /download` zonder token een 403.
  (2026-12-10: alles zoals verwacht. Het portfolio-PDF geeft 200. Eén 502 op wouter vlak na de
  switch kwam door het chownen van de agenix-secrets tijdens de activatie, daarna 403 zoals
  bedoeld.)
- [x] 3.6 (gebruiker) Het CNAME-record `noraly.toorren.net → noraly-cv.pages.dev` uit Route53
  verwijderen. Verificatie: `dig +short noraly.toorren.net` geeft 82.170.93.180. (Gedaan op 2026-12-10, vóór
  3.3–3.5. Noraly is onbereikbaar tot 3.5 klaar is, dus groep 3 gaat vóór groep 2.)
- [x] 3.7 In de browser testen op `https://noraly.toorren.net` (na de TTL). Verificatie:
  - de site laadt na de Anubis-check;
  - "Download CV" levert de PDF;
  - de flipbook van het profielwerkstuk werkt;
  - het contactformulier levert een mail af op het adres van noraly;
  - Umami telt het bezoek.
- [ ] 3.8 (gebruiker) Het Cloudflare Pages-project `noraly-cv` op pauze zetten. Daarna
  `functions/_middleware.js` en `netlify.toml` uit `noraly-cv` verwijderen. Verificatie:
  `noraly-cv.pages.dev` serveert niets meer, en de repo bevat geen Pages Function meer.

## 4. Documentatie

- [ ] 4.1 Een nieuw bestand `docs/cv-sites.md` met:
  - het overzicht van de drie sites (poorten, keys, webroots, release);
  - de broker-environment;
  - het roteren van een site-secret;
  - een terugrolpad.

  Ook: een indexregel in `CLAUDE.md`, en `docs/umami.md` bijwerken (noraly is niet langer een
  Cloudflare-site). Verificatie: de bestanden bestaan en de indexregel staat in `CLAUDE.md`.

## Workflow follow-up

- CHANGELOG bijwerken, de change archiveren (`openspec archive cv-download-gate`) en de spec laten
  syncen.
- Overweeg daarna `wouter-resume-anubis` en `wouter-resume-nginx` te archiveren.
