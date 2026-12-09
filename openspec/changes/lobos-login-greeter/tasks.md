# Tasks

## 1. Wachtwoord-login zonder vingerafdruk (D1)

- [x] 1.1 Zet `security.pam.services.login.fprintAuth = false` in `hosts/lobos/hyprland.nix` (greetd neemt `login` over), naast de hyprlock-regel, met commentaar dat verwijst naar deze change. Verificatie: `nix eval` van `security.pam.services.login.text` toont geen `pam_fprintd` meer.
- [x] 1.2 Na de switch uitloggen en met wachtwoord inloggen. Verificatie: geen wachttijd voor de vinger, de audit-log toont `setcred grantors=pam_unix,pam_gnome_keyring`, en `journalctl --user -b | grep -c SystemPrompter` is 0 (of 1).

## 2. Alleen Hyprland via uwsm in de greeter (D2)

- [x] 2.1 Maak de derivation `greeter-sessions` met `share/wayland-sessions/hyprland.desktop` (`Hidden=true`, `NoDisplay=true`). Verificatie: `nix build` van de derivation toont het bestand.
- [x] 2.2 Beperk de sessiebronnen van de greeter, zodat de sessie zonder uwsm verdwijnt. Bij tuigreet gaat dat met `--sessions /etc/wayland-sessions` (tuigreet gebruikt geen `XDG_DATA_DIRS`). De derivation uit 2.1 komt bij ReGreet in 3.2 vooraan in `XDG_DATA_DIRS`. Verificatie: na de switch toont tuigreet (F3) geen "Hyprland" zonder uwsm.
- [x] 2.3 Inloggen in Hyprland. Verificatie: `systemctl --user is-active xdg-desktop-autostart.target` geeft `active`, Hyprland draait onder `wayland-wm@hyprland*.service`, en nm-applet en blueman-applet staan in de wayle-systray.

## 3. ReGreet als grafische greeter (D3)

- [x] 3.1 Zet `programs.regreet.enable = true` in `hosts/lobos/gnome-wayland.nix`, met dezelfde achtergrond als hyprlock/hyprpaper, een GTK-thema, icon-thema en cursor. De tuigreet-command blijft als commentaar staan. Verificatie: `nix build` van lobos slaagt.
- [x] 3.2 Override `services.greetd.settings.default_session.command` zodat het de `XDG_DATA_DIRS`-prefix uit 2.2 bevat (`env XDG_DATA_DIRS=… dbus-run-session cage … -- regreet`). Verificatie: `nix eval` van de command toont de prefix.
- [x] 3.3 Controleer vóór de switch of ReGreet de verborgen `hyprland.desktop` respecteert (eerste map wint). Draai daarvoor `regreet --demo` met dezelfde `XDG_DATA_DIRS` in een Hyprland-venster. Verificatie: er staat precies één Hyprland-sessie in de lijst. Lukt dat niet, voer dan de terugval uit D2 uit en leg de keuze vast in design.md. (Getoetst via ReGreet-bron `src/sysutil.rs:182-193` + simulatie met de echte XDG_DATA_DIRS incl. pam_env, i.p.v. `--demo`: alleen `hyprland-uwsm.desktop` zichtbaar; gnome en awesome (xsessions) ook verborgen.)
- [x] 3.4 Switchen, uitloggen en inloggen via ReGreet. Verificatie: het grafische scherm verschijnt op het interne scherm (en op DisplayLink, als dat aangesloten is), de login met wachtwoord werkt, 1.2 en 2.3 gelden nog, en `/var/lib/regreet/state.toml` onthoudt de gebruiker en de sessie. (Na restart van greetd OK. cage spande over beide schermen; `-m last` brak de invoer, opgelost met `wlr-randr --output eDP-1 --off` binnen cage. state.toml: `wtoorren` / "Hyprland (uwsm-managed)".)
- [x] 3.5 Test de terugval. Verificatie: Ctrl+Alt+F2 geeft een TTY-login waarmee inloggen lukt.

## 4. Opruimen en documentatie (D4)

- [x] 4.1 Verwijder `environment.etc."wayland-sessions/hyprland-uwsm-stable.desktop"` en de tuigreet-specifieke `--sessions`-argumenten. Verificatie: ReGreet toont na de switch nog steeds precies één Hyprland-sessie (de uwsm-variant).
- [x] 4.2 Schrijf `docs/login-greeter.md`: de opzet, waarom geen vinger bij het inloggen (met het bewijs uit de journal), het verbergen van de sessie, de waarschuwing over `passwd` vanuit de sessie, en de terugval. Voeg een indexregel toe aan CLAUDE.md en een verwijzing in `docs/hyprlock-fingerprint.md`. Verificatie: de bestanden bestaan en de indexregel staat in CLAUDE.md.

## Workflow follow-up

- Na de apply: change archiveren (`openspec archive lobos-login-greeter`) en de spec `desktop-login` laten syncen.
