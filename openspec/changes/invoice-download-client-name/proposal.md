# Proposal

## Why

Een gedownloade factuur of offerte heet nu `Factuur_2026009.pdf`. In een downloadmap met meerdere
PDF's is daaraan niet te zien van welke klant het bestand is, en dus ook niet te sorteren of terug
te vinden. De klantnaam vooraan in de bestandsnaam lost dat op zonder de administratie zelf te raken.

## What Changes

- Nieuwe Gabbaya-patch `0005-download-filename-client-name` op InvoicePlane 1.7.2:
  `pdf_create()` krijgt een optionele downloadnaam die **alleen** gebruikt wordt voor de
  `Output(..., 'I')`-uitvoer (de naam die de browser krijgt).
- De downloadnaam wordt `<achternaam>-<voornaam>-<nummer>.pdf`. InvoicePlane kent geen aparte
  voor-/achternaamvelden: `client_surname` is optioneel en bij alle huidige klanten leeg. Daarom:
  `client_surname` als die gevuld is, anders `client_name` als geheel, gevolgd door het
  factuur- of offertenummer.
- Niet-ASCII wordt getranslitereerd (`ë` → `e`), de rest wordt gestript en spaties worden `-`.
  Dit voorkomt verminkte `Content-Disposition`-headers.
- Dezelfde behandeling voor offertes (`quote_helper.php`).
- Nieuwe Gabbaya-build, digest-pin in `modules/invoiceplane-docker.nix`, en een notitie in
  `docs/invoiceplane.md`.

**Bewust ongemoeid** (geen gedragswijziging):

- Archiefbestandsnamen op schijf blijven `YYYY-MM-DD_Factuur_<nr>.pdf`.
- Mailbijlagen blijven de archiefnaam houden.
- De PDF-voettekst blijft `Factuur <nr> - pagina x / y` (wordt uit de bestandsnaam opgebouwd en die
  verandert niet).
- De bestaande 18 archiefbestanden worden niet hernoemd.
- De sumex-variant wordt niet aangepast (niet in gebruik).

## Capabilities

### New Capabilities

- `invoiceplane-pdf-download`: hoe InvoicePlane de bestandsnaam bepaalt van een gedownloade
  factuur- of offerte-PDF, inclusief de scheiding tussen downloadnaam en de naam die voor archief,
  mail en voettekst wordt gebruikt.

### Modified Capabilities

Geen. Er bestaat nog geen InvoicePlane-capability in dit project.

## Impact

- **Gabbaya** (`github.com/torreirow/gabbaya`): nieuwe patch in `patches/` + `patches/series`,
  rakend `application/helpers/mpdf_helper.php`, `pdf_helper.php` en `quote_helper.php`.
  De wekelijkse upstream-PR kan conflicten geven zolang de patch niet upstream is.
- **torreirow-nixos**: digest in `modules/invoiceplane-docker.nix`, documentatie in
  `docs/invoiceplane.md`.
- **Niet**: databaseschema, gegevensmigratie, nginx-configuratie, Authelia.
