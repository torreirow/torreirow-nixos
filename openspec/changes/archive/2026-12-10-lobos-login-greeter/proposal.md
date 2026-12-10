# Proposal

## Why

Inloggen op lobos heeft twee problemen. Ten eerste ontgrendelt een vinger-login de gnome-keyring niet,
omdat een vingerafdruk geen wachtwoord oplevert om `login.keyring` mee te ontsleutelen. Dat levert
tientallen unlock-pop-ups op (39 op 9 dec, 48 op 7 dec, 42 op 29 nov). Na een wachtwoord-login waren
dat er 0 of 1. Ten tweede kan tuigreet een Hyprland-sessie zonder uwsm onthouden of aanbieden
(`hyprland.desktop`, `start-hyprland`). Sinds ~5 dec kwam lobos daardoor in een sessie waarin
`xdg-desktop-autostart.target` nooit start, zodat nm-applet en blueman-applet uit de systray verdwenen.
Daarnaast is tuigreet een tekstscherm. Een grafische greeter past beter bij de rest van de desktop.

## What Changes

- **Geen vingerafdruk bij inloggen**: greetd authenticeert alleen met wachtwoord
  (`security.pam.services.greetd.fprintAuth = false`). Zo krijgt `pam_gnome_keyring` altijd het
  wachtwoord en gaat de login-keyring direct open. Ontgrendelen met de vinger blijft alleen in hyprlock,
  waar de keyring al open is. **BREAKING** voor wie gewend is met de vinger in te loggen.
- **Alleen uwsm-sessies voor Hyprland**: de greeter biedt geen Hyprland-sessie meer aan die buiten uwsm
  om start. De standaardsessie is Hyprland via uwsm (het stabiele `hyprland-uwsm-stable.desktop`).
- **ReGreet als grafische greeter**: tuigreet maakt plaats voor ReGreet (`programs.regreet`), dat via
  greetd in `cage` draait, met een eigen achtergrond en thema. Optioneel en los terug te draaien: de
  eerste twee punten werken ook met tuigreet.

## Capabilities

### New Capabilities
- `desktop-login`: hoe een gebruiker op lobos inlogt. Het gaat om de greeter, de toegestane
  authenticatie bij het inloggen, het ontgrendelen van de keyring bij het inloggen en welke
  desktopsessie gestart wordt, inclusief XDG-autostart.

### Modified Capabilities
- (geen) `lockscreen-unlock` blijft ongewijzigd: vinger en wachtwoord naast elkaar in hyprlock.

## Impact

- `hosts/lobos/gnome-wayland.nix`: `services.greetd` (tuigreet → ReGreet) en de sessiebronnen.
- `hosts/lobos/hyprland.nix` of `configuration.nix`: PAM-instelling voor `greetd`.
- Mogelijk `services.displayManager.sessionPackages` / sessiebestanden van Hyprland (verbergen van de
  sessie zonder uwsm).
- Nieuwe afhankelijkheden: `regreet`, `cage`.
- Bestaande state: `/var/cache/tuigreet` wordt overbodig. ReGreet onthoudt de laatste gebruiker en sessie
  in zijn eigen state-map.
- Docs: `docs/hyprlock-fingerprint.md` (vinger alleen nog in hyprlock) plus een indexregel in CLAUDE.md
  of een nieuw `docs/`-bestand voor de login.
- Herstel: lukt ReGreet niet, dan blijft TTY-login (Ctrl+Alt+F2) beschikbaar, en terugdraaien kan via
  de vorige generatie in systemd-boot.
