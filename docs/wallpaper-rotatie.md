# Wallpaper-rotatie op lobos (wayle + awww)

De bureaubladachtergrond van de Hyprland-sessie wisselt elke 15 minuten naar een willekeurig
plaatje uit `~/Pictures/_backgrounds/biblical`, met een crossfade van 0,7 s. Elk scherm kiest
een eigen plaatje. Ingevoerd met de OpenSpec-change `wayle-wallpaper-rotatie` (december 2026);
daarvóór toonde hyprpaper één vast plaatje (`bg-christ-splash.jpg`).

## Hoe het werkt

```
 graphical-session.target
   |
   +-- awww-daemon.service  (home/hyprland/wayle.nix)
   |     ExecStartPost: wacht max 5 s tot "awww query" slaagt
   |
   +-- wayle.service  (Wants/After awww-daemon.service)
         +-- [wallpaper] in ~/.config/wayle/config.toml (declaratief, xdg.configFile)
         +-- "awww" in PATH (pkgs.awww)  --> gebruikt awww i.p.v. swww
         +-- "awww query" slaagt          --> start zelf geen daemon
         +-- cycle-runner: elke 15 min per scherm "awww img <pad> --transition-type simple ..."
```

- De logica zit in de crate `wayle-wallpaper` 0.1.3 (`backend/awww/mod.rs`, `daemon.rs`,
  `tasks/cycle_runner.rs`), ook in de Cargo.lock van de eigen wayle-fork.
- **Waarom een eigen `awww-daemon.service`?** Wayle kan de daemon zelf starten, maar de cycle-runner
  past het eerste plaatje toe zonder te wachten tot de daemon klaar is (`cycle_runner.rs:259`). Dat
  gaf `wallpaper daemon is not running` en een zwart scherm tot de volgende wissel (15 min). Bovendien
  zat die daemon in de cgroup van wayle en ging hij bij elke wayle-restart mee. Met de eigen unit plus
  een readiness-wacht start wayle pas als de socket antwoordt.
- Wayle onthoudt per proces of het awww of swww gebruikt (`OnceLock`). Wordt awww pas geïnstalleerd
  terwijl wayle al draait, dan blijft die bij `neither awww nor swww found in PATH` tot een herstart.
- `theme-provider` blijft de default `wayle`: de bar houdt het vaste Tokyo Night-palet; er
  is geen kleurextractie (matugen/wallust/pywal).
- `fit-mode` is de default `fill`: schalen tot het scherm bedekt is, bijsnijden (zoals hyprpapers
  `cover`). Er staan geen `[[wallpaper.monitors]]`-entries in; vaste connectornamen zouden breken
  op de wisselende DP-namen achter het dock.

## Patch in de wayle-fork: nieuw scherm meteen een plaatje

Upstream `wayle-wallpaper` (0.1.3 en 0.1.4) registreert een tijdens de sessie aangesloten scherm
wel, maar tekent het niet. Na het (her)aansluiten van het dock, of na een resume waarbij DP-10
DP-11 wordt, bleef dat scherm zwart tot de volgende wissel. De fork (`~/data/git/torreirow/wayle`)
heeft daarom een gevendorde, gepatchte kopie in `patches/wayle-wallpaper/` (uitleg in
`PATCH.md` daar), ingehangen met `[patch.crates-io]` in de root-`Cargo.toml`. Een nieuw scherm
krijgt nu meteen een plaatje. Weghalen zodra upstream (`wayle-rs/wayle-services`) dit heeft; de
patch is kandidaat voor een PR.

Volgorde bij een wijziging: fork committen en pushen → `nix flake update wayle-src` → de
`fetchCargoVendor`-hash in `overlays/wayle.nix` klopt alleen bij de bijbehorende `Cargo.lock`. Lokaal
testen zonder push kan met `--override-input wayle-src path:<kopie zonder target/ en .git>`.

## Timer en suspend

De wisseltimer loopt op de monotone klok en staat stil tijdens een suspend. Na het ontwaken
volgt de volgende wissel dus pas als de resterende tijd van vóór de suspend verstreken is (gemeten
op 2026-12-10: suspend 23:04, resume 03:33, wissel 03:40).

## Instellingen

In `home/hyprland/wayle.nix`, blok `[wallpaper]`:

| Sleutel                 | Waarde                                       |
|-------------------------|----------------------------------------------|
| `engine-enabled`        | `true`                                       |
| `transition-type`       | `simple` (crossfade)                         |
| `transition-duration`   | `0.7`                                        |
| `cycling-enabled`       | `true`                                       |
| `cycling-directory`     | `~/Pictures/_backgrounds/biblical` (absoluut) |
| `cycling-mode`          | `shuffle`                                    |
| `cycling-interval-mins` | `15`                                         |
| `cycling-same-image`    | `false` (elk scherm een eigen plaatje)       |

Andere overgangen: `none`, `fade`, `left`, `right`, `top`, `bottom`, `wipe`, `wave`, `grow`,
`center`, `outer`, `any`, `random`.

## Plaatjes

- Alleen bestanden **direct** in de map tellen mee, geen submappen. Extensies: png, jpg, jpeg,
  gif, bmp, tga, tiff, webp, pnm, farbfeld (een AVIF zonder extensie, zoals `office1`, telt niet mee).
- Plaatjes toevoegen of weghalen kan zonder rebuild.
- De huidige bestanden zijn 1344x756 en 1672x941 en worden opgeschaald naar 1920 breed. Ze zijn
  daardoor wat zachter. Voor een scherper beeld zijn bronbestanden van minstens 1920x1200 nodig.

## Buiten scope

- **ReGreet** (inlogscherm) houdt `bg-christ-splash.jpg`, zie `hosts/lobos/gnome-wayland.nix`
  (`/var/lib/regreet/background.jpg`) en `docs/login-greeter.md`.
- **hyprlock** gebruikt `path = "screenshot"` en toont dus vanzelf het actuele plaatje (geblurd).

## Valkuilen

- **`runtime.toml`**: wijzigingen die je via wayle's instellingen-GUI maakt, komen in
  `~/.config/wayle/runtime.toml` en kunnen de declaratieve waarden overschrijven. Werkt de
  rotatie anders dan verwacht, kijk dan of daar een `[wallpaper]`-sectie is opgedoken.
- **`already running`-crash**: `awww-daemon` start niet als er al een daemon op de socket zit
  (bijvoorbeeld een exemplaar dat wayle zelf startte vóór deze unit bestond). Stop eerst wayle
  (dat neemt zijn daemon mee) en start dan `awww-daemon` en `wayle`.
- **Restart van wayle**: de daemon blijft gewoon draaien, want hij zit in een eigen unit.
- **Lege of ontbrekende map**: dan wisselt er niets, en het scherm houdt het laatste plaatje
  of blijft zwart.
- **Kort zwart scherm na inloggen**: tot wayle en awww-daemon klaar zijn (minder dan een seconde).
- **Na de overstap** draait de oude `hyprpaper.service` door tot je opnieuw inlogt of
  `systemctl --user stop hyprpaper` doet. Tot die tijd tekenen hyprpaper en awww allebei een achtergrond.

## Debug

```bash
systemctl --user status awww-daemon wayle             # draaien beide?
awww query                                            # welk plaatje op welk scherm
journalctl --user -u wayle -b | grep -iE 'awww|swww|wallpaper|cycl'
grep -A10 '^\[wallpaper\]' ~/.config/wayle/config.toml
grep -n -i wallpaper ~/.config/wayle/runtime.toml     # overrides?
systemctl --user restart wayle                        # config opnieuw inlezen (daemon blijft)
systemctl --user restart awww-daemon wayle            # alles opnieuw, in de juiste volgorde
```
