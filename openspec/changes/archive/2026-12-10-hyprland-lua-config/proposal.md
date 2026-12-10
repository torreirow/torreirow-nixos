# Proposal

## Why

Hyprland 0.57 (nixpkgs 26.11) leest alleen nog een Lua-config (`~/.config/hypr/hyprland.lua`). Het oude
hyprlang-formaat (`hyprland.conf`) wordt genegeerd. Onze home-manager-config staat op
`configType = "hyprlang"`, dus na de upgrade van 2026-12-09 startte lobos met de automatisch aangemaakte
standaardconfig: geen keybinds, layout, vensterregels of autostart. Hyprland op 0.55 houden kan niet: 0.55 is
gebouwd tegen Mesa uit 26.05 en crasht op een 26.11-systeem (`CBackend::create() failed!`). Daardoor draait
lobos nu op de reddingsgeneratie `rescue-2605` (= generatie 992, nixpkgs 26.05) en kan lobos niet geswitcht
worden tot de config in Lua staat.

## What Changes

- **BREAKING (intern)**: `wayland.windowManager.hyprland.configType` gaat van `"hyprlang"` naar `"lua"`.
  Home-manager schrijft dan `hyprland.lua` in plaats van `hyprland.conf`.
- Alle Hyprland-instellingen in `home/hyprland/` gaan naar de Lua-vorm die home-manager 26.11 verwacht
  (`settings.<naam>` → `hl.<naam>(…)`, `_args`, `_var`, `mkLuaInline`). Het gaat om `default.nix`
  (variabelen, exec-once), `bindings.nix` (±85 binds: bind/bindm/bindl/bindel), `windows.nix`
  (windowrule/layerrule/workspace), `looknfeel.nix` (general/decoration/animations/bezier), `envs.nix`,
  `input.nix` en de monitor-bestanden.
- Alle `hyprctl dispatch …`/`keyword …`-aanroepen in scripts en binds (19 stuks, onder meer in
  `wayle.nix`, `hypridle.nix` en `bindings.nix`) gaan naar Lua-syntax: in 0.57 is `hyprctl dispatch X`
  een afkorting voor `hl.dispatch(X)`.
- De tijdelijke pin uit de herstelpoging verdwijnt: `programs.hyprland.package`/`portalPackage` uit
  `pkgs-2605` en `package = null` in HM. Hyprland en de portal komen weer uit nixpkgs 26.11.
- Na een geslaagde switch kunnen het reddingsprofiel `rescue-2605` en de oude bootentry weg.
- Het gedrag blijft hetzelfde: dezelfde toetscombinaties, vensterregels, workspaces, monitors,
  uiterlijk en autostart als op 0.55.

## Capabilities

### New Capabilities
- `hyprland-config`: Hyprland op lobos draait met de nixpkgs-versie van het systeem en een declaratief
  gegenereerde config in het formaat dat die versie leest. Hij valt nooit terug op een automatisch
  aangemaakte standaardconfig, en scripts sturen Hyprland aan in de syntax die de draaiende versie begrijpt.

### Modified Capabilities
- (geen) Bestaande gedragsspecs (`hyprland-keybindings`, `workspace-monitor-binding`,
  `display-mode-menu`, `app-workspace-assignment`, `cliphist-fuzzel-picker`, `lockscreen-unlock`) blijven
  inhoudelijk gelijk. Ze dienen als checklist bij de verificatie.

## Impact

- **Code**: `home/hyprland/{default,bindings,windows,looknfeel,envs,input,external-monitors,laptop-monitor,wayle,hypridle}.nix`
  en eventuele andere scripts met `hyprctl dispatch`. Daarnaast `hosts/lobos/hyprland.nix` (pin weg).
- **Pakketten**: Hyprland 0.57.2 en xdg-desktop-portal-hyprland uit 26.11 (geen extra afhankelijkheden).
- **Risico**: een lobos-switch is pas mogelijk als de Lua-config compleet en getest is. Vangnet:
  `rescue-2605` in systemd-boot, en `hyprctl configerrors` en een test in een geneste of tweede sessie vóór
  de switch.
- **Andere hosts**: geen. Mpenzi draait Plasma, malandro en farol hebben geen desktop.
- **Afhankelijkheid**: de openstaande change `lobos-login-greeter` (stap 3, ReGreet) wacht tot lobos weer
  op 26.11 kan switchen.
- **Docs**: `docs/` krijgt een notitie over de Lua-config en de `hyprctl`-syntax. Ook `docs/hyprlock-fingerprint.md`
  en de CLAUDE.md-index worden bijgewerkt waar nodig.
