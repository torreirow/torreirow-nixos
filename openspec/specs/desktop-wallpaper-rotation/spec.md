# desktop-wallpaper-rotation Specification

## Purpose
De bureaubladachtergrond van de Hyprland-sessie op lobos: welke plaatjes getoond worden, hoe vaak en in
welke volgorde ze wisselen, hoe dat per scherm werkt en hoe de overgang eruitziet.

## Requirements

### Requirement: Achtergrond komt uit de biblical-map
Het systeem SHALL de bureaubladachtergrond uitsluitend kiezen uit de afbeeldingen (png, jpg, jpeg en
andere door de engine ondersteunde formaten) direct in `~/Pictures/_backgrounds/biblical`.

#### Scenario: Plaatje uit de map
- **WHEN** de Hyprland-sessie op lobos gestart is
- **THEN** toont elk actief scherm een afbeelding uit `~/Pictures/_backgrounds/biblical`

#### Scenario: Nieuw plaatje in de map
- **WHEN** er een afbeelding aan `~/Pictures/_backgrounds/biblical` wordt toegevoegd
- **THEN** kan die afbeelding bij een volgende wissel getoond worden zonder dat de config opnieuw gebouwd hoeft te worden

### Requirement: Wissel elke 15 minuten in willekeurige volgorde
Het systeem SHALL de achtergrond elke 15 minuten vervangen door een willekeurig gekozen afbeelding uit de map.

#### Scenario: Interval verstreken
- **WHEN** er 15 minuten verstreken zijn sinds de vorige wissel
- **THEN** toont het scherm een willekeurig gekozen afbeelding uit de map

### Requirement: Elk scherm een eigen plaatje
Het systeem SHALL bij meerdere actieve schermen per scherm onafhankelijk een afbeelding kiezen, zodat de
schermen verschillende afbeeldingen kunnen tonen.

#### Scenario: Laptop met extern scherm
- **WHEN** eDP-1 en een extern scherm beide actief zijn
- **THEN** kiest het systeem voor elk scherm een eigen afbeelding

### Requirement: Crossfade-overgang
Het systeem SHALL bij een wissel van achtergrond een crossfade van ongeveer 0,7 seconde tonen in plaats
van een harde wissel.

#### Scenario: Wissel met overgang
- **WHEN** de achtergrond wisselt
- **THEN** vloeit de oude afbeelding geleidelijk over in de nieuwe

### Requirement: Afbeelding vult het scherm
Het systeem SHALL elke afbeelding schalen zodat ze het hele scherm bedekt met behoud van beeldverhouding,
waarbij overtollige randen worden bijgesneden.

#### Scenario: Plaatje met andere beeldverhouding
- **WHEN** een 16:9-afbeelding op het 16:10-laptopscherm wordt getoond
- **THEN** is het scherm volledig bedekt zonder zwarte balken en zonder vervorming

### Requirement: Eén achtergrondtekenaar
Het systeem SHALL in de sessie precies één proces de bureaubladachtergrond laten tekenen; er draait geen
tweede wallpaper-daemon (zoals hyprpaper) naast de roterende engine.

#### Scenario: Geen hyprpaper na switch
- **WHEN** de nieuwe home-manager-generatie actief is en de sessie opnieuw gestart is
- **THEN** draait er geen hyprpaper-proces en tekent alleen de roterende engine de achtergrond

### Requirement: Bar-kleuren blijven vast
Het systeem SHALL het vaste kleurenpalet van de wayle-bar behouden en geen kleuren afleiden uit de
getoonde achtergrond.

#### Scenario: Wissel verandert de bar niet
- **WHEN** de achtergrond wisselt
- **THEN** blijven de kleuren van de wayle-bar gelijk aan het geconfigureerde palet
