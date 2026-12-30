---
# nixos-960u
title: 'Wazuh SCA-hardening op lobos: CIS Distribution Independent Linux (score 34/100)'
status: todo
type: epic
priority: high
tags:
    - wazuh
    - security
created_at: 2026-12-22T10:54:00Z
updated_at: 2026-12-22T10:54:00Z
---

Wazuh/SWA-scan op lobos (22-12-2026, scan_id 784150831) leverde 177 alerts met rule level 7 (geen 8–11):

- **69 rootcheck rule 510** (verborgen poorten): valse positieven door ontbrekende `CAP_NET_BIND_SERVICE` op `wazuh-syscheckd`; inmiddels gefixt in `nixendpoint-protection/modules/wazuh.nix` en uitgerold. Oude docs blijven in het dagindex staan.
- **108 SCA** (1× rule 19004 summary + 107× rule 19007 failed checks): CIS Distribution Independent Linux Benchmark v2.0.0, score **34/100** (57 passed, 107 failed, 26 invalid).

De 107 failed checks zijn gecategoriseerd in 15 categorieën; per categorie is een child-bean aangemaakt. Per categorie: onderzoek of het een echt actiepunt is of een NixOS-eigenaardigheid/bewuste keuze, en leg het besluit + eventuele wijziging vast.

Aandachtspunten:
- Niet blind blacklisten: USB-opslag, FAT (`/boot` ESP), squashfs (Flatpak) en Wi-Fi zijn nodig op deze workstation.
- `net.ipv4.ip_forward=1` is bewust voor Docker; niet uitzetten.
- Oude rootcheck-alerts (69) zijn historisch en hoeven niet aangepast; index roteert dagelijks.
- Bron: `wazuh-alerts-*` op malandro; dashboard https://malandro.home:5601.
