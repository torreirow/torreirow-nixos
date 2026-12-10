# Design

## Context

Zie proposal.md - Why. Relevante huidige stand:

- `home/hyprland/default.nix` start `services.hyprpaper` met één plaatje, `fit_mode = "cover"`, voor alle
  monitoren.
- `home/hyprland/wayle.nix` genereert `~/.config/wayle/config.toml` via `xdg.configFile` (een `''…''`-string).
  Er staat geen `[wallpaper]`-blok in, dus gelden de defaults: `engine-enabled = true`,
  `cycling-enabled = false`, `theme-provider = "wayle"`.
- De wallpaper-backend zit in de crate `wayle-wallpaper` 0.1.3 (ook in de Cargo.lock van de eigen fork).
  `backend/awww/mod.rs` gebruikt `awww`/`awww-daemon` als `awww` in PATH staat, anders `swww`/`swww-daemon`.
  `backend/awww/daemon.rs` doet `<client> query` en start de daemon zelf als die niet draait.
- `FitMode` default is `fill` = schalen tot het scherm bedekt is, bijsnijden (gelijk aan hyprpapers `cover`).
- `types/cycling.rs` leest alleen direct in de map (geen submappen) en filtert op extensie
  (png, jpg, jpeg, gif, bmp, tga, tiff, webp, …).
- De map `~/Pictures/_backgrounds/biblical` bevat 8 afbeeldingen: 5 JPEG's van 1344x756 en 3 PNG's van 1672x941.

## Goals / Non-Goals

**Goals:**
- Rotatie volledig declaratief vanuit Nix, zonder patch in de wayle-fork.
- Eén achtergronddaemon (awww, aangestuurd door wayle).

**Non-Goals:**
- Kleurextractie (matugen/wallust/pywal) — het palet blijft vast.
- Een roterende achtergrond voor ReGreet of hyprlock.
- De afbeeldingen zelf opschalen of in Nix beheren; de map blijft gewone gebruikersdata buiten de repo.
- Andere hosts (mpenzi gebruikt Plasma, malandro heeft geen desktop).

## Decisions

**1. Wayle-cycling met awww in plaats van hyprpaper + timer of wpaperd.**
Wayle draait al en heeft rotatie, shuffle, per-scherm-keuze en overgangen ingebouwd; er hoeft alleen een
pakket bij. Alternatieven: hyprpaper + systemd-timer met `hyprctl hyprpaper wallpaper` (geen overgang, eigen
script voor per-scherm-shuffle) en wpaperd (extra daemon naast een al werkende engine). Verworpen omdat ze
meer eigen onderdelen opleveren voor minder functionaliteit.

**2. `awww` in `home.packages` plus een eigen `awww-daemon.service`, gestart vóór wayle.**
*(Herzien tijdens apply, 2026-12-09.)* Oorspronkelijk zou wayle de daemon zelf starten. In de praktijk
ging dat mis:
- De cycle-runner van `wayle-wallpaper` 0.1.3 past het eerste plaatje toe zonder `wait_for_daemon()`
  (`tasks/cycle_runner.rs:259`). Is de daemon nog niet klaar, dan volgt `wallpaper daemon is not running` en
  blijft het scherm zwart tot de volgende wissel (15 min). In twee van de drie herstarts ging dat mis.
- De zelf gestarte daemon draait in de cgroup van `wayle.service` en gaat bij elke wayle-restart mee, dus
  de race treedt bij elke start op.
- Wayle onthoudt per proces of het `awww` of `swww` gebruikt (`OnceLock`). Na de eerste installatie van awww
  is daarom één herstart van wayle nodig.

Daarom: `systemd.user.services.awww-daemon` (`PartOf`/`After`/`WantedBy` `graphical-session.target`) met
een `ExecStartPost` die maximaal 5 s wacht tot `awww query` slaagt. `wayle.service` krijgt
`Wants`/`After = awww-daemon.service`. Wayle start dus pas als de socket antwoordt, ziet via `query` dat de
daemon draait en start er zelf geen. Getest met een tijdelijke unit: 0 fouten, twee schermen met elk een
eigen plaatje. Alternatief: `wait_for_daemon()` toevoegen in de wayle-fork. Verworpen voor nu, want daarvoor
zijn een push, een flake-update en een nieuwe cargo-hash nodig, en de unit werkt ongeacht de upstream-fix.
Wayle vindt `awww` via de sessie-PATH (uwsm); een eigen `Environment=PATH` is niet nodig.

**3. Het `[wallpaper]`-blok in de bestaande config.toml-string.**

```toml
[wallpaper]
engine-enabled = true
transition-type = "simple"
transition-duration = 0.7
cycling-enabled = true
cycling-directory = "/home/wtoorren/Pictures/_backgrounds/biblical"
cycling-mode = "shuffle"
cycling-interval-mins = 15
cycling-same-image = false
```

Het pad wordt opgebouwd uit `config.home.homeDirectory` (dus `config` toevoegen aan de module-argumenten
van `wayle.nix`). Dat is betrouwbaarder dan `~`, waarvan niet zeker is of wayle het uitbreidt. De defaults die
we bewust willen staan er ook expliciet in (`engine-enabled`, `transition-*`), zodat een andere default in een
toekomstige wayle-versie de afspraak niet ongemerkt verandert. `monitors = []` blijft weg: met
`fit-mode = fill` als default is een per-monitor-entry niet nodig, en vaste connectornamen zouden breken op
wisselende DP-namen achter het dock.

**4. hyprpaper helemaal weg, inclusief de `wallpaper`-let-binding.**
Twee tekenaars op de background-layer zitten elkaar in de weg. ReGreet verwijst in
`hosts/lobos/gnome-wayland.nix` zelf naar het pad als string en hangt niet af van de let-binding.

**5. Runtime-instellingen.**
Wayle schrijft GUI-wijzigingen naar `~/.config/wayle/runtime.toml`, en die waarden kunnen voorrang krijgen op
`config.toml` (niet in de broncode nagekeken). Er staat nu geen `[wallpaper]` in, dus er is geen conflict. Bij verificatie controleren dat dat
zo blijft.

**6. Nieuw aangesloten scherm meteen een plaatje: patch van `wayle-wallpaper` in de wayle-fork.**
*(Toegevoegd tijdens apply, 2026-12-10.)* Na een resume kwam het dock terug als DP-11 (eerst DP-10) en bleef
dat scherm zwart. `register_monitor` (`service.rs`) kiest wel een startindex, maar tekent niets; de output-watcher
(`tasks/mod.rs`) doet na `OutputEvent::Added` ook niets. Een nieuw scherm blijft dus zwart tot de volgende
wissel (max. 15 min monotoon, en langer als er tussendoor een suspend is). Upstream 0.1.4 heeft hetzelfde
gedrag. De crate komt uit `wayle-rs/wayle-services` (crates.io), niet uit de fork.

Gekozen: een gevendorde kopie van 0.1.3 in de fork (`patches/wayle-wallpaper/`) via `[patch.crates-io]`, met
een kleine fix: bij registratie tijdens actieve cycling meteen het plaatje voor de startindex in de status
zetten, en de output-watcher tekent een nieuw scherm direct, met een paar korte retries omdat awww-daemon de
output soms net later ziet. `wait_for_daemon()` wordt daar bewust niet gebruikt: dat is een eenmalige `Notify`
die bij de start al verbruikt is, dus een tweede wacht zou 10 s tot de timeout duren. Alternatief: een
workaround in de `wayle-monitor-router` met `awww img -o <scherm>`. Verworpen, want dan kiest een tweede partij
plaatjes buiten wayle om. De fix is geschikt als upstream-PR voor `wayle-services`.

## Risks / Trade-offs

- [Afbeeldingen zijn kleiner dan de schermen (1344/1672 vs 1920 breed) en worden opgeschaald, dus ze zijn
  wat zachter] → Geaccepteerd; de oplossing is grotere bronbestanden, buiten deze change.
- [Kort zwart scherm na het inloggen totdat wayle en awww-daemon klaar zijn; hyprpaper vulde dat gat] →
  Geaccepteerd (naar verwachting < 1 s). Terugvaloptie als het stoort: een effen `misc.background_color` in
  Hyprland.
- [awww-daemon crasht met `already running` als er al een daemon op de socket zit (bijvoorbeeld een
  achtergebleven exemplaar uit wayle's cgroup)] → Bij de overstap eerst wayle stoppen (dat neemt zijn
  daemon mee) en dan de units starten; daarna start wayle zelf geen daemon meer.
- [Startrace in wayle-wallpaper zelf blijft bestaan] → Ondervangen door de volgorde en de readiness-wacht.
  Als een wayle-update het oplost, kan de unit blijven; die is dan alleen overbodig.
- [Een wayle-update (of een rebase van de fork) verandert het backend, bijvoorbeeld alleen nog `awww` of
  een andere config-sleutel] → Verificatie in de tasks controleert dat het log bij de start geen
  `cannot check … status` meer toont; de documentatie noemt de crate-versie.
- [Lege of ontbrekende map] → Wayle toont dan niets nieuws; dit staat als bekende valkuil in de documentatie.

## Migration Plan

1. Wijzigingen in `default.nix` en `wayle.nix`, `home-manager switch` (door Wouter zelf).
2. hyprpaper wordt door de switch gestopt. Daarna `systemctl --user stop wayle` (en een eventuele tijdelijke
   daemon), vervolgens `systemctl --user start awww-daemon wayle`, of gewoon opnieuw inloggen.
3. Controleren: `pgrep -a awww-daemon`, geen `hyprpaper`, en `journalctl --user -u wayle` zonder awww-waarschuwing.

Rollback: de commit terugdraaien en opnieuw switchen; hyprpaper komt terug met het vaste plaatje.
