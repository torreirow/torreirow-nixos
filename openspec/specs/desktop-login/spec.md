# desktop-login Specification

## Purpose

Legt vast hoe een gebruiker op lobos inlogt: via welk scherm, met welke authenticatie, dat de
gnome-keyring daarbij opengaat, en welke desktopsessie (met XDG-autostart) er start.

## Requirements

### Requirement: Grafisch inlogscherm
Lobos SHALL na het opstarten (na de LUKS-ontgrendeling) een grafisch inlogscherm tonen waarin de gebruiker
een account en een sessie kan kiezen en zijn wachtwoord kan invoeren. Als het grafische scherm niet start,
SHALL inloggen via een tekstconsole (TTY) mogelijk blijven.

#### Scenario: Normale start
- **WHEN** lobos opstart en de schijf ontgrendeld is
- **THEN** verschijnt een grafisch inlogscherm met de laatst gebruikte gebruiker en sessie voorgeselecteerd

#### Scenario: Grafische greeter faalt
- **WHEN** het grafische inlogscherm niet start
- **THEN** kan de gebruiker op een andere TTY (bijv. Ctrl+Alt+F2) met gebruikersnaam en wachtwoord inloggen

### Requirement: Inloggen alleen met wachtwoord
Het inlogscherm SHALL authenticeren met het wachtwoord van de gebruiker. Het SHALL NOT om een
vingerafdruk vragen of op de vingerafdruksensor wachten voordat het wachtwoord geaccepteerd wordt.

#### Scenario: Wachtwoord direct typen
- **WHEN** het inlogscherm verschijnt en de gebruiker meteen het juiste wachtwoord invoert
- **THEN** wordt de sessie gestart zonder wachttijd voor een vingerafdruk

#### Scenario: Vinger op de sensor bij inloggen
- **WHEN** de gebruiker bij het inlogscherm een geregistreerde vinger op de sensor legt
- **THEN** wordt hij daarmee niet ingelogd, en blijft het wachtwoord de manier om in te loggen

### Requirement: Keyring opent bij inloggen
Na een geslaagde login SHALL de login-keyring van de gebruiker ontgrendeld zijn zonder extra prompt,
mits het keyring-wachtwoord gelijk is aan het loginwachtwoord.

#### Scenario: Apps vragen secrets na inloggen
- **WHEN** de gebruiker met zijn wachtwoord inlogt en apps (Nextcloud, Signal, NetworkManager) secrets opvragen
- **THEN** verschijnt er geen "Unlock keyring"-prompt

### Requirement: Alleen Hyprland via uwsm als Hyprland-sessie
Het inlogscherm SHALL geen Hyprland-sessie aanbieden die buiten uwsm om start. De aangeboden
Hyprland-sessie SHALL via uwsm starten, zodat de sessie-targets van uwsm, inclusief XDG-autostart,
actief worden.

#### Scenario: Sessielijst bekijken
- **WHEN** de gebruiker de sessiekeuze in het inlogscherm opent
- **THEN** staat er precies één Hyprland-sessie in, en die start via uwsm

#### Scenario: Autostart-applets na inloggen
- **WHEN** de gebruiker inlogt in de Hyprland-sessie
- **THEN** wordt `xdg-desktop-autostart.target` bereikt en verschijnen de netwerk- en bluetooth-applets
  zonder handmatig ingrijpen in de systray

#### Scenario: Onthouden sessie na update
- **WHEN** nixpkgs of Hyprland bijgewerkt is en de gebruiker de voorgeselecteerde sessie accepteert
- **THEN** start Hyprland via uwsm, en niet via een sessie zonder uwsm
