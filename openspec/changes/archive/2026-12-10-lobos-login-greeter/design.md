# Design

## Context

Huidige opzet op lobos (zie proposal.md voor het waarom):

```
LUKS (initrd) -> greetd -> tuigreet (TTY)
                   PAM greetd = include "login"  -> pam_fprintd vóór pam_unix
                   sessies uit: /etc/wayland-sessions (hyprland-uwsm-stable.desktop)
                                /run/current-system/sw/share/wayland-sessions
                                  hyprland.desktop        (start-hyprland, geen uwsm)
                                  hyprland-uwsm.desktop   (uwsm, store-pad)
                                /run/current-system/sw/share/xsessions (awesome)
```

Bewijs uit de journal (bijgehouden in de sessie van 2026-12-09):
- Een vinger-login (`setcred grantors=pam_fprintd`) gaf 39–48 `org.gnome.keyring.SystemPrompter`-activaties
  per boot. Een wachtwoord-login (`grantors=pam_unix,pam_gnome_keyring,…`) gaf er 0–1. Het
  keyring-wachtwoord is dus gelijk aan het loginwachtwoord.
- Sinds ~5 dec liep de sessie als `start-hyprland` in `session-N.scope`, zonder `wayland-wm@`-unit. Daardoor
  is `xdg-desktop-autostart.target` nooit bereikt. Op 2 dec werd "XDG Autostart for session of
  hyprland.desktop" nog wel gehaald.
- ReGreet 0.5.0 zoekt sessies in `$XDG_DATA_DIRS/{wayland-sessions,xsessions}` en respecteert de keys
  `Hidden` en `NoDisplay`. De laatste keuze staat in `/var/lib/regreet/state.toml`.
- `programs.regreet.enable` zet `services.greetd.settings.default_session.command` met `mkDefault` op
  `dbus-run-session cage <cageArgs> -- regreet`, en zet `accounts-daemon` aan.

## Goals / Non-Goals

**Goals:**
- Wachtwoord-login die de keyring altijd opent (requirement "Keyring opent bij inloggen").
- Onmogelijk maken om Hyprland zonder uwsm te starten vanuit de greeter.
- Grafische greeter die op tuigreet terug te zetten is zonder de andere twee punten te raken.

**Non-Goals:**
- Vingerafdruk-login met keyring-unlock (opties B/C hieronder): bewust niet nu.
- Wijzigingen aan hyprlock of `lockscreen-unlock`.
- Autologin.
- De GNOME-sessie of awesome weghalen. Die blijven kiesbaar.

## Decisions

### D1. Vingerafdruk uit de greetd-PAM-stack (optie D)
`security.pam.services.login.fprintAuth = false`. Dit is hetzelfde patroon als `hyprlock` in
`hosts/lobos/hyprland.nix`. Het staat op `login` en niet op `greetd`: de greetd-stack bestaat alleen uit
`auth substack login` (enz.), dus `pam_fprintd` komt uit `login`. `login` is verder alleen de TTY-login,
en die hoort volgens de spec ook met wachtwoord te gaan. (Ontdekt bij taak 1.1.)

Overwogen alternatieven:
- **A. Lege keyring-wachtwoord**: afgewezen. `login.keyring` en de `granted-aws-*`-keyrings zouden
  onversleuteld op schijf en in backups staan.
- **B. LUKS-passphrase via `pam_gdm.so` (kernel-keyring `cryptsetup`)**: elegant (één keer typen),
  maar vereist dat LUKS-pw = loginwachtwoord, werkt alleen in een kort venster na de boot, en `pam_gdm`
  is niet bedoeld voor gebruik buiten GDM. Kan later als aparte change.
- **C. TPM-verzegeld keyring-wachtwoord + `gnome-keyring-daemon --unlock`**: eigen code, een race met
  vroege apps, en PCR-binding die breekt bij updates.

Gevolg: na een koude start typt de gebruiker twee keer (LUKS + login). Overdag blijft de vinger
werken in hyprlock.

### D2. Sessie zonder uwsm verbergen via een greeter-lokale `XDG_DATA_DIRS`-overlay
We maken een kleine derivation `greeter-sessions` met `share/wayland-sessions/hyprland.desktop`
(`Hidden=true`, `NoDisplay=true`). Die zetten we **vooraan** in `XDG_DATA_DIRS`, alleen voor het
greeter-commando:
`env XDG_DATA_DIRS=${greeter-sessions}/share:$XDG_DATA_DIRS dbus-run-session cage … -- regreet`
(dit overschrijft de `mkDefault` van de regreet-module).

Volgens de XDG-spec wint bij dezelfde desktop-file-ID de eerste map. De verborgen variant schaduwt dan
die van het Hyprland-pakket. Er blijft één Hyprland-sessie zichtbaar: `hyprland-uwsm.desktop` (uwsm).
Het eigen `hyprland-uwsm-stable.desktop` in `/etc/wayland-sessions` is bij ReGreet niet nodig, omdat
ReGreet geen pad onthoudt maar een sessienaam. Dat vervalt (zie D4).

Overwogen alternatieven:
- `programs.hyprland.package` met `overrideAttrs` om `hyprland.desktop` aan te passen: afgewezen, want
  dat dwingt een bronbuild van Hyprland af.
- `services.displayManager.sessionPackages` met `mkForce` beperken: verbergt niets in
  `/run/current-system/sw/share`, waar het Hyprland-pakket via `systemPackages` toch al staat.
- `XDG_DATA_DIRS` van de greeter volledig vervangen: dan mist de greeter iconen en thema's.

**Te verifiëren (taak):** of ReGreet bij dubbele IDs de eerste map laat winnen. Zo niet, dan valt het
plan terug op een `XDG_DATA_DIRS` met alleen gecureerde sessiemappen plus de thema- en icoonmappen die
de greeter nodig heeft.

### D3. ReGreet als greeter, tuigreet blijft als terugval in de config
`programs.regreet.enable = true` met een achtergrond (dezelfde als hyprpaper/hyprlock), een
GTK-thema en een cursor die passen bij de desktop. De tuigreet-regel blijft als commentaar staan, zodat
terugzetten één regel is. D1 en D2 werken ook met tuigreet, want ze zitten in PAM en in de sessiebronnen.

### D4. Opruimen van tuigreet-specifieke delen
`environment.etc."wayland-sessions/hyprland-uwsm-stable.desktop"` en de `--sessions`-argumenten waren er
voor tuigreet's `--remember-session`, die het Exec-pad onthoudt. ReGreet onthoudt de sessienaam, dus
een store-pad dat verandert is daar geen probleem. Het bestand gaat weg zodra ReGreet bewezen werkt
(laatste taak). Dan blijft er geen tweede "Hyprland (UWSM)" in de lijst staan.

## Risks / Trade-offs

- [ReGreet/cage start niet (GPU, DisplayLink-scherm)] → TTY-login blijft beschikbaar, en terugdraaien kan
  via de vorige generatie in systemd-boot. Cage toont op alle schermen. Eventueel met `cageArgs = [ "-s" ]`
  (VT-switch toestaan).
- [Schaduwen via `XDG_DATA_DIRS` werkt niet in ReGreet] → terugval uit D2. Wordt gecontroleerd vóór de switch,
  met `regreet --demo`, of anders na de switch op de TTY.
- [Keyring-wachtwoord gaat later uit de pas lopen met het loginwachtwoord (`passwd` vanuit TTY/SSH)] →
  dan komen er weer prompts. Mitigatie: in de docs vastleggen dat je het wachtwoord in de ingelogde sessie
  wijzigt.
- [Langer typen na koude start] → bewust geaccepteerd (D1).

## Migration Plan

1. D1 + D2 met tuigreet nog actief bouwen en switchen. Uitloggen, inloggen met wachtwoord, en controleren
   op geen keyring-prompts en `xdg-desktop-autostart.target` actief.
2. D3: ReGreet aanzetten, switchen, uitloggen en opnieuw inloggen.
3. D4: het tuigreet-sessiebestand opruimen.

Terugdraaien kan per stap via git revert of de vorige generatie in systemd-boot.
