# Design

## Context

De Hyprland-config van lobos staat in `home/hyprland/` als home-manager-`settings` in hyprlang-vorm (strings
zoals `"SUPER, 3, workspace, 3"`). Hyprland 0.57 (nixpkgs 26.11) kent alleen nog een Lua-configmanager:
`Config::initConfigManager()` maakt altijd `Lua::CConfigManager` aan, en als `hyprland.lua` ontbreekt schrijft
hij een standaardconfig. Home-manager 26.11 kan Lua genereren (`configType = "lua"`): elke attribuut-sleutel
wordt een `hl.<naam>(…)`-aanroep, een lijst geeft één aanroep per element, `_args` geeft meerdere argumenten,
`_var` maakt een `local`, en `lib.generators.mkLuaInline` levert rauwe Lua.

De Lua-API is meer dan een andere notatie. Dispatchers zijn functies (`hl.dsp.focus({ workspace = 3 })`,
`hl.dsp.window.move({ workspace = 3 })`, `hl.dsp.exec_cmd("…")`), bind-vlaggen zijn een opties-tabel
(`{ locked = true, repeating = true, mouse = true }`), en regels zijn tabellen met `match = { … }`.

Ook de IPC is veranderd:
- `hyprctl dispatch X` wordt intern `return hl.dispatch(X)`, dus X moet een Lua-expressie zijn.
- `hyprctl keyword` bestaat niet meer. De vervanger is `hyprctl eval '<lua>'`.

Huidige stand: lobos draait op `rescue-2605` (= generatie 992, nixpkgs 26.05, Hyprland 0.55.4). Een
lobos-switch op 26.11 levert nu een sessie op die meteen stopt (0.55-pin, `CBackend::create() failed!`)
of een kale standaardconfig geeft (0.57 zonder pin).

Om te migreren (telling 2026-12-09):

| Bestand                   | Inhoud                                                          |
| ------------------------- | --------------------------------------------------------------- |
| `bindings.nix`            | ±84 bind/bindm/bindl/bindel-regels; display-mode-script         |
| `looknfeel.nix`           | general/decoration/animations/bezier (±19 regels)               |
| `windows.nix`             | windowrule/layerrule/workspace (±15), silent-start-notifier     |
| `default.nix`             | variabelen, exec-once, monitor-regels (±10)                     |
| `envs.nix`                | env (±8)                                                        |
| `input.nix`               | input/touchpad/gestures                                         |
| `*-monitor(s).nix`        | data voor monitor-regels en scripts                             |
| `wayle.nix`               | `hyprctl dispatch wsbind/moveworkspacetomonitor`, `keyword`     |
| `hypridle.nix`            | `hyprctl dispatch dpms on/off`                                  |

## Goals / Non-Goals

**Goals:**
- Lobos weer op nixpkgs 26.11 met de Hyprland uit die release, zonder pin.
- Hetzelfde gedrag als de hyprlang-config: binds, regels, monitors, uiterlijk, autostart en scripts.
- Een kapotte config wordt al bij `nix build` gevonden, niet pas na het inloggen.
- De migratie is reviewbaar: per bestand, met dezelfde Nix-structuur (data in `let`, generatie eronder).

**Non-Goals:**
- Geen nieuwe functionaliteit of andere toetscombinaties. Opschonen mag alleen als een regel aantoonbaar dood is.
- Niet overstappen op Lua-specifieke features (event-hooks met `hl.on`, dynamische regels) waar Nix-data volstaat.
- Wayle, hyprlock, hypridle-timings en fuzzel/rofi blijven inhoudelijk ongewijzigd.

## Decisions

### D1. Home-manager `configType = "lua"` met `settings` (geen handgeschreven `.lua`-bestand)
Alles blijft Nix-data die HM naar Lua rendert. Dispatchers worden met `mkLuaInline` geschreven, omdat het
functie-aanroepen zijn. Een kleine helper in `home/hyprland/lib.nix` houdt de bind-lijsten leesbaar:

```nix
# lib.nix
{ lib }:
let lua = lib.generators.mkLuaInline; in {
  inherit lua;
  bind = keys: dsp: { _args = [ keys (lua dsp) ]; };
  bindOpts = keys: dsp: opts: { _args = [ keys (lua dsp) opts ]; };
  exec = cmd: "hl.dsp.exec_cmd(${builtins.toJSON cmd})";
}

# bindings.nix
bind = [
  (h.bind "SUPER + Return" (h.exec "uwsm app -- alacritty"))
  (h.bind "SUPER + 3" ''hl.dsp.focus({ workspace = 3 })'')
  (h.bindOpts "XF86AudioRaiseVolume" (h.exec "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+")
    { locked = true; repeating = true; })
];
```

Lussen zoals Super+1…0 maken we in Nix (`map`/`genList`), niet in Lua. Zo blijft de gegenereerde config plat
en goed te diffen.
*Alternatief:* `xdg.configFile."hypr/hyprland.lua".text` met de hand. Dat is flexibel, maar dan verlies je
HM-integratie (plugins, systemd-variabelen, reload bij activatie) en de mogelijkheid om binds uit data te genereren.

### D2. Validatie bij het bouwen: `Hyprland --verify-config`
Een `runCommand`-derivatie roept `Hyprland --verify-config -c <gegenereerde hyprland.lua>` aan. Die wordt
afhankelijkheid van de HM-activatie (via `home.extraBuilds` of als check in `home.activation` vóór
`linkGeneration`). Eerst testen of `--verify-config` in de Nix-sandbox draait (zonder GPU of Wayland-socket).
Lukt dat niet, dan wordt het een `writeShellApplication` `hypr-verify` die je vóór de switch handmatig
draait, plus een check in de tasks.
*Waarom:* de vorige poging eindigde twee keer in een kale of crashende sessie. Een fout moet bij de build
boven komen.

### D3. IPC-aanroepen in scripts: `hyprctl dispatch '<lua>'` en `hyprctl eval '<lua>'`
- `hyprctl dispatch dpms off` → `hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'`. De exacte
  argumentnamen komen uit `LuaBindingsDispatchers.cpp` 0.57.
- `hyprctl keyword monitor "<regel>"` → `hyprctl eval 'hl.monitor({ output = …, mode = …, … })'`. Het
  display-mode-script en wayle bouwen nu hyprlang-monitorstrings. Die strings worden Lua-tabellen. Voor de
  bekende-schermen-lookup (`external-monitors.nix` → JSON) levert jq de velden apart.
- `wsbind`/`moveworkspacetomonitor` → het Lua-equivalent: `hl.workspace_rule({ workspace = …, monitor = … })`
  plus een move-dispatcher.

Een gedeelde helper `hypr-lua` (shell) quote de Lua veilig en geeft een niet-nul exitcode als de uitvoer
niet met `ok` begint. Zo vallen fouten in scripts niet stil weg.

### D4. Monitor-data blijft in Nix en wordt naar twee vormen gerenderd
`laptop-monitor.nix` en `external-monitors.nix` worden attrsets (`{ output; mode; position; scale; }`). Uit
dezelfde data maakt Nix de `monitor`-settings (Lua-tabel) en de JSON voor de scripts. Het script zet
JSON om naar een `hl.monitor({…})`-aanroep. Zo komt de monitor-config uit één bron.

### D5. Pin terugdraaien, gefaseerd uitrollen
1. Migratie op een branch. `nix build` voor lobos en HM groen, met `--verify-config` groen (D2).
2. Statische check: de gegenereerde `hyprland.lua` naast de oude `hyprland.conf` leggen
   (bind-telling, regels, monitors).
3. `nixos-rebuild boot` (niet `switch`) en de HM-switch, dan reboot. `rescue-2605` blijft het vangnet in
   systemd-boot.
4. Na een geslaagde functionele check: `rescue-2605` en de `pkgs-2605`-pin verwijderen.

## Risks / Trade-offs

- **Lua-API nog jong (0.57):** namen kunnen per minor release veranderen. → Beperken door met Nix-helpers
  (D1) te werken, zodat een hernoeming op één plek wordt aangepast. Plus `--verify-config` bij elke build.
- **HM-renderer dekt niet elk patroon:** bijvoorbeeld bind-opties of `match`-tabellen met regex-strings. →
  `mkLuaInline` als uitwijk. De gegenereerde Lua controleren in de build-output.
- **Gedragsverschil dat `--verify-config` niet ziet** (verkeerde dispatcher-argumenten die wel geldig
  zijn, of een gemiste bind). → Een functionele checklist in de tasks, afgeleid van de bestaande specs.
  Het vangnet is `rescue-2605`.
- **Scripts die stil falen** (stdout naar `/dev/null`). → De `hypr-lua`-helper (D3) faalt hard en logt
  naar de journal.
- **Testen vóór de reboot is beperkt:** een geneste 0.57-sessie op de 26.05-generatie heeft dezelfde
  Mesa-mismatch als het probleem zelf. → Vertrouwen op D2 en de statische check. De echte test is na een
  `boot`-switch.

## Migration Plan

Zie D5. Terugdraaien: in systemd-boot `NixOS [rescue-2605]` kiezen. Dan draait lobos weer 26.05 met
Hyprland 0.55, en de HM-generatie van daarvoor (`home-manager generations` → activate) geeft de
hyprlang-config terug.

## Open Questions

- ~~Werkt `Hyprland --verify-config` zonder DRM?~~ **Ja** (getest 2026-12-09, 0.57.2): met alleen `HOME` en een
  schrijfbare `XDG_RUNTIME_DIR` (verder `env -i`) geeft een geldige config `rc=0` / `config ok`; een onbekende
  dispatcher geeft `rc=1` met bestand:regel en Lua-traceback. Zonder `XDG_RUNTIME_DIR` stopt hij meteen. D2 wordt dus
  een build-check (`runCommand` met tijdelijke `HOME`/`XDG_RUNTIME_DIR`).
- Ondersteunt de HM-renderer bind-opties als derde argument direct via `_args`, of is `mkLuaInline` nodig
  voor de hele aanroep?
- Is er een Lua-tegenhanger voor `wsbind`, of wordt dat `hl.workspace_rule` met `persistent`/`monitor`?

## Mapping hyprlang → Lua (0.57.2, geverifieerd met `--verify-config`, 2026-12-09)

| hyprlang                              | Lua                                                         |
| ------------------------------------- | ----------------------------------------------------------- |
| `exec, CMD`                           | `hl.dsp.exec_cmd("CMD")`                                    |
| `togglespecialworkspace, X`           | `hl.dsp.workspace.toggle_special("X")`                      |
| `exit,`                               | `hl.dsp.exit()`                                             |
| `layoutmsg, togglesplit`              | `hl.dsp.layout("togglesplit")`                              |
| `pseudo,`                             | `hl.dsp.window.pseudo()`                                    |
| `togglefloating,`                     | `hl.dsp.window.float({ action = "toggle" })`                |
| `togglegroup,`                        | `hl.dsp.group.toggle()`                                     |
| `changegroupactive, f` / `b`          | `hl.dsp.group.next()` / `hl.dsp.group.prev()`               |
| `fullscreen,` / `fullscreen, 1`       | `hl.dsp.window.fullscreen()` / `({ mode = "maximized" })`   |
| `movefocus, l`                        | `hl.dsp.focus({ direction = "left" })`                      |
| `workspace, N` / `-1` / `e+1`         | `hl.dsp.focus({ workspace = N })` / `"-1"` / `"e+1"`        |
| `movetoworkspace, N`                  | `hl.dsp.window.move({ workspace = N })`                     |
| `movetoworkspacesilent, W,class:C`    | `hl.dsp.window.move({ workspace = W, follow = false, window = "class:C" })` |
| `swapwindow, l`                       | `hl.dsp.window.swap({ direction = "left" })`                |
| `movewindow, mon:+1`                  | `hl.dsp.window.move({ monitor = "+1" })`                    |
| `resizeactive, X Y`                   | `hl.dsp.window.resize({ x = X, y = Y, relative = true })`   |
| `killactive,`                         | `hl.dsp.window.close()`                                     |
| `bindm … movewindow` / `resizewindow` | `hl.dsp.window.drag()` / `hl.dsp.window.resize()`, `{ mouse = true }` |
| `bindel` / `bindl`                    | opties `{ locked = true, repeating = true }` / `{ locked = true }` |
| `dpms on/off`                         | `hl.dsp.dpms({ action = "on" })` / `"off"`                  |
| `moveworkspacetomonitor W M`          | `hl.dsp.workspace.move({ workspace = W, monitor = M })`     |
| `wsbind W M` / `keyword monitor`      | `hl.workspace_rule({ workspace = W, monitor = M })` / `hl.monitor({…})` via `hyprctl eval` |
| `bezier=N,a,b,c,d`                    | `hl.curve("N", { type = "bezier", points = { {a,b}, {c,d} } })` |
| `animation=leaf,on,speed,curve[,st]`  | `hl.animation({ leaf, enabled, speed, bezier, style })`     |
| `windowrule=EFFECT, match:K V`        | `hl.window_rule({ match = { K = V }, EFFECT = … })`         |
| `col.active_border`                   | `general.col.active_border`                                 |
| `exec-once`                           | `hl.on("hyprland.start", function() hl.exec_cmd(…) end)`    |

Strengheid van `--verify-config`: onbekende config-keys, regelvelden, match-properties, dispatcher-argumenten en
ongeldige waarden (bijv. `opacity = "abc"`) geven een fout. **Onbekende bind-opties** (bijv. `lockedd = true`)
worden stil genegeerd. Daarom maken de helpers in `lib.nix` de opties uit een vaste set (`locked`, `repeating`, `mouse`).

## Statische vergelijking (taak 5.2, 2026-12-09)

`reference/hyprland.conf` (hyprlang, 0.55) tegen de gegenereerde `hyprland.lua`:

| Onderdeel            | hyprlang | Lua | Opmerking                                             |
| -------------------- | -------- | --- | ----------------------------------------------------- |
| binds (alle soorten) | 84       | 84  | bind 72 + bindm 2 + bindel 6 + bindl 4 → `hl.bind`    |
| window rules         | 19       | 17  | de 3 nmtui-regels samengevoegd tot één rule           |
| layer rules          | 1        | 1   |                                                       |
| workspace rules      | 10       | 10  |                                                       |
| monitors             | 3        | 3   |                                                       |
| env                  | 8        | 8   |                                                       |
| curves / animaties   | 5 / 14   | 5 / 14 | `workspaces, 0, 0, ease` → `enabled = false`       |
| exec-once            | 6 + HM   | 6 + HM | `hl.on("hyprland.start")`; HM-systemd-hook apart   |

Negatieve tests: een ongeldige dispatcher-waarde laat de HM-build falen (`hyprland-lua-verified`) met
bestand:regel. Een onbekende bind-optie laat de evaluatie falen (assert in `lib.nix`).

## Bevinding na de eerste uitrol (2026-12-09)

Na de switch naar 26.11 stopte de uwsm-sessie ±2 s na het inloggen netjes (`exited with code 0`, geen crash),
op 0.57 én op 0.55 (ook 0.55 laadt `hyprland.lua` als die bestaat). Dezelfde Lua-config zonder uwsm gestart
bleef wel draaien. Oorzaak: de HM-systemd-integratie (`wayland.windowManager.hyprland.systemd.enable`,
default aan) zet in `hl.on("hyprland.start")` een `systemctl --user stop/start hyprland-session.target`, en
dat haalt de uwsm-sessie onderuit. Oplossing: `systemd.enable = false`. uwsm levert de omgeving en
`graphical-session.target`, waar alle sessiediensten aan hangen. Niets gebruikt `hyprland-session.target`.

Les voor de verificatie: `--verify-config` en een geneste test vangen dit niet. Een geneste test is
bovendien gevaarlijk, omdat de start-hooks de systemd-omgeving van de echte sessie overschrijven. Doe dat niet.
