# mpenzi: laptop van Maaike

NixOS-laptop voor Maaike, die van Windows overstapt. Kaal host-blok in de flake (geen Hyprland,
geen extraPkgs). Home-manager alleen voor Wouters shell en voor de app-standaarden van Maaike
(`docs/maaike-app-defaults.md`). OpenSpec-change: `mpenzi-laptop` (gearchiveerd), epic
`nixos-54um`.

## Overzicht

| Onderwerp     | Keuze                                                                        |
|---------------|------------------------------------------------------------------------------|
| Basis         | NixOS 26.05, Plasma 6 + SDDM (Wayland), systemd-boot, LUKS root + swap       |
| Taal          | `nl_NL.UTF-8`, `Europe/Amsterdam`, toetsenbord `us` variant `intl`           |
| Gebruikers    | `maaike` (geen wheel), `wtoorren` (wheel + ssh-key, `docs/wtoorren-admin.md`) |
| Beheer        | ssh alleen met sleutel, geen root; updates handmatig vanaf lobos             |
| Remote access | Nebula `toorren` (10.77.0.3) + RustDesk direct IP op poort 21118             |
| Apps          | Firefox, Chrome, OnlyOffice, Nextcloud, Thunderbird, Zoom, Bitwarden,        |
|               | Spotify, Signal, Audacity, ZapZap (WhatsApp), SMPlayer (standaard), VLC      |
| Webapps       | Canva en Jitsi Meet als Chrome `--app`-venster                               |
| Zelf          | Discover + Flathub                                                           |
| Herstellen    | `sudo herstel-app maaike <app\|all>` (`docs/maaike-app-defaults.md`)          |

Bestanden: `hosts/mpenzi/{configuration,hardware-configuration,plasma,apps,rustdesk}.nix`,
`modules/nebula.nix`, `modules/maaike-apps.nix`, tests `modules/nebula_vmtest.nix` en
`modules/maaike-apps_vmtest.nix`.

## Updaten (vanaf lobos)

```bash
command nixos-rebuild switch --flake .#mpenzi --target-host wtoorren@mpenzi --sudo --ask-sudo-password
```

Korter: `rebuild-remote mpenzi` (home/module/rebuild-remote) kiest zelf `mpenzi.local` of
Nebula `10.77.0.3`, slaat een onbereikbare eigen substituter (attic) over en zet de
inventaris voor vuln-radar op malandro (`docs/vuln-radar.md`).

- `command` omzeilt de alias `nixos-rebuild` = `sudo nixos-rebuild`; als root ontbreekt de
  rbw-ssh-agent (`Permission denied (publickey)`). Zie de valkuilen in `docs/nieuwe-laptop.md`.

- `wtoorren@mpenzi` werkt thuis via `mpenzi.local` (avahi), onderweg via `10.77.0.3` (Nebula).
- `@wheel` is trusted user op mpenzi; anders weigert de nix-daemon de ongesigneerde closure.
- Geen `autoUpgrade`: Maaike's laptop verandert alleen als Wouter deployt.

## Plasma-defaults

Staan in `/etc/xdg` (`kdeglobals`, `kglobalshortcutsrc`). KConfig leest die als systeemlaag ónder
`~/.config`, dus wat Maaike zelf instelt wint. Daarom bewust geen plasma-manager.

| Toets       | Actie                              |
|-------------|------------------------------------|
| Win+E       | Dolphin                            |
| Win+L       | Vergrendelen                       |
| Win+Shift+S | Schermafbeelding van een rechthoek |

Verder: dubbelklik om te openen, Firefox als standaardbrowser. Werkt een default niet bij een
bestaand account, dan heeft dat account al een eigen waarde in `~/.config/<bestand>`.

## Nebula-mesh

| Host     | Nebula-IP | Rol                          | Inbound (naast ICMP + ssh) |
|----------|-----------|------------------------------|----------------------------|
| farol    | 10.77.0.4 | lighthouse (primair) + relay | geen                       |
| malandro | 10.77.0.1 | node (via farol)             | geen                       |
| lobos    | 10.77.0.2 | node                         | tcp 3003 van malandro      |
| mpenzi   | 10.77.0.3 | node                         | tcp 21118 van lobos        |

- ICMP en ssh (tcp 22) staan op elke host open voor de hele mesh, voor beheer over en weer.
- Status: `https://status.toorren.net/nebula` (achter Authelia) pingt de drie hosts op het
  moment dat de pagina opent — geen achtergrondpoll, dus een momentopname, geen historie. De
  lijst komt uit de `hosts`-tabel hierboven (via de interne optie `toorren.nebula.hosts`).
- Het beleid staat in de `hosts`-tabel bovenin `modules/nebula.nix`. Een host erbij: regel
  toevoegen, cert maken, module importeren.
- **Lighthouses**: alleen farol, met zijn underlay-adres in `endpoints` per host. Malandro
  staat bewust niet in die lijst: als lighthouse komt hij in de static_host_map van elke node
  en dan dialen nodes hem direct, zonder farol om zijn relay te vragen. Achter NAT zonder
  werkende UDP-forward blijft die tunnel dan dood. Als gewone node leert farol zijn adres én
  relay. `relayHost` is farol; relayen kost egress en gebeurt alleen als een directe tunnel
  niet lukt.
- Farol is een `t3a.nano` in `eu-central-1` met Elastic IP `18.184.203.107` en
  `farol.toorren.net` (A, TTL 60). Deployen: `nixos-rebuild switch --flake .#farol
  --target-host root@farol.toorren.net`. Omdat het adres een EIP is, is er geen DNS-updater
  nodig — ook niet met de zone in een ander AWS-account.
- Malandro heeft geen `endpoints` meer: hij is geen lighthouse. Zijn adres komt uit de
  lighthouse-discovery van farol; lukt een directe tunnel niet, dan gaat het verkeer via de
  relay (farol).
- De host-firewall vertrouwt `nebula.toorren`; de Nebula-firewall is de enige poortwachter. Op
  wifi/LAN gaat niets extra open.
- **Tunnel dood na een herstart van Nebula.** Starten malandro en lobos op hetzelfde moment elk
  een handshake, dan kan elke kant een andere tunnel aanhouden; beide melden na ~30 s
  `Tunnel status ... state:dead` en ping/ssh over de mesh hangen, terwijl het LAN gewoon werkt.
  Gezien op 2026-11-10 na een deploy van malandro. Oplossing: `sudo systemctl restart
  nebula@toorren` op één van beide kanten (hier lobos).
- **Zonder certificaten staat Nebula uit.** De module kijkt of `secrets/nebula-ca.crt.age` en
  `secrets/nebula-<host>.{crt,key}.age` bestaan. Ontbreken ze, dan bouwt de host gewoon en meldt
  de evaluatie `toorren.nebula: ... ontbreken`.
- Test: `nix build .#checks.x86_64-linux.nebula -L` (drie VM's met wegwerp-certs: ssh tussen
  alle hosts, lobos mag 21118 op mpenzi en malandro niet, 21118/3003 dicht op de underlay).

### Certificaten maken (handmatig, op lobos)

```bash
nebula-cert ca -name toorren -duration 87600h       # CA-sleutel naar Vaultwarden, NIET de repo
nebula-cert sign -name malandro -ip 10.77.0.1/24
nebula-cert sign -name lobos    -ip 10.77.0.2/24
nebula-cert sign -name mpenzi   -ip 10.77.0.3/24
```

Daarna per bestand versleutelen met ragenx (`ragenx -e secrets/nebula-<host>.crt.age`, inhoud via
stdin) volgens de recipients in `secrets/secrets.nix`. Voor mpenzi eerst de host-key toevoegen en
de uitgecommentarieerde regels aanzetten. De `.age`-bestanden moeten in git staan, anders ziet de
flake ze niet.

`home/RUNME.sh new_nebula_node` gaat uit van een CA-sleutel in de repo
(`secrets/nebula-ca.key.age`). Dat is hier bewust niet zo; gebruik het script niet voor deze mesh.

Geen router-forward nodig: farol is publiek bereikbaar en is de enige lighthouse/relay. Malandro
is een gewone node; verkeer naar hem loopt via farol als een directe tunnel niet lukt.

## RustDesk

- mpenzi draait `rustdesk --service` als systeemservice (zoals het upstream .deb-pakket). Onder
  Wayland (de Plasma-sessie van Maaike) doet die niets: het log toont `cannot open display:` en
  poort 21118 luistert niet. Getest 2026-11-04.
- Werkwijze: Maaike opent RustDesk zelf als ze hulp wil en keurt "scherm delen" goed. Zolang het
  venster open is, luistert RustDesk op 21118 (alleen bereikbaar via Nebula, dicht op het LAN).
  Bewust geen autostart.
- Bij de start zet de service `direct-server = 'Y'` in `/root/.config/rustdesk/RustDesk2.toml`,
  alleen als die optie er nog niet staat.
- Verbinden vanaf lobos: RustDesk openen, `10.77.0.3` als ID invullen.

**Na de eerste deploy controleren** (de seed is niet op hardware getest): open RustDesk op mpenzi →
Instellingen → Beveiliging → "Directe IP-toegang inschakelen" moet aan staan met poort 21118. Staat
hij uit, zet hem daar aan; de GUI-keuze blijft staan.

Open punt: de publieke ID-server van RustDesk staat nog aan. Verbinden op ID (met wachtwoord) kan
dus nog. Uitzetten kan met een eigen of dummy rendezvous-server; dat valt buiten deze change.

## Waarom geen jitsi-meet-electron

In nixpkgs 26.05 hangt dat pakket aan Electron 41, dat EOL is en als insecure staat gemarkeerd. Een
insecure pakket op de laptop van een beginnende gebruiker willen we niet. Jitsi werkt in Chrome net
zo goed, dus het is een webapp geworden.

## Energiebeheer en podcastprofiel

Standaard gelden de Plasma-energie-instellingen (in slaapstand na inactiviteit, op batterij en
aan de lader). Voor een podcastopname kan het aparte profiel **podcast** aan: via het icoon in de
systeembalk (rood opnamepunt, alleen zichtbaar als het aan staat), menu **Podcastprofiel aan/uit** of
`podcast-profiel aan|uit|status|toggle`. Het blokkeert slaapstand,
schermvergrendeling en scherm-uit zolang het aanstaat; het staat standaard uit en stopt bij
uitloggen of herstarten. Bij de eerste deploy daarna worden Maaikes oude
`powermanagementprofilesrc` en `powerdevilrc` eenmalig als `*.bak-<datum>` opzijgezet, zodat
Plasma weer de systeemdefaults gebruikt. Zie `docs/podcast-mpenzi.md`.

## Slaapstand (IdeaPad 5 14ARE05)

Dit model kent alleen `s2idle` (BIOS `DTCN24WW`; fwupd heeft geen BIOS-update, Lenovo's installer
vraagt Windows).

- Wekken kan met een toets, het touchpad, de aan/uit-knop of het deksel (getest 2026-11-05).
- De wek-druk op de aan/uit-knop zette hem uit: udev laadt naast `button` ook de kernelmodule
  `tiny_power_button` (alias `acpi*:LNXPWRBN:*`), en die stuurt bij elke druk zelf `SIGRTMIN+4`
  (poweroff) naar PID 1, buiten logind en Plasma om. Het uitzetten bleef hangen op de bevroren
  sessies.
- Fix (`hosts/mpenzi/power.nix`): `tiny_power_button` op de blacklist. De knop is dan een gewone
  toets voor logind/Plasma; logind negeert hem vlak na het wekken (`HoldoffTimeoutSec`).
- Controle: `lsmod | grep tiny_power_button` geeft niets; na wekken met de knop blijft hij aan
  (getest 2026-11-05).
- Hibernate werd geblokkeerd door Bitwarden Desktop: die houdt geheime data in `memfd_secret`
  (secretmem), en zolang dat geheugen bestaat weigert de kernel hibernate. Opgelost via de
  instelling **System authentication** in Bitwarden Desktop (2026-11-09).
- Werkt dit niet: het verborgen BIOS-menu kan naar S3 schakelen (ArchWiki "Lenovo IdeaPad 5
  14are05"). Handwerk in het BIOS, alleen als laatste stap.

## Handmatige stappen

Bean `nixos-w4ci`: eerste deploy, host-key, wachtwoorden, Nebula-CA/certs, router, RustDesk-check,
sysadmin weghalen.
