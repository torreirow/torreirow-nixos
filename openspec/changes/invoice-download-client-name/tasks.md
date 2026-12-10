# Tasks

## 1. Gabbaya voorbereiden

- [ ] 1.1 Werk de lokale clone bij (`git fetch origin && git reset --hard origin/main`) en bevestig
      met `ls patches/ && cat patches/series` dat 0001–0004 aanwezig zijn vóór je begint
- [ ] 1.2 Maak branch `feature/download-filename-client-name` en bevestig met `git status` dat de
      werkmap schoon is

## 2. Downloadnaam in de patch

- [ ] 2.1 Voeg in `application/helpers/pdf_helper.php` een helper toe die van klantnaam + nummer de
      downloadnaam maakt (transliteratie via intl, fallback iconv; strippen; afkappen op 60), en
      verifieer met een los PHP-script dat `Zoë IJsselstein`, `Mevr. Frijling`, `Familie Van den
      Bogerd`, een lege naam en een naam van 120 tekens de verwachte uitvoer geven
- [ ] 2.2 Geef `generate_invoice_pdf()` en `generate_quote_pdf()` die downloadnaam mee en verifieer
      met `grep -n "download" application/helpers/pdf_helper.php` dat beide aanroepen hem doorgeven
- [ ] 2.3 Voeg de optionele `$download_name` toe aan `pdf_create()` in
      `application/helpers/mpdf_helper.php` (fallback op `$filename`) en laat alle drie de
      `Output(..., 'I')`-regels hem gebruiken; verifieer met `php -l` op beide bestanden en met
      `grep -c "Output(.*'I')"` dat er geen uitvoer meer op `$filename` staat
- [ ] 2.4 Genereer `patches/0005-download-filename-client-name.patch`, voeg hem aan `patches/series`
      toe en verifieer dat `patch -p1 --dry-run < patches/0005-*.patch` op een schone checkout slaagt
- [ ] 2.5 Werk de patchbeschrijving in de Gabbaya-README bij en verifieer dat de genoemde
      bestandsnamen en regelnummers kloppen met de patch

## 3. Functioneel testen tegen een DB-kopie

- [ ] 3.1 Start een testcontainer op een losse poort tegen een kopie van de productie-DB en
      verifieer dat de login en de facturenlijst werken
- [ ] 3.2 Download een factuur en verifieer dat de aangeboden bestandsnaam
      `<klantnaam>-<nummer>.pdf` is en dat het archiefbestand op schijf
      `YYYY-MM-DD_Factuur_<nummer>.pdf` heet
- [ ] 3.3 Download een offerte en verifieer dezelfde naamvorm en dat er geen archiefbestand bijkomt
- [ ] 3.4 Open een gastlink en verifieer dat de downloadnaam de klantnaam bevat en dat een tweede
      bezoek het gecachte bestand serveert (geen nieuwe archiefkopie)
- [ ] 3.5 Verifieer dat de voettekst `Factuur <nummer> - pagina x / y` toont en dat de
      e-invoice-XML-naam onveranderd is
- [ ] 3.6 Verstuur een factuur per mail en verifieer dat de bijlage
      `YYYY-MM-DD_Factuur_<nummer>.pdf` heet

## 4. Uitrollen op malandro

- [ ] 4.1 Bouw en push het image, bepaal de nieuwe digest en pin hem in
      `modules/invoiceplane-docker.nix`
- [ ] 4.2 Rebuild malandro en verifieer dat de container op de nieuwe digest draait
      (`docker inspect --format '{{.Image}}' invoiceplane`)
- [ ] 4.3 Herhaal op productie de controles van 3.2, 3.3, 3.4 en 3.6 en verifieer dat bestaande
      archiefbestanden onaangeroerd zijn
- [ ] 4.4 Werk `docs/invoiceplane.md` bij met patch 0005, de naamvorm en de terugdraai-digest, en
      verifieer dat de genoemde digest overeenkomt met de vorige in git
- [ ] 4.5 Commit en push de Gabbaya-branch, open de PR en verifieer dat de CI-build groen is

## Workflow follow-up

- Archiveer de change zodra de PR gemerged en de uitrol geverifieerd is.
