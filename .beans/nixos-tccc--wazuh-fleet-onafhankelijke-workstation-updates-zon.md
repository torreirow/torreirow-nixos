---
# nixos-tccc
title: 'Wazuh-fleet: onafhankelijke workstation-updates zonder FIM/SCA/VD-meldingsruis'
status: todo
type: epic
priority: high
tags:
    - wazuh
    - security
    - fleet
    - on-hold
created_at: 2026-12-24T14:48:55Z
updated_at: 2026-12-24T16:40:21Z
---

**Aanleiding**
Lobos draait Wazuh/SCA nu als enige; er komen 3 workstations bij van andere gebruikers. Iedereen moet zelf kunnen bepalen wanneer hij/zij `nixos-rebuild switch` draait — geen centraal updatevenster en geen verplichte bundeling. Elke rebuild kan een verwachte piek geven:
- **FIM**: rule 550 op gewijzigde `/etc`-bestanden (205 alerts na één rebuild).
- **SCA**: rule 19003/19004 (samenvatting) en 19010 (statuswijzigingen per check).
- **Vulnerability detector**: rule 235xx, inclusief 23502 "solved" en oude versies in de Nix-closure (1469 findings, o.a. 864× ffmpeg en 58× glibc).

**Randvoorwaarden**
- Gebruikers mogen zelfstandig en op eigen moment updaten; niet bundelen of forceren in één venster.
- Geen meldingen wereldwijd onderdrukken; echte security-events (nieuwe critical/high, auditd/auth) blijven direct zichtbaar.
- Werkt voor nu 4 en later meer workstations; elke host heeft eigen agent-ID, labels (role/location/owner) en eigen scan-/updatecyclus.
- Geen gedeelde stille modus tussen hosts.
- Wazuh-agentversie loopt niet vooruit op de centrale manager: gedeelde agentpin of manager eerst bijwerken; anders kan een zelfstandige flake-update de agent onbruikbaar maken.

**Uit te voeren stappen**
- [x] **1. FIM** — `syscheckDirs` versmallen van `/etc` naar kritieke persistente bestanden; door NixOS gegenereerde `/etc`-symlinks/rebuildwijzigingen uitsluiten of na activatie als verwacht behandelen. Houd `/boot`, SSH/PAM/sudo/audit en secrets in scope.
- [ ] **2. SCA/VD** — meldingsniveau en duplicatie per agent tunen: low/medium, "solved" (23502), statuswijzigingen (19010) en oude closure-pakketten naar dashboard/digest; direct alert alleen bij nieuwe critical/high of regressie t.o.v. de vorige scan. Dedupe per host + CVE/package. SCA per host op eigen cadans/trigger, niet globaal.
- [x] **4. Vooraf-check** — lokale precheck (`vulnix`/closure-diff na `nixos-rebuild build`) die vóór activatie nieuwe critical/high toont; adviserend of blokkerend nog te bepalen. Werkt per host, onafhankelijk van andere hosts.

**Ontwerpuitgangspunt: scheid state/inventaris van alerts**
Niet proberen ieder update-moment te bundelen of te voorspellen. Elke host houdt eigen FIM/SCA/VD-state; het dashboard toont die per host. Verandering (rebuild, scanstatus, "solved", oude closure) is state/digest; alleen nieuw risico of onverwachte afwijking is een directe alert. Een lokaal update-event/generatie-hash na NixOS-activatie kan context toevoegen aan de change-rapportage, maar is géén stille tijdvenster: nieuwe critical/high blijven altijd direct alert. Dit is nog een ontwerpuitgangspunt, geen bestaand gedrag.

**Voortgang 2026-12-24**
- **1. FIM** geïmplementeerd in `nixendpoint-protection/modules/wazuh.nix`: standaard `syscheckDirectories` nu `/boot,/etc/ssh,/etc/pam.d,/etc/sudoers,/etc/audit`; nieuwe optie `agent.syscheckIgnore`; gegenereerde lobos-`ossec.conf` gecontroleerd en lobos-toplevel gebouwd.
- **2. SCA/VD** deels geïmplementeerd: `agent.scaInterval` (default `1d`) en `agent.scaScanOnStart` (default `false`); manager-regels `100100` (SCA-verbeteringen 19010/19012/19013/19015) en `100110` (VD 23502/23503/23504/23507/23508) via `wazuh-local-rules.service` + `restartTriggers` op analysisd. SCA-regressies (19011/19014) en VD high/critical (23505/23506) blijven alert. Malandro-toplevel gebouwd. **Nog open:** dedupe per host+CVE/package kan niet met Wazuh 4.14-regels (geen variabele dedupe); oude closure-high/critical en eerste baseline van nieuwe workstations blijven aandachtspunten. Ook per-host labeltuning is nog niet gedaan (labels zijn niet bruikbaar in Wazuh 4.x-regels).
- **4. Vooraf-check** geïmplementeerd als `nixos-vuln-precheck` (default aan via `agent.precheck.enable`): `nixos-rebuild build`, daarna vulnix-diff huidig vs nieuw, toont nieuwe critical/high, adviserend. Gebouwd; `--help` en diff-logica met testdata gecontroleerd.
- **Uitgerold 2026-12-24:** malandro 16:43 (`wazuh-local-rules` actief, rules `9999-nix-fleet.xml` geladen, analysisd 8467 regels), lobos 16:46 via `nixos-rebuild switch` en daemons handmatig herstart om 16:47 (upstream agent-module herstart niet automatisch bij nieuwe `ossec.conf`). Live alerts 16:47–16:48: alleen auth/sudo/audit (`5402/5501/5502/516/503/506`), geen FIM-550/SCA/VD-piek; `nixos-vuln-precheck` aanwezig.
- **Nog open:** dedupe per host+CVE/package kan niet met Wazuh 4.14-regels (geen variabele dedupe); oude closure-high/critical en eerste baseline van nieuwe workstations blijven aandachtspunten. Ook per-host labeltuning is nog niet gedaan (labels zijn niet bruikbaar in Wazuh 4.x-regels).
- **Nog doen:** wijzigingen committen; resterende dedupe/baseline-aanpak bepalen.

**Status**
On hold sinds 2026-12-24 (tag `on-hold`): geen wrapper; precheck blijft handmatig. Stappen 1 en 4 uitgerold op malandro en lobos; stap 2 deels (meldingstuning + cadans) en nog open voor dedupe/baseline. Code staat lokaal ongecommit. Stap 3 uit de eerdere lijst (gebundeld updaten) is vervallen; niet bundelen is expliciet de wens.
