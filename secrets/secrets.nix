let
  wtoorren = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFH+KiVBYLoBByXonUb7Hq7JfZpJJYag1eK5/EQEQKvp";
  workload = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIizBgeyIEwUwpuOt0Q2Q9FcIZrJ3lgQg6MBw5AZK3cS";
  users = [ wtoorren ];

  wtoorren_workstation = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGt4v9ns8+HmnoyTMGvH7bNpgN4MkTgYst2YgSYzPTfO";
  malandro_workstation = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFwxP+MM4rwc6T5g4NZrjSYxQ3yRwlFCK6pnXZt/JWCX";
  mpenzi = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF+2/Lgc87e2OuXe7eaAyL3Z7ZvvVUB49hWWPbF4/KAH root@mpenzi";
  #prod = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB65TTLa+J49yEthFh98kadBZTIMFQSLO4uw7xgfjGy/";
  prod = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICKG+/j0X7t8IhYpCeLExMV3ddsgC4B7zh5tybEJpnLE";
  nonprod = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMRZYXbx6yNqp7wCxztD2pHILbe+Kou+s15GnNaq0+b1";

  systems = [ nonprod prod wtoorren_workstation malandro_workstation];

  # farol: AWS EC2 lighthouse (eu-central-1). Alleen recipient van het CA-certificaat
  # en zijn eigen cert/key, niet van de rest van de secrets.
  farol = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIDSbNwW9zXKKMIv6bZ9rQSw3D7tKNtOs6z35fNHBTbm";
  
in

{
  "secret1.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "secret2.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "togglwtoorren.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "loboskey.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "spotifywto.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "atticwto.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "kar01-lobos-ovpn.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "improvement-ovpn.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "aider.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "postgresql-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "postgresql-admin-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "crowdsec-postgres-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "castopod-db-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "castopod-admin-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "castopod-analytics-salt.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-jwt.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-session.age".publicKeys =  users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-storage.age".publicKeys =  users ++ [ wtoorren_workstation malandro_workstation ];
  "route53.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "chhoto-url-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "gitea-admin.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "nginxendpoints.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "docseal-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "invoiceplane-db-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "invoiceplane-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "invoiceplane-oidc.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "vikunja-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "grafana-secret-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # OIDC client-secret waarmee Grafana zich als generic_oauth-client bij Authelia
  # legitimeert. Platte waarde (Grafana leest 'm via $__file{}); de argon2-hash
  # ervan staat in modules/authelia.nix bij de grafana-client.
  "grafana-oidc-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "ha-token.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "soltty.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  "authelia-jwt-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];  
  "authelia-session-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-storage-encryption-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-oidc-hmac-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-oidc-issuer-private-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  "claude.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "ssh-hosts-customer-prod.json.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "postfix-sasl-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "homeassistant-prometheus-token.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "signal-numbers.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "vikunja-webhook-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "paperless-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "wg-easy-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "freshrss-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "authelia-password-hashes.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "turnstile-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "wallos-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "solidtime-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # WireGuard client secrets (lobos)
  "wg-toorren-private-key.age".publicKeys = users ++ [ wtoorren_workstation ];
  "wg-toorren-preshared-key.age".publicKeys = users ++ [ wtoorren_workstation ];
  "wg-tn_arkana-private-key.age".publicKeys = users ++ [ wtoorren_workstation ];

  # Rustic backup
  "rustic-s3-env.age".publicKeys       = users ++ [ wtoorren_workstation malandro_workstation ];
  "rustic-repo-password.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # JuiceFS (Nextcloud-opslag op bobadela1). bobadela1 is geen NixOS-host, dus deze
  # secrets worden durably in de repo bewaard en via een provisioning-script naar
  # bobadela1 uitgerold; malandro gebruikt juicefs-repl-password voor de subscription.
  "juicefs-s3-env.age".publicKeys            = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-format-passphrase.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-rsa-key.age".publicKeys           = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-repl-password.age".publicKeys     = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-db-password.age".publicKeys       = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-malandro-env.age".publicKeys      = users ++ [ wtoorren_workstation malandro_workstation ];
  # Eigen JuiceFS-volume voor Immich op malandro (prefix immich/, IAM-user juicefs-immich)
  "juicefs-immich-env.age".publicKeys        = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-immich-passphrase.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "juicefs-immich-rsa-key.age".publicKeys    = users ++ [ wtoorren_workstation malandro_workstation ];
  "immich-oidc.age".publicKeys               = users ++ [ wtoorren_workstation malandro_workstation ];
  "immich-admin-password.age".publicKeys     = users ++ [ wtoorren_workstation malandro_workstation ];
  "immich-ml-catchup-key.age".publicKeys     = users ++ [ wtoorren_workstation malandro_workstation ];
  # Immich-API-sleutel voor de fotodienst van cckafe.com (modules/cckafe-photos).
  # Account webmaster@wereldvanbegrip.nl; alleen albums van meet-ups lezen, geen
  # share-links. Zie docs/cckafe-photos.md.
  "immich-cckafe-photos-key.age".publicKeys   = users ++ [ wtoorren_workstation malandro_workstation ];

  # Dezelfde sleutel, maar als kant-en-klare nginx-regel
  # `proxy_set_header x-api-key "…";` voor de proxy op /immich/.
  # Een snippet en geen kale tokenwaarde, zodat de sleutel nooit als
  # optie-waarde in de wereldleesbare nix-store belandt (patroon van
  # linny-mcp-nginx-token). Zie modules/cckafe.nix.
  "immich-cckafe-photos-nginx-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # Torrlinny web (read-only deploy key voor de privé-repo torreirow/torrlinny)
  "torrlinny-deploy-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # Cap CAPTCHA (self-hosted): ADMIN_KEY env-file voor de standalone server
  "cap-admin-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  # Cap CAPTCHA: key-secret voor server-side siteverify vanuit de mailer
  "cap-mailer-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  # Cap CAPTCHA: key-secret voor de CV-downloadbroker (site key a9194a3d45)
  "cap-cv-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  # File Drop (eghupload.toorren.net): env-file met CAP_SECRET en NEXTCLOUD_SHARE_TOKEN
  "filedrop-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  # Umami (stats.toorren.net): APP_SECRET, alleen de waarde (APP_SECRET_FILE)
  "umami-app-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  # Umami: env-file met TWO_FACTOR_ENCRYPTION_KEY (64 hex, AES-256) voor 2FA in het dashboard
  "umami-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "ownsteps-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  # MarkMySteps (markmysteps.toorren.net): POSTGRES_PASSWORD, DATABASE_URL, JWT_SECRET, MASTER_ENCRYPTION_KEY
  "markmysteps-env.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # linny-mcp (READ/WRITE deploy key voor torreirow/torrlinny -- git-sync pusht
  # agent-notities terug). Bewust een tweede sleutel: torrlinny-deploy-key blijft
  # read-only, want dat is de sleutel van linny-web-build en dat proces doet
  # `reset --hard` + `clean -fdx` -- dat mag nooit kunnen pushen.
  "linny-mcp-deploy-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # linny-mcp bearer-tokens (gehashte records, JSON-lines). De one-time secrets
  # zelf staan in Vaultwarden en in de Claude-connectors, nooit hier.
  "linny-mcp-tokens.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # nginx-snippet met de Authorization-header voor de upstream. Nginx zet het
  # interne token pas NA een geslaagde auth_request bij Authelia; dit bestand is
  # dus het gedeelde geheim tussen twee processen op dezelfde host, geen
  # identiteit. Een snippet en geen kale waarde, zodat het niet als optie in de
  # nix-store belandt.
  "linny-mcp-nginx-token.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # Schrijf-variant van bovenstaand snippet: zelfde rol, maar het Bearer-token
  # draagt read:*,write:*. Nginx includeert dit in plaats van het leestoken zodra
  # `services.linny-mcp-host.publicWrite = true`. Zelfde recipients en regime.
  "linny-mcp-nginx-write-token.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # Client secret waarmee de tokenvalidator zich legitimeert bij Authelia's
  # introspection-endpoint. De argon2-hash staat in modules/authelia.nix; dit is
  # het platte geheim, dat alleen de validator leest.
  "linny-mcp-authz-secret.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # blocky query-log naar MariaDB. Blocky (native) leest de volledige Go-driver-DSN
  # via LoadCredential; blocky-ui (container) krijgt alleen het platte wachtwoord
  # (object-vorm in blocky-ui.yml, password-veld via file:) read-only gemount.
  "blocky-querylog-dsn-host.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "blocky-db-password-ui.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

# Monitoring
  "module-monitoring-slack_webhook.age".publicKeys = users ++ systems;
  "module-monitoring-telegram_bot_token.age".publicKeys = users ++ systems;
  "module-monitoring-telegram_chat_id.age".publicKeys = users ++ systems;

  # GrainWork (modules/grainwork.nix). db en client maakt de beheerder zelf met agenix -e.
  "grainwork-pocket-id-db.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "grainwork-pocket-id-encryption-key.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "grainwork-oauth2-proxy-client.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];
  "grainwork-oauth2-proxy-cookie.age".publicKeys = users ++ [ wtoorren_workstation malandro_workstation ];

  # Nebula-mesh toorren (modules/nebula.nix, docs/mpenzi.md). Alleen het CA-certificaat, nooit
  # de CA-sleutel (die staat in Vaultwarden). Per host alleen die host + users als recipient.
  "nebula-ca.crt.age".publicKeys       = users ++ [ wtoorren_workstation malandro_workstation mpenzi farol ];
  "nebula-malandro.crt.age".publicKeys = users ++ [ malandro_workstation ];
  "nebula-malandro.key.age".publicKeys = users ++ [ malandro_workstation ];
  "nebula-lobos.crt.age".publicKeys    = users ++ [ wtoorren_workstation ];
  "nebula-lobos.key.age".publicKeys    = users ++ [ wtoorren_workstation ];
  "nebula-mpenzi.crt.age".publicKeys   = users ++ [ mpenzi ];
  "nebula-mpenzi.key.age".publicKeys   = users ++ [ mpenzi ];
  "nebula-farol.crt.age".publicKeys    = users ++ [ farol ];
  "nebula-farol.key.age".publicKeys    = users ++ [ farol ];

  # Spotify-login van Maaike op mpenzi (epic nixos-kzxu): volledige prefs incl. autologin-token,
  # landt via agenix op /home/maaike/.config/spotify/prefs. Alleen mpenzi + users.
  "spotify-maaike.age".publicKeys = users ++ [ mpenzi ];

  # Wazuh agent op lobos en mpenzi: enrollment-password van de Wazuh manager op
  # malandro. Per host + users. (Het publieke CA-certificaat staat onversleuteld
  # in hosts/lobos/wazuh-ca.pem.)
  "wazuh-authd-password.age".publicKeys = users ++ [ wtoorren_workstation mpenzi ];
}
