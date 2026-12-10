# Tasks

## 1. hyprpaper verwijderen

- [x] 1.1 Verwijder `services.hyprpaper` en de `wallpaper`-let-binding uit `home/hyprland/default.nix`, en haal "hyprpaper" uit het commentaar over graphical-session.target; verifieer met `grep -rn hyprpaper home/hyprland` (geen treffers)

## 2. Wayle-wallpaper-rotatie aanzetten

- [x] 2.1 Voeg `config` toe aan de module-argumenten van `home/hyprland/wayle.nix` en zet `pkgs.awww` in `home.packages`; verifieer dat `nix eval --raw nixpkgs#awww.version` 0.12.x geeft en dat de module evalueert (zie 2.3)
- [x] 2.2 Voeg het `[wallpaper]`-blok uit design.md (beslissing 3) toe aan `xdg.configFile."wayle/config.toml".text`, met `cycling-directory` opgebouwd uit `config.home.homeDirectory`; verifieer na build dat de gegenereerde `config.toml` het blok bevat met het absolute pad `/home/wtoorren/Pictures/_backgrounds/biblical`
- [x] 2.3 Bouw de home-manager-generatie zonder te activeren (`home-manager build --flake .#wtoorren@linuxdesktop --impure`) en verifieer dat de build slaagt en `awww` en `awww-daemon` in het home-path staan
- [x] 2.4 Controleer dat `~/.config/wayle/runtime.toml` geen `[wallpaper]`-sectie bevat die de declaratieve waarden overschrijft; verifieer met `grep -n wallpaper ~/.config/wayle/runtime.toml` (geen treffer of alleen onschuldige waarden)
- [x] 2.5 Voeg `systemd.user.services.awww-daemon` toe (ExecStartPost wacht tot `awww query` slaagt) en geef `wayle.service` `Wants`/`After = awww-daemon.service`, omdat wayle anders het eerste plaatje vóór de daemon toepast (design.md, beslissing 2); verifieer met `home-manager build` dat beide units zo gegenereerd worden
- [x] 2.6 Werk `docs/wallpaper-rotatie.md` bij voor de eigen daemon-unit (diagram, valkuilen, debug); verifieer dat de doc geen "wayle start de daemon zelf" meer als werking noemt

## 3. Documentatie

- [x] 3.1 Schrijf `docs/wallpaper-rotatie.md`: werking (wayle kiest awww/swww via PATH en start de daemon zelf, crate `wayle-wallpaper` 0.1.3), instellingen, map en geen submappen, ReGreet/hyprlock buiten scope, valkuilen (runtime.toml-overrides, kleine bronbestanden, lege map, oude awww-daemon na een restart van wayle) en debug-commando's; verifieer dat elk genoemd pad en commando bestaat
- [x] 3.2 Voeg een indexregel voor `docs/wallpaper-rotatie.md` toe aan `CLAUDE.md` onder "Contextbestanden"; verifieer dat de regel het bestand noemt

## 3b. Nieuw scherm meteen een plaatje (wayle-fork)

- [x] 3b.1 Vendor `wayle-wallpaper` 0.1.3 in de fork onder `patches/wayle-wallpaper/` met `[patch.crates-io]` in de root-`Cargo.toml`; verifieer met `cargo metadata` dat `wayle-wallpaper` uit het pad komt
- [x] 3b.2 Fix in de gevendorde crate (design.md, beslissing 6): `register_monitor` zet bij actieve cycling meteen het plaatje, en de output-watcher tekent een nieuw scherm direct (met retry); verifieer met `cargo test -p wayle-wallpaper` en `cargo check -p wayle-shell`
- [x] 3b.3 Bouw wayle met de lokale fork (`nix build --override-input wayle-src git+file://…`), werk de `fetchCargoVendor`-hash in `overlays/wayle.nix` bij, en verifieer dat de build slaagt
- [x] 3b.4 Na commit/push van de fork (door Wouter) en `nix flake update wayle-src` + switch: verifieer dat het externe scherm na opnieuw aansluiten van het dock binnen een paar seconden een plaatje uit `biblical` toont (`awww query`)
- [x] 3b.5 Werk `docs/wallpaper-rotatie.md` bij (de patch, waar hij staat, en het upstream-PR-kandidaatschap); verifieer dat de doc de patchlocatie noemt

## 4. Integratie op lobos (na `home-manager switch` door Wouter)

- [x] 4.1 Na switch, `systemctl --user stop wayle awww-test` en `systemctl --user start awww-daemon wayle`: verifieer dat `pgrep -a hyprpaper` niets geeft, `pgrep -a awww-daemon` één proces toont in de cgroup `awww-daemon.service` en `journalctl --user -u wayle -b` geen `cannot check … status` meer bevat sinds de restart
- [x] 4.2 Verifieer dat de schermen een plaatje uit `biblical` tonen (`awww query`), dat laptop en extern scherm verschillende plaatjes kunnen hebben, dat het scherm volledig bedekt is zonder balken, en dat de bar-kleuren ongewijzigd blijven
- [x] 4.3 Verifieer de wissel met crossfade: tijdelijk `cycling-interval-mins` op 1 zetten in een testconfig (of 15 min wachten) en controleren dat `awww query` een ander pad toont na het interval; daarna terug naar 15
