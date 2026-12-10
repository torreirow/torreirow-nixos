# Design

## Context

Zie `proposal.md` voor de motivatie. Technisch draait alles om één variabele in InvoicePlane 1.7.2:

`application/helpers/pdf_helper.php:125` zet `$filename = trans('invoice') . '_' . $invoice->invoice_number`,
en `application/helpers/mpdf_helper.php` gebruikt die naam vervolgens voor vier dingen:

| Gebruik | Regel | Gewenst |
| --- | --- | --- |
| Archiefbestand op schijf | `mpdf_helper.php:210` (`YYYY-MM-DD_` + naam) | onveranderd |
| Cache-lookup voor gastweergave | `mpdf_helper.php:194` (`glob('*'.$filename.'.pdf')`) | onveranderd |
| Naam in de PDF-voettekst | `mpdf_helper.php:164/173` | onveranderd |
| `Content-Disposition` van de download | `mpdf_helper.php:204/214/223` | **nieuw** |

Verder: `generate_quote_pdf()` staat in dezelfde file (regel 292) en roept `pdf_create()` op regel 372
aan met `trans('quote') . '_' . quote_number`; offertes worden niet gearchiveerd (de niet-factuurroute
schrijft naar `UPLOADS_TEMP_FOLDER`). eInvoicing staat aan (`einvoicing = 1`), dus dezelfde
`$filename` bepaalt ook de tijdelijke XML-naam — ook die moet ongemoeid blijven.

Feiten uit de productie-database die het ontwerp bepalen:

- `ip_clients.client_name` bevat de volledige naam ("Familie Van den Bogerd", "MAF Nederland");
  `client_surname` is bij alle 50 klanten leeg of NULL. Er is geen voor-/achternaamveld.
- `pdf_invoice_footer` en `pdf_quote_footer` zijn gevuld, dus de voettekstroute is actief.
- Factuurnummers zijn `2026xxx`, offertenummers `WVBOx`; de twee reeksen botsen niet.

De Gabbaya-patchreeks staat op 0001–0004; dit wordt `0005`. De wekelijkse CI opent een PR wanneer
upstream een nieuwe release doet, en een patch die upstream al bevat laat de build bewust falen.

## Goals / Non-Goals

**Goals:**

- Eén plek waar de downloadnaam wordt bepaald, die archief, cache, voettekst en XML aantoonbaar
  niet raakt.
- Dezelfde naamvorm voor facturen en offertes, en voor de beheeromgeving en de gastlink.
- Geen databasewijziging, geen migratie, geen hernoeming van bestaande bestanden.

**Non-Goals:**

- Archief- en mailbijlagenamen aanpassen (bewust ongewijzigd; mailbijlagen zijn de archiefnaam).
- De sumex-route (`generate_invoice_sumex`) meenemen; sumex is niet in gebruik.
- Een instelling in de UI om de naamvorm te kiezen; één vaste vorm.
- Een upstream-feature-request; dit blijft voorlopig een fork-patch.

## Decisions

**1. Extra parameter op `pdf_create()` in plaats van `$filename` aanpassen.**
`$filename` is de sleutel van het archief én de cache-glob. Hem wijzigen zou de bestaande 18
archiefbestanden onvindbaar maken (nieuwe kopie bij elke weergave) en de voettekst veranderen.
Daarom krijgt `pdf_create()` een optionele `$download_name`; is die leeg, dan valt hij terug op
`$filename`. Alternatief (buiten InvoicePlane hernoemen) is verworpen: dat raakt de downloadnaam in
de browser niet en maakt de cache-glob afhankelijk van cron-timing.

**2. Naamherkomst: achternaamveld indien gevuld, anders het algemene naamveld.**
InvoicePlane's eigen klantenlijst toont `CONCAT(client_name, ' ', client_surname)`, dus dezelfde
volgorde aanhouden is consistent. Splitsen van `client_name` op de laatste spatie is verworpen: dat
maakt van "Wouter van der Toorren" → `Toorren-Wouter-van-der` en van "Familie Van den Bogerd" →
`Bogerd-Familie-Van-den`. Zodra de klant later een achternaam invult, wordt het automatisch
`van-der-Toorren-Wouter-<nr>` zonder codewijziging.

**3. Normalisatie in één helperfunctie naast `generate_invoice_pdf()`.**
Volgorde: translitereren (`Any-Latin; Latin-ASCII` via de intl-extension die het image al installeert;
`iconv('UTF-8','ASCII//TRANSLIT')` als fallback), daarna elke reeks tekens buiten `A-Za-z0-9` naar één
streepje, randstreepjes weg, en de naamzijde afkappen op 60 tekens zodat het nummer altijd past.
Transliteratie is verworpen noch uitgesteld: niet-ASCII in `Content-Disposition` komt zonder RFC 5987
verminkt aan, en RFC 5987 toevoegen zou een tweede wijziging in mPDF's output vragen.

**4. Alle drie de `'I'`-uitvoeren gebruiken dezelfde lokale variabele.**
Regel 204 (cache-treffer), 214 (nieuw gegenereerd) en 223 (offerte) moeten alle drie
`$download_name` gebruiken; anders houdt de gastweergave of de offerte de oude naam.

**5. Levering als patch 0005 met digest-pin.**
Zoals 0001–0004: patchbestand + regel in `patches/series`, nieuwe image-digest in
`modules/invoiceplane-docker.nix`, en een notitie in `docs/invoiceplane.md`. De patch blijft klein
(één bestand functioneel, twee helpers) om rebase-conflicten bij de volgende upstream-release te
beperken.

## Risks / Trade-offs

- **Upstream wijzigt `pdf_create()`** → de patch faalt bij de volgende release-PR. Mitigatie: patch
  beperkt houden tot één extra parameter en de drie outputregels; falende build is het signaal.
- **Klantnaam bevat tekens die na normalisatie niets opleveren** (bijv. alleen leestekens) →
  terugvallen op `Klant`, zodat de bestandsnaam nooit leeg wordt.
- **Afkappen op 60 tekens** kan een lange bedrijfsnaam onherkenbaar maken. Mitigatie: het
  documentnummer staat altijd volledig achteraan en de sortering blijft op klant werken.
- **Factuur en offerte met hetzelfde nummer** zouden dezelfde downloadnaam geven. Nu onmogelijk
  (`2026xxx` vs `WVBOx`); als de nummerreeksen ooit samenvallen, is het type niet meer uit de naam af
  te lezen. Bewust geaccepteerd.
- **Gastweergave-cache**: onaangetast, omdat de cache-glob op `$filename` blijft. Wel controleren dat
  de gastlink nog steeds het gecachte bestand serveert en niet opnieuw genereert.

## Migration Plan

1. Patch bouwen in Gabbaya; image publiceren met een nieuwe tag/digest.
2. Testen tegen een kopie van de productie-DB op een losse poort: factuur downloaden, offerte
   downloaden, gastlink, één klant met diakriet, één lange klantnaam.
3. Controleren dat archief (`YYYY-MM-DD_Factuur_<nr>.pdf`), mailbijlage, voettekst en de e-invoice-XML
   ongewijzigd zijn.
4. Digest pinnen in `modules/invoiceplane-docker.nix`, rebuild, dezelfde vier controles op productie.
5. `docs/invoiceplane.md` bijwerken met de nieuwe patch en de naamvorm.

**Terugdraaien:** digest terug naar
`ghcr.io/torreirow/gabbaya@sha256:d47ebd357b74957017460b712a6955b39850ffb9b375b66ae18ef8f9083dc853`.
Geen database- of bestandsgevolgen, dus terugdraaien is één rebuild.
