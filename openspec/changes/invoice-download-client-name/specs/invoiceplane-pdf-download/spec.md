# Spec Delta

## Purpose

Bepaalt welke bestandsnaam InvoicePlane een gebruiker aanbiedt wanneer hij een factuur- of
offerte-PDF downloadt, zodat bestanden in een downloadmap op klant terug te vinden zijn.

## ADDED Requirements

### Requirement: Gedownloade PDF begint met de klantnaam

De bestandsnaam van een gedownloade factuur- of offerte-PDF SHALL beginnen met de klantnaam,
gevolgd door het documentnummer, gescheiden door streepjes.

#### Scenario: Factuur downloaden

- **WHEN** de gebruiker een factuur voor klant "Wouter van der Toorren" met nummer `2026015` downloadt
- **THEN** heet het bestand `Wouter-van-der-Toorren-2026015.pdf`

#### Scenario: Offerte downloaden

- **WHEN** de gebruiker een offerte voor klant "MAF Nederland" met nummer `WVBO4` downloadt
- **THEN** heet het bestand `MAF-Nederland-WVBO4.pdf`

#### Scenario: Download via de gastlink

- **WHEN** een klant de factuur via de publieke gastlink downloadt
- **THEN** geldt dezelfde naamvorm als bij een download uit de beheeromgeving

### Requirement: Klantnaam komt uit het eerste gevulde naamveld

De naam in de bestandsnaam SHALL worden samengesteld uit het achternaamveld als dat gevuld is,
aangevuld met het algemene naamveld; is het achternaamveld leeg, dan SHALL het algemene naamveld
als geheel worden gebruikt.

#### Scenario: Alleen het algemene naamveld is gevuld

- **WHEN** een klant het algemene naamveld "Familie Van den Bogerd" heeft en geen achternaam
- **THEN** wordt de bestandsnaam `Familie-Van-den-Bogerd-<nummer>.pdf`

#### Scenario: Achternaam is gevuld

- **WHEN** een klant algemene naam "Wouter" en achternaam "van der Toorren" heeft
- **THEN** wordt de bestandsnaam `van-der-Toorren-Wouter-<nummer>.pdf`

#### Scenario: Geen naam bekend

- **WHEN** een document geen bruikbare klantnaam heeft
- **THEN** wordt de bestandsnaam `Klant-<nummer>.pdf`

### Requirement: Bestandsnaam is veilig en ASCII

De bestandsnaam SHALL geen niet-ASCII tekens, stuurtekens of pad-scheidingstekens bevatten;
diakrieten worden naar hun ASCII-equivalent omgezet en elke reeks overige scheidingstekens wordt
één streepje.

#### Scenario: Diakrieten

- **WHEN** de klantnaam "Zoë IJsselstein" is
- **THEN** wordt de bestandsnaam `Zoe-IJsselstein-<nummer>.pdf`

#### Scenario: Leestekens en punten

- **WHEN** de klantnaam "Mevr. Frijling" is
- **THEN** wordt de bestandsnaam `Mevr-Frijling-<nummer>.pdf`

#### Scenario: Zeer lange klantnaam

- **WHEN** de klantnaam langer is dan de toegestane lengte
- **THEN** wordt de naam afgekapt zodat het documentnummer altijd volledig in de bestandsnaam staat

### Requirement: Archief, mail en voettekst houden de bestaande naam

De wijziging SHALL zich beperken tot de downloadnaam; de opgeslagen archief-PDF, de naam van de
mailbijlage, de PDF-voettekst en de bestandsnamen van de meegeleverde e-invoice-XML SHALL gelijk
blijven aan de huidige vorm `Factuur_<nummer>` met datumprefix `YYYY-MM-DD_`.

#### Scenario: Archiefbestand na download

- **WHEN** een factuur wordt gedownload of gemaild
- **THEN** staat het archiefbestand op schijf als `YYYY-MM-DD_Factuur_<nummer>.pdf`

#### Scenario: Mailbijlage

- **WHEN** een factuur per e-mail wordt verzonden
- **THEN** heet de bijlage `YYYY-MM-DD_Factuur_<nummer>.pdf`

#### Scenario: Voettekst in de PDF

- **WHEN** de PDF een voettekst met paginanummering toont
- **THEN** luidt die `Factuur <nummer> - pagina x / y`, ongeacht de klantnaam

#### Scenario: Bestaande archiefbestanden

- **WHEN** de wijziging in productie gaat
- **THEN** worden bestaande archiefbestanden niet hernoemd
