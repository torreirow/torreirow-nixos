# Proposal

## Why

De PDF van Wouters CV is alleen te downloaden na een Cap-proof-of-work via een broker. De CV's van
Jolijn en Noraly zijn minder goed beschermd:

- **cv-jolijn.toorren.net** staat wel achter Anubis, maar de PDF
  (`/uploads/resume-jolijn_van_der_toorren.pdf`) is na de browsercontrole gewoon direct op te vragen.
- **noraly.toorren.net** draait op Cloudflare Pages (`noraly-cv.pages.dev`) met een eigen
  browser-gate in een Pages Function. De PDF (`/CV-Noraly_van_der_Toorren.pdf`) is daarachter ook
  direct op te vragen.

We willen voor alle drie dezelfde, op één plek beheerde oplossing.

## What Changes

- De Cap-downloadbroker (`modules/cv-download-broker.py`) wordt generiek. Site-key, secret, PDF-map
  en de toegestane PDF's komen uit de configuratie. Per site draait één broker-instantie. Het
  gedrag van Wouters broker verandert niet.
- **cv-jolijn**:
  - een broker-instantie;
  - `/download` op de backend gaat naar de broker;
  - directe `/uploads/*.pdf` geeft 404.
- **noraly** verhuist naar malandro, in dezelfde opzet:
  - een publieke vhost met Anubis ervoor;
  - een lokale backend-vhost op `/var/www/noraly-cv`;
  - een broker voor de CV-PDF;
  - directe toegang tot de CV-PDF geeft 404.

  De Pages Function-gate vervalt; Anubis neemt die rol over.
- Eén Cap-site-key voor de drie sites: de bestaande key van wouter-resume (`a9194a3d45`), met de
  URL's van cv-jolijn en noraly erbij in het Cap-dashboard. Het secret blijft `cap-cv-secret.age`.
- In de site-repo's (buiten deze repo, maar onderdeel van de uitvoering):
  - de downloadknop gebruikt het Cap-script van Wouter (`data-cap-download`, POST `/download`);
  - `jolijn-cv`: PDF-link en bestandsnaam gelijktrekken;
  - `noraly-cv`: een `release.sh` naar malandro, de Pages Function verwijderen.
- DNS (Route53) voor de cutover: het CNAME-record `noraly.toorren.net → noraly-cv.pages.dev`
  vervalt, zodat de wildcard naar malandro geldt. Daarna het Pages-project uitzetten.
- `noraly.toorren.net` komt in `modules/nginx-no-http2.nix` en in `services.aiBlocklist.sites`.

## Capabilities

### New Capabilities

- `cv-download-gate`: PDF-downloads van de CV-sites op malandro (wouter-resume, cv-jolijn,
  noraly) zijn alleen bereikbaar via een server-side geverifieerd Cap-token. Direct opvragen van
  de PDF geeft 404, en de site zelf staat achter Anubis.

### Modified Capabilities

<!-- Geen: de gate van wouter-resume staat nog in een niet-gearchiveerde change
     (wouter-resume-anubis); deze change legt het gedrag voor alle CV-sites vast in een eigen
     capability. -->

## Impact

- **Gewijzigd:**
  - `modules/cv-download-broker.py` (configureerbaar);
  - `modules/nginx-wouter-resume.nix` (broker via de gedeelde definitie);
  - `modules/nginx-cv-jolijn.nix`;
  - `modules/nginx-no-http2.nix`;
  - `hosts/malandro/configuration.nix` (import, aiBlocklist).
- **Nieuw:**
  - `modules/cv-download.nix` (broker-instanties per site);
  - `modules/nginx-noraly.nix`.
- **Externe repo's:** `jolijn-cv` (`cv-jolijn/`) en `noraly-cv`.
- **Handmatig, door de gebruiker:**
  - in het Cap-dashboard de URL's toevoegen aan de bestaande key (gedaan);
  - het CNAME-record in Route53 verwijderen (gedaan);
  - het Cloudflare Pages-project uitzetten.
- **Poorten, alle op 127.0.0.1:**
  - brokers: 8788 (cv-jolijn) en 8789 (noraly);
  - noraly-backend: 8185;
  - Anubis voor noraly: 9306.
