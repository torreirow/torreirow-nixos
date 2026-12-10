# CV-sites op malandro (wouter-resume, cv-jolijn, noraly)

**Laatst bijgewerkt:** 2026-12-10 · OpenSpec change `cv-download-gate`

## Opbouw

```
browser -> nginx (TLS, *.toorren.net) -> Anubis (proof-of-work) -> nginx backend -> webroot
                                                                    `- POST /download -> Cap-broker -> PDF
```

Alles luistert op 127.0.0.1; van buiten zijn alleen de publieke vhosts (443) bereikbaar.

| Site                      | Anubis | Backend | Broker | Webroot              | Repo / release           |
| ------------------------- | ------ | ------- | ------ | -------------------- | ------------------------ |
| wouter-resume.toorren.net | 9301   | 8182    | 8787   | `/var/www/cv-wouter` | `wouter-cv/cv-wouter`    |
| cv-jolijn.toorren.net     | 9302   | 8183    | 8788   | `/var/www/cv-jolijn` | `jolijn-cv/cv-jolijn`    |
| noraly.toorren.net        | 9306   | 8185    | 8789   | `/var/www/noraly-cv` | `noraly-cv`              |

Modules: `modules/nginx-wouter-resume.nix`, `modules/nginx-cv-jolijn.nix`, `modules/nginx-noraly.nix`,
broker-instanties in `modules/cv-download.nix`. Elke repo heeft een `release.sh` (Hugo-build, backup op
malandro, rsync naar de webroot, chown nginx).

## De downloadbroker

`modules/cv-download-broker.py` (Python stdlib), één systemd-service per site:
`cv-download` (wouter, naam uit historie), `cv-download-cv-jolijn`, `cv-download-noraly`. Alle drie
draaien als user `cv-download` en lezen hetzelfde secret.

| Env               | Betekenis                                                          |
| ----------------- | ------------------------------------------------------------------ |
| `CAP_SITE_KEY`    | Cap-site-key, voor alle sites `a9194a3d45`                         |
| `CAP_SECRET_FILE` | `/run/secrets/cap-cv-secret` (agenix `secrets/cap-cv-secret.age`)  |
| `PDF_DIR`         | map met de PDF('s), alleen-lezen voor de service                   |
| `PDFS`            | JSON `{taal: bestand}`; bij één item wordt `lang` genegeerd        |
| `PORT`            | luisterpoort op 127.0.0.1                                          |

Gedrag: `POST /download {"token", "lang"}` → token via `cap.toorren.net/<key>/siteverify`, dan de
PDF als attachment (`no-store`); zonder/ongeldig token 403; `GET /download` geeft een
"JavaScript nodig"-pagina; `GET /health` → 200. Het directe PDF-pad geeft in nginx 404
(wouter/jolijn: `/uploads/*.pdf`; noraly: alleen `/CV-Noraly_van_der_Toorren.pdf` — het
profielwerkstuk voor de flipbook blijft direct bereikbaar achter Anubis).

Frontend: knop met `data-cap-download` en `href="/download"`; het script (`cap-download.html` in
wouter/jolijn, `layouts/partials/capDownload.html` in noraly) lost de Cap-challenge op de
achtergrond op en POST bij de klik. Een nieuwe CV-site: broker-site in `toorren.cvDownload.sites`,
`= /download`-proxy + PDF-404 op de backend, de URL van de site toevoegen aan key `a9194a3d45` in
het Cap-dashboard.

## Snelle controle

Op malandro, langs Anubis heen via de backend:

```bash
curl -s -o /dev/null -w '%{http_code}\n' 127.0.0.1:8185/CV-Noraly_van_der_Toorren.pdf   # 404
curl -s -X POST -H 'Content-Type: application/json' -d '{"token":"x"}' 127.0.0.1:8185/download  # 403
curl -s 127.0.0.1:8789/health                                                           # {"ok": true}
```

## Secret roteren

Eén key voor drie sites, dus roteren raakt ze alle drie tegelijk. Dashboard op `cap.toorren.net`
→ key `a9194a3d45` → Reset secret; `secrets/cap-cv-secret.age` bijwerken (ragenx) en malandro
deployen. De broker leest het secret per verzoek; herstarten is niet nodig. Controle met een
nep-token: zie `docs/filedrop.md` (Site-secret roteren).

## Valkuilen

- **502 vlak na een switch:** tijdens de activatie chownt agenix de secrets opnieuw; een verzoek
  precies dan gaf `PermissionError` op `/run/secrets/cap-cv-secret`. Daarna vanzelf weer goed.
- **Volgorde bij een nieuwe site of PDF-naam:** eerst malandro (broker + 404), direct daarna
  `release.sh`; ertussen werkt de oude knop (directe PDF-link) niet.
- **noraly** draaide tot 2026-12-10 op Cloudflare Pages (`noraly-cv.pages.dev`, project op
  pauze). DNS: het CNAME in Route53 is weg, de wildcard `*.toorren.net` wijst naar malandro. Umami
  laadt noraly zelf in de head-partial, zie `docs/umami.md`.

## Terugdraaien

- Site: backups van `release.sh` op malandro (`/var/www/backups*`), terugkopiëren naar de webroot.
- noraly terug naar Cloudflare: Pages-project hervatten en het CNAME
  `noraly.toorren.net → noraly-cv.pages.dev` terugzetten (de Pages Function-gate staat nog in de
  git-historie van `noraly-cv`).
- Broker/nginx: git revert in deze repo en malandro deployen.
