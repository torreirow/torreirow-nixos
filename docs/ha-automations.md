# Home Assistant automations (aircraft / geurhal / afzuiging)

HA-runtime-automations die buiten deze repo leven (/var/lib/homeassistant). Gedeelde lessen: timer 'restore: true' en de .storage stop-edit-start-werkwijze.

> Verplaatst uit CLAUDE.md (Huidige Status) om de sessie-context slank te houden.

## Buitenverlichting en kerstverlichting (2026-11-20)

**Keten (alle tijden lokaal, `automations.yaml`):**

| Automation | Id | Trigger | Actie |
|---|---|---|---|
| Verlichting Huis voorkant aan | `1697297312893` | sunset +20 min | `light.voordeur_lamp` aan 40%, **alleen als `adventkerst` = off** |
| Verlichting Huis voorkant uit | `1697473891258` | sunrise −20 min | voordeurlamp uit |
| Verlichting Huis voorkant - Dim | `1730668369287` | 23:55 | advent aan → outdoorplug + bloembakkeukenplug uit; daarna voordeurlamp naar 5% |
| Kerstverlichting voorkamt | `1764536451753` | sunset +20 min | **advent aan** → `switch.outdoorplug` + `switch.bloembakkeukenplug` aan |

- Schakelaar: `/adventkerst` (Telegram/Signal via `script.command_router`) of de dashboard-toggle toggelt `input_boolean.adventkerst`.
- Achterdeur: `1725992199701` (deur open 08:00-18:00 ma-vr → werkkamerlamp knipperen + Telegram) en `2024112801` (21:45-zonsopkomst → `light.eetkamerlamp3` 10 min aan).

**Bug gefixt (2026-11-20):** "Kerstverlichting voorkamt" stuurde twee `device_id`'s aan
(`7951660e…`, `f568b7e2…`) die sinds de ZHA→Zigbee2MQTT-migratie niet meer in de device-registry
staan. Log: `Referenced devices … are missing or not currently available`. `7951660e…` was dezelfde
fysieke plug (IEEE `a4:c1:38:c2:c1:e0:e5:08`) als `switch.outdoorplug`. Vervangen door `entity_id`'s,
zodat een stekkerwissel/migratie de automation niet meer breekt.

Ook opgeruimd: de 06:00-trigger (zette de kerstpluggen onbedoeld de hele dag aan) en de 01:00-trigger
op de dim-automation zijn verwijderd. Backup: `automations.yaml.bak-claude-20261120-185219`.

## Aircraft-monitor uitzetten via /aircraft Telegram-commando

### Sessie 2026-08-26 - Aircraft-monitor tijdelijk uitzetten via /aircraft Telegram-commando - OPGELOST

**Wens:** De Aircraft-Monitor-melding tijdelijk kunnen uitzetten. `/aircraft 120` → zet een timer op
120 min en een helper aan; `/aircraft` zonder waarde → start de timer met zijn default-duur; als de
timer afloopt gaat de helper weer uit. De Signal-melding wordt onderdrukt zolang de helper aan staat.

**Opgezet (puur HA-runtime-config, leeft in `/var/lib/homeassistant`, niet in deze nixos-repo):**
- **Helper** `input_boolean.disable_aircraft_monitor` (naam "Aircraft monitor uit") — UI-helper in `.storage/input_boolean`.
- **Timer** `timer.aircraft_monitor` (naam "AircraftMonitorTimer", icon `mdi:airplane-off`, default
  duur **2:00:00**, **`restore: true`**) — UI-helper in `.storage/timer`. `restore: true` is hier
  cruciaal: met `false` springt de timer bij HA-herstart stil naar idle → `timer.finished` vuurt
  nooit → helper blijft eeuwig aan → monitor blijft eeuwig uit (zelfde les als afzuiging/geurhal).
- **Telegram Commando Handler** (`automations.yaml`, id `202411192011005`): drie nieuwe `choose`-branches
  (alle `command == '/aircraft'`, **volgorde-afhankelijk** — `choose` pakt de eerste match):
  - **`/aircraft status`** (args[0] == 'status', staat als eerste branch) → `telegram_bot.send_message` met een
    Jinja-template (`>-` folded scalar). Begint met de **meldingsstatus op basis van de helper**
    (`input_boolean.disable_aircraft_monitor` aan → "Meldingen: ONDERDRUKT", uit → "ACTIEF") — dat is
    de daadwerkelijke suppress-schakelaar — gevolgd door de timerstand: active → eindtijd + resterend,
    paused → resterend, idle → "Geen timer loopt" + default-duur. Moet vóór de min-branch staan,
    anders crasht `'status' | int`.
  - args aanwezig → `timer.start` met `duration: '{{ trigger.event.data.args[0] | int * 60 }}'` (min→sec),
    helper aan, bevestiging via `telegram_bot.send_message`.
  - args leeg → `timer.start` zonder `duration` (gebruikt HA-native de default-duur van de helper =
    "de huidige waarde"), helper aan, bevestiging met `state_attr('timer.aircraft_monitor','duration')`.
  - `/aircraft [min|status]` ook toegevoegd aan de `/start`-hulptekst (toont ACTIEF/UIT).
- **Nieuwe automation** `1756072000002` "Aircraft monitor weer aan": trigger `timer.finished` op
  `timer.aircraft_monitor` → `input_boolean.turn_off`.
- **Bestaande** automation `1756072000001` "Vliegtuig nadert - Signal melding": extra conditie
  `state input_boolean.disable_aircraft_monitor == 'off'` (integratie blijft pollen, alleen de melding stopt).

**Belangrijke les — entity_id vs helper-`id`/`name`:**
UI-helpers in `.storage` krijgen hun **entity_id afgeleid van de `name`** (niet van het `id`-veld)
zodra HA ze de eerste keer registreert. Mijn `id: aircraft_monitor` + `name: AircraftMonitorTimer`
leverde dus eerst `timer.aircraftmonitortimer` op (en `input_boolean.aircraft_monitor_uit`), terwijl
de automations `timer.aircraft_monitor` / `input_boolean.disable_aircraft_monitor` verwachtten.
Fix: in `.storage/core.entity_registry` het `entity_id`-veld van beide registry-entries (gematcht op
`platform` + `unique_id`, waarbij `unique_id` = het helper-`id`) hernoemd naar de nette id's — precies
wat een UI-rename doet. Friendly names bleven behouden. Achtergebleven `restore_state`-sleutels van de
oude entity_id's zijn onschadelijke orphans; HA ruimt die vanzelf op.

**Werkwijze `.storage` veilig bewerken:** HA **stoppen** (`sudo systemctl stop docker-homeassistant.service`),
`.storage`-JSON bewerken, HA **starten** — anders overschrijft HA je edits bij afsluiten met zijn
geheugenkopie. `automations.yaml` mag altijd bewerkt worden (reload/herstart pikt het op).

**Backups:** `automations.yaml.bak-claude-20260826-135319`,
`.storage/timer.bak-claude-20260826-135319`, `.storage/input_boolean.bak-claude-20260826-135319`,
`.storage/core.entity_registry.bak-claude-20260826-144629`.

**Geverifieerd na herstart:** `timer.aircraft_monitor` = idle/2:00:00/restore, `input_boolean.disable_aircraft_monitor`
= off, alle drie automations `on`, geen configfouten (`hass --script check_config` schoon op de wijzigingen).

**Status:** ✅ Live. Let op: de Signal-melding gaat naar `notify.signal_maria`; de commando-bevestiging
naar `telegram_bot.send_message` (Telegram).

## Geurhal (WC) ir_detector-automation + timer restore

### Sessie 2026-08-24 - Geurhal (WC) ir_detector-automation + timer restore - OPGELOST

**Vraag:** Bestaat er een automation die de geurhal aanzet als de "ir_detector" afgaat?

**Antwoord: ja, de keten bestaat al.** De "ir_detector" is het **WCsensor** PIR-bewegingssensor
(model "Motion sensor"; de `sensor.pir_voltage` / `sensor.pir_linkquality` entities horen bij dat
device). Geen entity heet letterlijk `ir_detector`.

**HA-opzet geurhal (WC):**
- PIR/trigger: **WCsensor** → `binary_sensor.wcsensor_occupancy` (type `occupied`)
- Plug: **Tuya Smart Plug** `switch.geurhalwc` (tot 2026-11-09 `switch.kerstoom3hoek_stopcontact_1`; naam "Geurhalwc", device `bfbc2e57cddcfdd03dvncw`, area hal)
- Timer: `timer.geurhaltimer` (UI-helper in `.storage/timer`, duur 1u)
- Automations in `/var/lib/homeassistant/automations.yaml`:
  - `1732536224233` "WC geur aan" → occupancy on → plug aan + `timer.geurhaltimer` start
  - `1732536276607` "WC geur uit" → `timer.finished` → plug uit

**Wijziging doorgevoerd:** `timer.geurhaltimer` → `restore: false` → **`restore: true`** in
`.storage/timer` (zelfde les als bij `timer.afzuiging`: met `false` sprong de timer bij HA-herstart
stil naar idle zonder de geurhal uit te zetten). HA (container `docker-homeassistant.service`)
herstart → waarde ingelezen en na herstart geverifieerd bewaard gebleven.
Backup: `.storage/timer.bak-claude-20260824-163206`.

**Let op:** de plug is een Tuya-apparaat. Per sessie 2026-08-23 was de Tuya-integratie kapot sinds
17 aug; user gaf aan dat Tuya het weer zou doen. Als de geurhal niet reageert terwijl de automation
wél vuurt → check eerst de Tuya-koppeling (zelfde oorzaak als bij de afzuiging).

**Status:** ✅ `restore: true` live; automation-keten compleet mits Tuya werkt.

## Afzuiging gaat wel aan maar niet uit

### Sessie 2026-08-23 - Afzuiging gaat wel aan maar niet uit - DEELS OPGELOST

**Probleem:** Centrale afzuiging ging wel aan maar niet meer automatisch uit. Knop (RODRET) deed het slecht.

**Installatie:** mechanische ventilatiebox **Itho Daalderop CVE-S Optima Inside** (art. 03-00421,
geïnstalleerd 2021-05-12; serienummer op de typeplaat) op zolder, aan de buitenmuur boven de
trap naast de cv-ketel, met kanalen naar
de badkamer (1e verdieping) en de WC. De box staat op een Tuya-stekker en kent in HA alleen aan/uit
(geen standenschakelaar of RFT-koppeling).

**HA-opzet afzuiging:**
- Stekker: **LSC Smart Power Plug** (Tuya) `switch.afzuiging_socket_1` (device `bfb84198cfdccbb47akpf2`,
  in Tuya `afzuiging-plug`). Sinds 2026-11-02; daarvoor was dit de `hassio-plug`. De vorige
  afzuigingsstekker (`bf4193cbb9e7c8307efsqq`) is nu `Boaz-plug` → `switch.boaz_plug_socket_1`, en
  de nieuwe `Malandro-plug` (`bf7498f3de86951460maab`) → `switch.malandro_plug_socket_1`. De
  entity-ID's zijn mee-hernoemd, dus automations, `binary_sensor.afzuiging_status` en het
  dashboard hoefden niet aangepast te worden. Wissel je weer een stekker: hernoem de entity-ID's
  (HA-UI of websocket `config/entity_registry/update`), niet de YAML.
- **Valkuil (2026-11-02):** een *device-actie* (`type: turn_on` + `device_id`) volgt het apparaat,
  niet de entity-ID. Na de stekkerwissel zette "Centrale afzuiging aan" daardoor de Boaz-plug aan.
  Gebruik in automations altijd `action: switch.turn_on` met `entity_id`.
  Ook een `target` met `device_id` náást `entity_id` volgt het apparaat: "Bloembak geur on" had
  `device_id: f031e0f8…` (de oude afzuigingsstekker, nu Boaz-plug) naast
  `switch.geur_bovenverdieping` en zette zo bij elke bloembak-trigger de Boaz-plug aan. Op
  2026-11-09 weggehaald; zoek na een stekkerwissel `automations.yaml` op het device-id van de oude
  stekker. De Boaz-plug staat sindsdien op opstartgedrag `last` (`select.boaz_plug_opstartgedrag`).
- **Timer liep nooit af (2026-11-02):** de state-trigger `to: 'on'` vuurde ook bij `unavailable → on`
  (Tuya-cloud kwam terug, een paar keer per uur), waardoor `timer.start` de timer steeds op 1 uur
  zette. Eerst opgelost met `not_from: [unavailable, unknown]`; later dezelfde avond is de timer
  helemaal geschrapt (zie hieronder).
- Knop: **IKEA RODRET** `afzuigingknop` via zigbee2mqtt (`0x5cc7c1fffe405825`)
- Automations in `/var/lib/homeassistant/automations.yaml` (sinds 2026-11-02, zonder timer):
  - `2026110201` "Afzuiging dagschema (07-23)" → 07:00 stekker aan, 23:00 uit. Overdag aan zodat
    de vocht/CO2-sensor in de box (auto-stand via de RFT-afstandsbediening) kan regelen; 's nachts
    uit omdat het motorgeluid van de box doordringt in de twee slaapkamers op zolder.
  - `1771177871263` "Centrale afzuiging aan" → RODRET-on → stekker aan
  - `1771177871264` "Centrale afzuiging uit (knop)" → RODRET-off → stekker uit
  - De oude 1-uurs-timer (`2024112501` op `timer.finished`) is verwijderd; de helper
    `timer.afzuiging` bestaat nog maar wordt niet meer gebruikt.
- Stroom: ±3 W in de stand die hij nu heeft (gemeten met de stekker), dus 24/7 aan kost ±€8/jaar.
  Het uitzetten is er voor het geluid, niet voor de kosten.
- Let op: entity-slugs misleidend — `automation.centrale_afzuiging_uit_2/_3/_4` zijn NIET allemaal afzuiging (uit_2 = de "aan"; uit_3/_4 = Geurzolder/Geurwerkkamer, oude slugs).

**Hoofdoorzaak (nog handmatig op te lossen):**
**Tuya-integratie kapot sinds 17 aug** — log toont `tuya_sharing ApiRequestException: sign invalid` en `API_QPS_LIMIT_OR_DEGRADE`. HA kan de Tuya-stekker niet meer betrouwbaar uitzetten of uitlezen (`binary_sensor.afzuiging_status` stond vast op `off` sinds 17 aug). Automations vuren correct, maar de `switch.turn_off` naar de Tuya-cloud mislukt → afzuiging blijft aan.

**Handmatig te doen (kan niet vanuit CLI):**
1. HA-UI → Instellingen → Apparaten & Diensten → **Tuya** → herconfigureren / opnieuw inloggen (tokens verlopen).
2. **Dubbele Tuya-entry** opruimen (`tuya` + `tuya@toorren.net` — hou die met apparaten).
3. RODRET-batterij vervangen (CR2032; stond op 10% / 1100 mV).

**Config-verbeteringen (doorgevoerd + getest via HA-restart):**
- Nieuwe automation `1771177871264` "Centrale afzuiging uit (knop)": OFF-knop → stekker uit + `timer.cancel`. (OFF-trigger weggehaald uit de "aan"-automation, die zette de afzuiging juist aan.)
- `timer.afzuiging` → `restore: true` in `.storage/timer` (voorheen `false`: bij HA-herstart sprong de timer stil naar idle zonder de afzuiging uit te zetten).
- Backups: `automations.yaml.bak-claude-20260823-212801`, `.storage/timer.bak-claude-20260823-212801`.

**Status:** ⏳ Config-verbeteringen live; hele keten werkt pas weer als Tuya opnieuw is gekoppeld.

## Telegram-meldingen: `notify.wouter` → `telegram_bot.send_message` (2026-11-09)

Met HA 2026.11.1 start de oude YAML-notify `platform: telegram` (`notify.wouter`) niet meer
("Failed to initialize notification service telegram"); HA waarschuwde sinds 2025.11 met
`migrate_notify`. Alle 17 aanroepen (16 in `automations.yaml`, 1 in `scripts.yaml`, waaronder de
`reply` van de Telegram Commando Handler) zijn vervangen door `telegram_bot.send_message`. Die
neemt dezelfde `message`/`title` aan en stuurt zonder `chat_id` naar de eerste toegestane chat
(1522117) van de `telegram_bot`-config-entry. Het `platform: telegram`-blok is uit
`configuration.yaml` weg.

- Backups: `automations.yaml.pre-telegram`, `scripts.yaml.pre-telegram`, `configuration.yaml.pre-telegram`.
- Getest: `telegram_bot.send_message` en `script.send_message_to_phone` via de API, `check_config`
  zonder nieuwe fouten.
- De lege `data: {}`-aanroep in de woon-werk-melding is daarna opgelost (zie hieronder).

## Woon-werk-melding "Waze WTO Commute" (2026-11-09)

Id `1756821093824`. Deed sinds minstens 5 nov niets: de eerste actie was een melding met
`data: {}` ("required key not provided at 'message'"), wat de hele automation stopte. Daarnaast las
hij `sensor.commute_wto_to_office_office`, die niet meer bestaat. Herschreven met trigger-id's,
ma/wo/do:

| Tijd  | Id      | Actie                                                                |
|-------|---------|----------------------------------------------------------------------|
| 06:45 | `heen`  | Telegram "Reistijd naar kantoor" uit `sensor.wtoho` (thuis → kantoor) |
| 16:00 | `terug` | `script.send_message_to_phone` "wouter komt naar huis" (`sensor.wtooh`) |

Het togglen van de Werkkamer Lamp is op verzoek vervallen. Backup: `automations.yaml.pre-commute`.

## Aankomst met de auto: zone, knipperen, wifi-detectie (2026-11-09)

**Oorzaak "gaat niet altijd af":** naast `zone.home` (Toorrenaer, 100 m) bestond een UI-zone
`zone.thuis` ("Thuis", 7,8 m) op bijna hetzelfde punt. HA kiest de kleinste zone, dus viel de
gps-fix binnen 8 m dan werd `device_tracker.a059` → `Thuis` i.p.v. `home`, en faalde
`condition: state … home`. Bewaarde traces van 31 okt 17:41 en 2 nov 11:03 lieten precies dat zien.
`zone.thuis` is verwijderd (websocket `zone/delete`); werd nergens gebruikt. Na een
`request_location_update` staat de tracker op `home`.

**"Auto Gearriveerd – Aanrechtlamp Aan"** (id `1746825600000`), trigger
`binary_sensor.a059_android_auto` on → off, conditie `device_tracker.a059` = `home`:

- altijd: Signal naar Maria "Wouter thuis aangekomen met de auto." (voorheen alleen in het donker);
- aanrechtlamp brandt al → 3× knipperen (uit/aan, `transition: 0`, 0,6 s pauze), helderheid blijft;
- anders, zon onder → aanrechtlamp + voorzolderlamp aan.

De dubbele automation **"wouterauto"** (id `1778166889978`, zelfde Signal-bericht) is verwijderd.

**"Wifi = thuis detectie"** (id `1774388940379`) staat uit: `sensor.a059_wi_fi_connection` is
sinds 2026-04-28 uitgeschakeld (companion-app), dus hij vuurde al maanden niet. Hij zette alleen
`input_boolean.wto_home`, dat nergens als conditie dient (nog wel via `/wto` en 22:00-uit).

**Geschiedenis van de telefoon:** de recorder bewaart `device_tracker.a059`, de geocoded location en
wifi niet (include-filter), dus "waar was ik / welk netwerk" is achteraf niet na te gaan.

Backups: `automations.yaml.pre-thuiszone`, `automations.yaml.pre-knipper`, `.storage/zone.pre-thuiszone`.

## Opruimronde automations (2026-11-09)

Van 65 automations waren er 19 dood. Verwijderd (via `DELETE /api/config/automation/config/<id>`):

- **Knop bestaat niet meer** (oude TRADFRI-remote `0xbc026efffec80bec`, Hue-dimmer
  `0x5cc7c1fffe87f1c2`): eetkamer_normal, aanrechtlamp_normaal, aanrechtlamp_dimmed, Bedtijd Knop.
- **Apparaat helemaal weg:** Ventilator Knop Aan, Voorzolderactie, eetkamer_full_on, eetkamer_dimmed,
  eetkamerlamp toggle dim / restore, Voorzolder_schakelaar_aan, voorzolder_schakelaar_off, Geur random 30.
- **Oude entity-namen:** wouterlampaan (`light.eetkamerlamp_eetkamerlamp`), Randomised geur zolder
  (`switch.geur_werkkamer_schakelaar`).
- **Lang uit of overbodig:** Aanrecht aan bij online, Restart HA daily, Wifi = thuis detectie,
  Schedule cert renewal (cert-sensor bestaat niet meer; certificaten via nginx/ACME).

Hun functie zit nu in de RODRET-knoppen (AllesUit, Werkkamerlamp knop aan, zolderlampen tijdelijk aan).
**Randomised Light at Night** is gerepareerd: `target_light` `light.eetkamer_lamp` → `light.eetkamerlamp`.
Daarnaast 5 verweesde registry-entries (`unavailable`, zonder config, uit 2024) weg via websocket
`config/entity_registry/remove`. Let op: "Achterdeur ingang" heet als entity `automation.buienalarm`.

Resultaat: 47 automations, alle `on`. Ook de oude mobile_app-koppeling "Phone WTO" (Samsung SM-A526B)
is verwijderd. Recorder bewaart nu `device_tracker.a059` en `sensor.a059_geocoded_location` (1 jaar).

Backups: `automations.yaml.pre-opruimen`, `.storage/core.entity_registry.pre-opruimen`,
`configuration.yaml.pre-locatie`.

## Entity-namen Tuya en de Boaz-plug die vanzelf aanging (2026-11-09)

Hernoemd (websocket `config/entity_registry/update`, verwijzingen in `automations.yaml` en dashboard
`dashboard-toorren` mee):

| Oud                                  | Nieuw                                  |
|--------------------------------------|----------------------------------------|
| `light.boaz_plafond`                 | `light.werkkamer_plafond`              |
| `switch.boaz_plafond_niet_storen`    | `switch.werkkamer_plafond_niet_storen` |
| `switch.kerstoom3hoek_stopcontact_1` | `switch.geurhalwc`                     |

**Boaz-plug ging vanzelf aan:** "Bloembak geur on" (id `1773868989481`) had als target naast
`switch.geur_bovenverdieping` ook `device_id: f031e0f8…` = het device **Boaz-plug**. Een device-target
zet alle switches van dat apparaat aan, dus elke keer dat de bloembakkeukenplug aanging, ging de
Boaz-plug mee (o.a. 9 nov 23:15). De `device_id` is weg; "Geur bloembak uit" had dit probleem niet.

Backups: `automations.yaml.pre-hernoem`, `automations.yaml.pre-boazplug`,
`.storage/core.entity_registry.pre-hernoem`, `.storage/lovelace.dashboard_toorren.pre-hernoem`.

## Thermostaat-Boaz (2026-12-19)

`climate.thermostaat_boaz` (Zigbee2MQTT TRV, `0xa4c138d82cb8358e`). Twee automations in
`/var/lib/homeassistant/automations.yaml`:

- **`2026121901` "Thermostaat-Boaz naar 10 °C om 21:30"** — dagelijks 21:30 → `climate.set_temperature`
  naar 10 °C.
- **`2026121902` "Thermostaat-Boaz verwarmt - Signal melding"** — `hvac_action` idle → heating →
  `notify.signal_maria` met kamertemperatuur en doeltemperatuur.

Backup: `automations.yaml.bak-claude-boazthermostaat-20261219-114845`. Na reload staan beide
automations `on`.
