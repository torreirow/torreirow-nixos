# Proposal

## Why

De Hyprland-achtergrond op lobos is één vast plaatje (`bg-christ-splash.jpg` via hyprpaper). Wouter wil
een roterende achtergrond uit een eigen map met bijbelse afbeeldingen. Wayle, dat al draait als bar en
notificatie-daemon, heeft een ingebouwde wallpaper-engine met rotatie (via awww). Die staat nu standaard
aan maar doet niets, omdat awww ontbreekt; het log toont daardoor bij elke start
`cannot check swww-daemon status`.

## What Changes

- De achtergrond op lobos wisselt elke 15 minuten naar een willekeurig plaatje uit
  `~/Pictures/_backgrounds/biblical`, met een crossfade.
- Elk scherm krijgt een eigen plaatje (laptop en extern scherm wisselen onafhankelijk van elkaar).
- Wayle's wallpaper-engine wordt de enige achtergrondtekenaar: het `awww`-pakket komt erbij en het
  `[wallpaper]`-blok komt in de declaratieve wayle-config.
- **BREAKING (lokaal)**: `services.hyprpaper` wordt verwijderd; het vaste plaatje verdwijnt als
  bureaubladachtergrond.
- Ongewijzigd: de ReGreet-achtergrond (`/var/lib/regreet/background.jpg`, blijft `bg-christ-splash.jpg`),
  hyprlock (`path = "screenshot"`, volgt de rotatie vanzelf) en het vaste wayle-kleurenpalet (geen
  kleurextractie uit het plaatje).

## Capabilities

### New Capabilities

- `desktop-wallpaper-rotation`: de bureaubladachtergrond van de Hyprland-sessie op lobos — bron-map,
  wisselinterval, volgorde, per-scherm-gedrag en overgang.

### Modified Capabilities

(geen)

## Impact

- `home/hyprland/default.nix`: `services.hyprpaper` en de `wallpaper`-let-binding weg; commentaar dat
  hyprpaper noemt bijwerken.
- `home/hyprland/wayle.nix`: `awww` in `home.packages`; `[wallpaper]`-blok in `xdg.configFile."wayle/config.toml"`.
- Nieuwe runtime-afhankelijkheid: `awww` (nixpkgs 0.12.1); wayle start `awww-daemon` zelf.
- Documentatie: nieuw `docs/wallpaper-rotatie.md` + indexregel in `CLAUDE.md`.
- Geen invloed op malandro of mpenzi; alleen de home-manager-config van wtoorren op lobos.
