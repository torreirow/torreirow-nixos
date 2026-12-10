# cv-download-gate Specification

## Purpose

Legt vast dat de CV-PDF's van de persoonlijke CV-sites op malandro (wouter-resume, cv-jolijn,
noraly) alleen downloadbaar zijn na een server-side geverifieerde Cap-proof-of-work, en dat de
sites zelf achter een browsercontrole staan.

## Requirements

### Requirement: CV-PDF alleen via geverifieerd Cap-token
Elke CV-site SHALL de CV-PDF alleen leveren als antwoord op een `POST /download` met een Cap-token
dat de server bij `cap.toorren.net` heeft geverifieerd voor de site-key van de CV-sites. Zonder token
of met een ongeldig token SHALL de server 403 geven, en geen PDF-inhoud.

#### Scenario: geldige download
- **WHEN** een bezoeker in de browser op "Download CV" klikt op wouter-resume, cv-jolijn of noraly
- **THEN** lost de pagina een Cap-challenge op, POST het token naar `/download`, en ontvangt een
  PDF met `Content-Disposition: attachment` en `Cache-Control: no-store`

#### Scenario: zonder of met ongeldig token
- **WHEN** een client `POST /download` stuurt zonder token, met een verzonnen token of met een
  token dat al gebruikt is
- **THEN** is het antwoord 403 en bevat het geen PDF

#### Scenario: GET op /download
- **WHEN** een client `GET /download` opvraagt (bijvoorbeeld zonder JavaScript)
- **THEN** krijgt die een korte uitleg dat JavaScript nodig is, en geen PDF

### Requirement: Geen directe toegang tot de CV-PDF
Het directe pad van de CV-PDF SHALL op elke CV-site 404 geven, ook na een geslaagde
browsercontrole.

#### Scenario: direct PDF-pad
- **WHEN** een bezoeker met geldige Anubis-cookie `/uploads/<cv>.pdf` (wouter-resume, cv-jolijn) of
  `/CV-Noraly_van_der_Toorren.pdf` (noraly) opvraagt
- **THEN** is het antwoord 404

### Requirement: Site achter browsercontrole op malandro
Elke CV-site, inclusief `noraly.toorren.net`, SHALL op malandro draaien achter een
Anubis-proof-of-work voor elke request. Linkpreviews SHALL via Open Graph-passthrough titel en
beschrijving kunnen lezen.

#### Scenario: niet-browser
- **WHEN** `curl https://noraly.toorren.net/` zonder cookie wordt uitgevoerd
- **THEN** is het antwoord de Anubis-challenge en niet de site-inhoud

#### Scenario: noraly via malandro
- **WHEN** `noraly.toorren.net` wordt opgezocht en opgevraagd
- **THEN** wijst DNS naar malandro en levert nginx op malandro de site, niet Cloudflare Pages

### Requirement: Contactformulier van noraly blijft werken
Na de verhuizing SHALL het contactformulier op `noraly.toorren.net` berichten blijven afleveren via
de bestaande contactmailer.

#### Scenario: bericht na de verhuizing
- **WHEN** een bezoeker na de cutover het contactformulier op noraly invult en verstuurt
- **THEN** komt het bericht aan op het ingestelde adres van noraly
