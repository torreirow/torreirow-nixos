# Login-greeter op lobos (greetd + ReGreet)

**Laatst bijgewerkt:** 2026-12-09 · OpenSpec change `lobos-login-greeter`

## Opzet

```
LUKS (initrd) -> greetd (vt1) -> regreet-session
                                   XDG_DATA_DIRS = greeter-sessions : sessionData.desktops : (pam_env)
                                   dbus-run-session cage -s -d -- regreet-one-screen
                                     wlr-randr: eDP-1 uit als er een extern scherm is
                                     exec regreet
                 PAM greetd = substack login  (login.fprintAuth = false -> alleen wachtwoord)
```

Alles staat in `hosts/lobos/gnome-wayland.nix` (ReGreet, greetd) en `hosts/lobos/hyprland.nix`
(`security.pam.services.login.fprintAuth = false`).

- **Uiterlijk:** Adwaita (donker), Papirus-Dark, Adwaita-cursor, tekst "Welkom op lobos".
- **Achtergrond:** dezelfde als hyprpaper/hyprlock. Een tmpfiles-regel (`C`) kopieert hem bij de
  boot naar `/var/lib/regreet/background.jpg`, want de greeter-user kan `~` niet lezen.
- **Onthouden:** `/var/lib/regreet/state.toml` bewaart de laatste gebruiker en sessie (sessienaam,
  geen store-pad; daarom is het oude `hyprland-uwsm-stable.desktop` van tuigreet weg).

## Waarom geen vingerafdruk bij het inloggen

Een vinger-login ontgrendelt de gnome-keyring niet. Bewijs uit de journal (2026-12-09):

| Login                                         | `SystemPrompter`-activaties per boot |
| --------------------------------------------- | ------------------------------------ |
| vinger (`setcred grantors=pam_fprintd`)       | 39–48                                |
| wachtwoord (`grantors=pam_unix,pam_gnome_…`)  | 0–1                                  |

De greetd-stack is alleen `substack login`, dus `fprintAuth = false` staat op `login` (dat raakt
ook de TTY-login, ook daar wachtwoord). In hyprlock werkt de vinger gewoon; zie
`docs/hyprlock-fingerprint.md`.

## Alleen Hyprland via uwsm in de lijst

Zonder uwsm (`hyprland.desktop` → `start-hyprland`) bereikt de sessie `xdg-desktop-autostart.target`
niet: geen nm-applet/blueman in de tray. ReGreet leest sessies uit
`$XDG_DATA_DIRS/{wayland-sessions,xsessions}`; per bestandsnaam wint de **eerste** map, en een
`Hidden`/`NoDisplay`-bestand laat die naam wegvallen (`src/sysutil.rs`). De derivation
`greeter-sessions` staat daarom vooraan met verborgen versies van:

- `wayland-sessions/hyprland` (zonder uwsm)
- `wayland-sessions/gnome`
- `xsessions/awesome` (komt via de `XDG_DATA_DIRS` uit pam_env mee)

Over blijft alleen **Hyprland (uwsm-managed)**. Nieuwe sessie erbij of weg: de lijst in `greeterSessions`.

## Eén scherm met de dock

cage maakt standaard één canvas over alle schermen; ReGreet stond dan midden op de naad tussen eDP-1
en het externe scherm. Bevindingen:

- `cageArgs = [ "-m" "last" ]` toont alleen het externe scherm, maar ReGreet kreeg dan **geen muis- of
  toetsenbordinvoer** meer (log stopte na het opstarten). Niet gebruiken.
- Werkend: cage standaard (`-s -d`) en binnen cage het script `regreet-one-screen`, dat met
  `wlr-randr --output eDP-1 --off` het laptopscherm uitzet als er meer dan één scherm aan staat.
  cage 0.3 ondersteunt wlr-output-management. Faalt wlr-randr, dan start ReGreet toch.

## Greeter-processen na het inloggen

Gevonden 2026-12-10: de greeter-user (uid 989) startte via de globale user-sockets ook pipewire +
wireplumber. Na de login bleef de `dbus-daemon` van `dbus-run-session` als wees in de
greeter-sessie (`session-N.scope`, "abandoned"); met `KillUserProcesses=false` bleef de sessie op
"closing" en `user@989` met wireplumber de hele dag draaien, naast de eigen wireplumber. Gevolg:
gevecht om ALSA/bluez/camera (`api.alsa.acp.device … File exists`,
`GattManager1.RegisterApplication … Already Exists`).

Fix (`hosts/lobos/gnome-wayland.nix`):
- `ConditionUser=!@system` op `pipewire`/`pipewire-pulse` (socket + service) en `wireplumber`:
  geen audiostack voor uid < 1000.
- logind `KillUserProcesses=true` met `KillOnlyUsers=greeter`: alleen greeter-restanten worden
  opgeruimd; processen van andere gebruikers blijven staan. logind leest dit pas na een reboot.

Controle: na inloggen `loginctl list-sessions` → geen greeter-sessie meer, en
`systemctl status user@989.service` → inactive.

## Achtergrond via glycin (geen GStreamer)

ReGreet 0.5 laadt een statische achtergrond via glycin; de loaders (`glycin-loaders`), de
MIME-database (`shared-mime-info`) en `bwrap` (`bubblewrap`) moeten vindbaar zijn. In de
greeter-sessie ontbraken ze (nixpkgs issue #557002), waardoor ReGreet terugviel op GStreamer:
GStreamer-GL-spam, 100% CPU, een fd-lek op `background.jpg` (tot `Max open files` = 1024) en na
~15 s een bevroren login die niet op klikken reageert. `regreet-session` zet nu beide paden
(`XDG_DATA_DIRS` en `PATH`) expliciet. Controle na herstart van greetd: `regreet` idle ~0% CPU en
`ls /proc/<regreet>/fd | wc -l` blijft laag.

## Valkuilen

- **Switch toont de nieuwe greeter niet.** `greetd.service` heeft `X-RestartIfChanged=false` (zodat een
  switch je sessie niet sluit) en kreeg zijn `--config` bij de start. Uitloggen geeft dus de oude
  greeter. Nodig: reboot, of vanaf een TTY `sudo systemctl restart greetd` (sluit ook een
  grafische sessie af, dus niet vanuit Hyprland doen).
- **Wachtwoord wijzigen in de ingelogde sessie**, niet met `passwd` via TTY/SSH. Anders loopt het
  keyring-wachtwoord uit de pas met het loginwachtwoord en komen de keyring-prompts terug.
- **Na een koude start twee keer typen** (LUKS + login): bewust geaccepteerd.

## Terugval

- **TTY:** Ctrl+Alt+F2 geeft een gewone login (wachtwoord); Ctrl+Alt+F1 terug naar ReGreet.
- **Vorige generatie:** vanaf de TTY `sudo nixos-rebuild switch --rollback && sudo systemctl restart
  greetd`, of de vorige generatie kiezen in systemd-boot.
- **Terug naar tuigreet:** `services.displayManager.regreet.enable = false` en als
  `default_session.command` bijvoorbeeld
  `${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session` (de sessiefilter van
  ReGreet werkt daar niet; tuigreet gebruikt geen `XDG_DATA_DIRS`, zie git-historie vóór
  2026-12-09 voor de oude `--sessions`-opzet).
