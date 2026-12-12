# Samsung-airco's via LocalThings (lokaal, zonder SmartThings-API)

Sinds 2026-12-11. Aanleiding: Samsung maakt de SmartThings-cloud-API betaald (Developer Plan,
~$4,99/mnd) en de oude HA-integratie stopt op 2026-12-15. De twee airco's waren het enige wat
via SmartThings in HA liep; ze gaan nu lokaal via [LocalThings](https://github.com/mbillow/localthings)
(OCF/CoAP over DTLS op het LAN). Geen Developer Plan nodig.

## Apparaten

| Airco             | Module              | IP (DHCP-reservering) | MAC                 | Entity-prefix              |
|-------------------|---------------------|-----------------------|---------------------|----------------------------|
| Werkkamer zolder  | `ARTIK051_PRAC_20K` | `192.168.2.120`       | `28:6D:97:DF:15:78` | `airco_werkkamer_zolder_`  |
| Slaapkamer zolder | `ARTIK051_PRAC_20K` | `192.168.2.121`       | `88:57:1D:11:8C:D7` | `airco_slaapkamer_zolder_` |

De werkkamer-airco had bij het koppelen nog `.20` (lease van vóór de reservering); LocalThings
volgt een IP-wissel via DHCP-discovery, maar niet bij elk apparaat. Werkt hij na een wissel niet
meer: IP aanpassen in de LocalThings-entry.

## Waar de airco's gebruikt worden

| Plek | Wat |
|---|---|
| `scripts.yaml` | `airco_werkkamer_advies` (zet `climate.airco_werkkamer_zolder` op koelen + advies-temp) |
| `automations.yaml` | `AircoSlaapkamerZolderOn`, `AircoWerkkamerOn`: Telegram bij `heat`/`cool`. Sinds 2026-12-11 **state-triggers** op de climate-entity; de oude device-triggers wezen naar SmartThings-device-id's |
| Dashboard `toorren` (view 2) | thermostaatkaarten (`auto` i.p.v. `heat_cool`: LocalThings kent geen `heat_cool`), advies-/huidige temp, `sensor.airco_werkkamer_zolder_vermogen` |
| Grafana `airco-werkkamer` | temperaturen + verbruik/kosten uit `sensor.airco_werkkamer_zolder_vermogen`/`_energie` |
| Grafana `temperature-humidity` | `sensor.airco_*_zolder_temperature_measurement` |
| `configuration.yaml` | recorder (`climate.*`, `sensor.*airco*`, 730 dagen) en Prometheus-filter (`sensor.*airco*`, `climate.airco_*`) |

**Eén buitenunit voor beide.** `_vermogen`, `_energie` en `_buitentemperatuur` zijn bij beide
airco's identiek: het is de multi-split-buitenunit. Niet optellen. Grafana gebruikt die van de werkkamer.
Vóór LocalThings mat de meetstekker `outdoorplug` de buitenunit; die is in nov 2026 verplaatst.

Luchtvochtigheid (`sensor.airco_*_luchtvochtigheid`) is `unavailable`: deze modellen hebben geen sensor.

Thermostaatmodi via LocalThings: `off cool dry fan_only auto heat`; fan `auto low medium high turbo`;
preset `none sleep speed nano nanosleep`.

## Valkuilen

- **Gastennetwerk is gescheiden.** De airco's zaten eerst op het gasten-wifi (`172.30.0.0/24`, via de
  ZTE `192.168.2.254`); daar kan malandro niet bij. Ze moeten op het hoofdnetwerk staan.
- **Laat ze in SmartThings geregistreerd.** Verwijder je een airco uit de SmartThings-app, dan reset
  hij zijn wifi. LocalThings heeft de registratie nodig (de module houdt zijn eigen cloudverbinding).
- `ARTIK051` is **2,4 GHz**-only.
- Eén lokale verbinding tegelijk per apparaat.
- Opnieuw toevoegen in SmartThings geeft een nieuw device-id; HA's (oude) SmartThings-integratie
  maakt dan dubbele entities aan (`climate.werkkamer_airco_werkkamer_zolder`). Verdwijnen met het
  verwijderen van die integratie.

## Installatie (niet declaratief)

HA draait in Docker op malandro (`docker-homeassistant.service`, `/var/lib/homeassistant` → `/config`).
HACS staat er niet op; LocalThings is handmatig geïnstalleerd:

- `/var/lib/homeassistant/custom_components/localthings` — v0.41.0 (release-tarball van GitHub).
- Updaten: nieuwe release uitpakken over die map (eerst `manifest.json`-`requirements` bekijken),
  dan `sudo systemctl restart docker-homeassistant.service`.
- Bij de start installeert HA `smartthings-local` en `cbor2` van PyPI.

## Entity-id's hernoemen

HA maakt bij het toevoegen `samsung_airconditioner_artik051_prac_20k_*` aan, en bij het hernoemen van
het apparaat `<ruimte>_<naam>_*`. Teruggezet via stop → `core.entity_registry` bewerken → start
(back-ups: `core.entity_registry.bak-claude-localthings*`). Uitzondering: de temperatuursensor
heet `_temperature_measurement` (de oude SmartThings-naam), zodat het dashboard niet hoefde te wijzigen.

Back-up van vóór de migratie: `/config/.storage/*.bak-claude-smartthings-20261211-200649`.
