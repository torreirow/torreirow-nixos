{ config, lib, pkgs, ... }:

# linny-mcp — het torrlinny-notitieboek als SCHRIJFBAAR tweede brein voor Claude.
#
# Dunne wrapper rond `services.linny-mcp` uit de fork (flake-input linny-mcp,
# github:torreirow/linny-mcp-server; afwijkingen van upstream staan in FORK.md
# daar), naar het model van modules/torrlinny.nix.
# De wrapper voegt het malandro-specifieke toe: een eigen corpus-clone, de
# bidirectionele git-sync, de indexer, de agenix-secrets en de publieke vhost.
#
# ── WAAROM EEN EIGEN CORPUS-CLONE ────────────────────────────────────────────
# De notities staan al op malandro in /var/lib/torrlinny/checkout, maar die map is
# van linny-web-build en wordt elke ~3 minuten zo behandeld:
#
#     git -C "$CHECKOUT" reset --hard "origin/main"
#     git -C "$CHECKOUT" clean -fdx
#
# Een notitie die de agent net heeft geschreven is een UNTRACKED bestand; `clean
# -fdx` wist die. Is hij lokaal gecommit maar nog niet gepusht, dan gooit `reset
# --hard` hem alsnog weg. Landt de Hugo-build in dat venster, dan is de notitie
# stil verdwenen -- zonder foutmelding, want vanuit de build klopt alles.
# Daarom een eigen werkmap. GitHub is het knooppunt voor alle drie de deelnemers
# (lobos/NeoVim, de agent hier, en de Hugo-build). Prijs: een agent-notitie staat
# pas na ~4 min op linny.toorren.net. Zie openspec/changes/add-linny-mcp-hosting.
#
# ── SCHRIJFGRENS ─────────────────────────────────────────────────────────────
# quarantine = true zet agent-documenten in de frontmatter-term `status: agent-draft`.
# Dat doet pas iets samen met de tokenscope `write:inbox`: daarmee maakt de agent
# nieuwe documenten en werkt hij alleen zijn eigen nog-niet-gepromoveerde drafts
# bij. Bestaande, met de hand geschreven notities zijn onaanraakbaar. Met `write:*`
# was de term slechts een sticker die de agent zelf kan weghalen. De scopes staan
# in het tokens-secret, niet hier.

with lib;

let
  cfg = config.services.linny-mcp-host;

  user = "linny-mcp";
  corpusDir = "${cfg.stateRoot}/corpus";
  indexStateDir = "${cfg.stateRoot}/state";
  knownHosts = "${cfg.stateRoot}/known_hosts";

  deployKey = config.age.secrets.linny-mcp-deploy-key.path;

  # known_hosts staat BUITEN de working tree, anders probeert git-sync dat bestand
  # mee te synchroniseren naar de notitie-repo.
  sshCmd = concatStringsSep " " [
    "${pkgs.openssh}/bin/ssh"
    "-i ${deployKey}"
    "-o IdentitiesOnly=yes"
    "-o StrictHostKeyChecking=accept-new"
    "-o UserKnownHostsFile=${knownHosts}"
  ];

  lindexer = "${config.services.linny-mcp.package}/bin/lindexer";
  jsonIndex = "${indexStateDir}/lindenIndex";
in
{
  options.services.linny-mcp-host = {
    enable = mkEnableOption "linny-mcp: torrlinny als schrijfbaar tweede brein voor MCP-clients";

    domain = mkOption {
      type = types.str;
      default = "linny-mcp.toorren.net";
      description = ''
        Hostnaam waarop de MCP-server bereikbaar is.

        Een custom connector op claude.ai wordt server-side door Anthropic
        opgehaald, niet door de browser of de telefoon; die route vereist dus een
        publiek bereikbaar endpoint. Zolang de organisatie geen custom connectors
        toestaat is die route dicht en zijn de clients lokaal (Claude Code,
        Claude Desktop) -- vandaar `allowedNetworks`, dat het bereik terugbrengt
        tot LAN en wireguard. Zet dat op `[ ]` om weer publiek te gaan.
      '';
    };

    acmeHost = mkOption {
      type = types.str;
      default = "toorren.net";
      description = "ACME-host voor het (wildcard) TLS-certificaat.";
    };

    oidc = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Authelia als OpenID Connect-provider vóór de MCP-vhost.

          Alleen zinvol samen met `publicEndpoint`. Nginx valideert het
          bearer-token via `auth_request` bij Authelia en vervangt daarna de
          `Authorization`-header door het interne linny-mcp-token.
        '';
      };

      validatorPort = mkOption {
        type = types.port;
        default = 8097;
        description = ''
          Poort van `linny-mcp-authz`, de dienst waar nginx' `auth_request` naar
          wijst.

          Waarom niet rechtstreeks naar Authelia: `auth_request` beslist op een
          statuscode, en het introspection-endpoint antwoordt met 200 en
          `{"active": false}` voor een ongeldig token. De body moet dus gelezen
          worden, en dat kan nginx niet.

          En waarom niet Authelia's eigen authz-endpoint: dat accepteert alleen
          tokens met de scope `authelia.bearer.authz`, en bij die scope eist
          Authelia verplicht PAR. Claude doet geen PAR -- gemeten 2026-09-25,
          ook niet wanneer de discovery-metadata het als verplicht adverteert.
        '';
      };

      introspectionUrl = mkOption {
        type = types.str;
        default = "http://127.0.0.1:9091/api/oidc/introspection";
        description = ''
          RFC 7662-endpoint van de authorization server, over loopback. Anders
          loopt elke introspection via de publieke naam de router uit en weer in,
          en ligt de MCP-server plat zodra de internetverbinding hapert.
          `hostHeader` levert dan de naam waaronder Authelia zichzelf kent.
        '';
      };

      hostHeader = mkOption {
        type = types.str;
        default = "auth.toorren.net";
        description = "Host-header bij het loopback-verzoek naar Authelia.";
      };

      validatorClientId = mkOption {
        type = types.str;
        default = "linny-mcp-authz";
        description = ''
          Vertrouwelijke client waarmee de validator zich legitimeert bij
          introspection. Niet dezelfde als de connector-client: deze doorloopt
          nooit een gebruikersflow.
        '';
      };

      expectedClientId = mkOption {
        type = types.str;
        default = "claude-connector";
        description = ''
          De client waarvan tokens worden geaccepteerd.

          Dit is geen detail: zonder deze controle zou élk geldig token van élke
          client op deze Authelia toegang geven tot het notitieboek -- ook dat
          van Wallos.
        '';
      };

      cacheTtl = mkOption {
        type = types.str;
        default = "5";
        description = ''
          Hoe lang een geldig bevonden token wordt onthouden (seconden). Dit is
          precies het venster waarin een INGETROKKEN token nog bruikbaar blijft,
          dus kort houden.

          Stond eerst op 60, omdat een introspection 164 ms kostte. Daarvan was
          163 ms de argon2-verificatie van het clientgeheim; met goedkopere
          hash-parameters (zie modules/authelia.nix) verdween die reden.
        '';
      };

      issuer = mkOption {
        type = types.str;
        default = "https://auth.toorren.net";
        description = "Authorization server die de protected-resource-metadata aanwijst.";
      };

      scope = mkOption {
        type = types.str;
        default = "openid profile email offline_access";
        description = ''
          De scopes die we in de protected-resource-metadata declareren, als één
          door spaties gescheiden string. Het MCP-authspec schrijft voor dat een
          client de scopes gebruikt die de resource opgeeft.
        '';
      };

      tokenSnippet = mkOption {
        type = types.str;
        default = "/run/agenix/linny-mcp-nginx-token";
        description = ''
          Pad naar een nginx-snippet die de `Authorization`-header voor de
          upstream zet. Een agenix-bestand, geen optie-waarde: een
          `proxy_set_header` met het token erin zou in de wereldleesbare
          nix-store belanden.
        '';
      };

      writeTokenSnippet = mkOption {
        type = types.str;
        default = "/run/agenix/linny-mcp-nginx-write-token";
        description = ''
          Pad naar het nginx-snippet dat nginx includeert in plaats van
          `tokenSnippet` zodra `publicWrite = true`. Zelfde rol, maar het
          Bearer-token draagt `read:*,write:*` in plaats van alleen `read:*`.
          Ook dit is een agenix-bestand, nooit een optie-waarde.
        '';
      };
    };

    publicEndpoint = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Of er een publieke nginx-vhost op `domain` komt.

        Alleen zinvol zodra claude.ai custom connectors toestaat: die worden
        server-side door Anthropic opgehaald en vereisen dus een publiek
        endpoint. Lokale clients (Claude Code, Claude Desktop) bereiken de
        server via een SSH-tunnel naar 127.0.0.1:<port> en hebben deze vhost
        niet nodig.

        Een IP-filter op de vhost is géén alternatief voor "alleen LAN". De naam
        wijst naar het publieke adres, dus ook verkeer van het eigen netwerk gaat
        naar buiten en komt via de router terug; nginx ziet dan het WAN-adres.
        Er bestaat in deze opstelling simpelweg geen bronadres dat "LAN" betekent.
      '';
    };

    publicWrite = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Of de PUBLIEKE Authelia-route mag schrijven. Alleen zinvol samen met
        `publicEndpoint` + `oidc.enable`.

        `false` (default): nginx injecteert het leestoken (`oidc.tokenSnippet`,
        scope `read:*`) -- de publieke route kan alleen lezen, precies zoals de
        tunnel-loze situatie bedoeld is.

        `true`: nginx injecteert in plaats daarvan het schrijf-token
        (`oidc.writeTokenSnippet`, scope `read:*,write:*`). Daarmee kan Claude
        Mobile/Online ook bestaande, met de hand geschreven notities wijzigen.

        LET OP -- dit is een bewuste verruiming op twee assen tegelijk. `write:*`
        heft de hostile-corpus-quarantaine op: de agent mag dan niet enkel eigen
        `agent-draft`s maar élk document wijzigen, en dat over een PUBLIEK pad.
        Daarom staat deze schakelaar default uit en zit de route achter 2FA én
        de benoemde Authelia-policy `linny-mcp-write` (group:linny). Terugzetten
        op `false` + `switch` ontneemt de publieke route onmiddellijk alle
        schrijfrechten. Zie openspec/changes/add-linny-mcp-public-write.
      '';
    };

    port = mkOption {
      type = types.port;
      default = 8096;
      description = "Lokale poort waarop linny-mcp luistert. Zie PORTS.md.";
    };

    listenAddress = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = ''
        Adres waarop linny-mcp bindt, en meteen het adres waar nginx naartoe
        proxyt (zelfde host, dus één waarheid).

        Default loopback: nginx draait op dezelfde host en de MCP-SDK zet dan
        automatisch DNS-rebinding-bescherming aan (elke niet-loopback Host wordt
        403). Zet dit op een nebula-adres (bijv. `10.77.0.1`) om clients zonder
        ssh-tunnel rechtstreeks te laten verbinden. Gevolg: die check vervalt,
        en de poort staat open voor alles wat de nebula-interface trust -- de
        bearer-token blijft dan het enige slot. De bind-safety van de server
        accepteert loopback en RFC1918 en weigert publieke adressen en 0.0.0.0.
      '';
    };

    stateRoot = mkOption {
      type = types.str;
      default = "/var/lib/linny-mcp";
      description = ''
        Basismap voor het corpus en de wegwerp-index. Moet buiten /home liggen:
        de upstream-unit zet `ProtectHome = true`, waardoor /home leeg is in de
        sandbox en `ReadWritePaths` daar niet doorheen prikt.
      '';
    };

    gitRepo = mkOption {
      type = types.str;
      default = "git@github.com:torreirow/torrlinny.git";
      description = "De notitie-repo die als corpus dient.";
    };

    branch = mkOption {
      type = types.str;
      default = "main";
      description = "Branch die gesynchroniseerd wordt.";
    };

    syncInterval = mkOption {
      type = types.str;
      default = "30s";
      description = "Hoe vaak git-sync draait.";
    };
  };

  config = mkIf cfg.enable {

    ###### Secrets ###########################################################
    # Alleen PADEN belanden in Nix-opties; opties staan wereldleesbaar in de
    # nix-store, dus nooit een tokenwaarde of sleutel hier.
    age.secrets.linny-mcp-deploy-key = {
      file = ../secrets/linny-mcp-deploy-key.age;
      path = "/run/agenix/linny-mcp-deploy-key";
      owner = user;
      mode = "0400";
    };

    # Bevat een kant-en-klare `proxy_set_header Authorization "Bearer ...";`.
    # Een nginx-snippet en geen kale tokenwaarde, zodat het nooit als
    # optie-waarde in de wereldleesbare nix-store terechtkomt.
    age.secrets.linny-mcp-nginx-token = mkIf cfg.oidc.enable {
      file = ../secrets/linny-mcp-nginx-token.age;
      path = cfg.oidc.tokenSnippet;
      owner = "nginx";
      mode = "0400";
    };

    # Schrijf-variant. Alleen gedecrypt zodra de publieke schrijfschakelaar aan
    # staat; zo claimen het lees- en het schrijf-snippet nooit beide een pad, en
    # ligt het schrijf-token niet op schijf wanneer het niet gebruikt wordt.
    age.secrets.linny-mcp-nginx-write-token = mkIf (cfg.oidc.enable && cfg.publicWrite) {
      file = ../secrets/linny-mcp-nginx-write-token.age;
      path = cfg.oidc.writeTokenSnippet;
      owner = "nginx";
      mode = "0400";
    };

    # Client secret van de validator. Alleen die dienst leest hem; hij gaat
    # nooit naar een client en staat nergens anders.
    age.secrets.linny-mcp-authz-secret = mkIf cfg.oidc.enable {
      file = ../secrets/linny-mcp-authz-secret.age;
      path = "/run/agenix/linny-mcp-authz-secret";
      owner = "linny-mcp-authz";
      mode = "0400";
    };

    age.secrets.linny-mcp-tokens = {
      file = ../secrets/linny-mcp-tokens.age;
      path = "/run/agenix/linny-mcp-tokens";
      owner = user;
      mode = "0400";
    };

    ###### De upstream-service ###############################################
    services.linny-mcp = {
      enable = true;
      # Zie de optie `listenAddress`: loopback zolang nginx de enige client is,
      # een nebula-adres als clients er zonder ssh-tunnel bij moeten.
      listenAddress = cfg.listenAddress;
      port = cfg.port;
      publicHostname = cfg.domain;
      corpusPath = corpusDir;
      stateDir = indexStateDir;
      tokensFile = config.age.secrets.linny-mcp-tokens.path;
      quarantine = true;   # hostile-corpus-defense; zie kop van dit bestand
      readOnly = false;    # schrijfbaar brein
    };

    # De server leest het tokenbestand EENMALIG bij start en herlaadt het nooit.
    # Hercoderen van het secret laat de unitdefinitie byte-identiek, dus zonder
    # deze trigger zou een `switch` de oude scopes in geheugen houden. Triggeren
    # op het ciphertext-pad: dat verandert bij elke hercodering.
    systemd.services.linny-mcp = {
      restartTriggers = [ config.age.secrets.linny-mcp-tokens.file ];
      # Zelfde reden als bij clone/git-sync: het tokenbestand ligt onder /run/keys.
      serviceConfig.SupplementaryGroups = [ "keys" ];
      # Bindt de server op een adres dat pas bestaat zodra nebula@toorren up is
      # (bijv. 10.77.0.1). De upstream-unit ordent alleen op `network.target`, en
      # dan faalt de bind met EADDRNOTAVAIL; `Restart=on-failure` loopt daarna
      # tegen de startlimiet aan en blijft in `failed` staan. Vandaar expliciet
      # ordenen op de nebula-unit zodra we niet op loopback luisteren.
    } // lib.optionalAttrs (cfg.listenAddress != "127.0.0.1") {
      after = [ "nebula@toorren.service" ];
      wants = [ "nebula@toorren.service" ];
    };

    # Corpus en state moeten BESTAAN voordat de unit start: ReadWritePaths
    # bind-mount ze, en een ontbrekend pad faalt met 226/NAMESPACE nog voor exec.
    systemd.tmpfiles.rules = [
      "d ${cfg.stateRoot} 0750 ${user} ${user} - -"
      "d ${corpusDir}     0750 ${user} ${user} - -"
      "d ${indexStateDir} 0750 ${user} ${user} - -"
    ];

    ###### Corpus: eenmalige clone ###########################################
    systemd.services.linny-mcp-clone = {
      description = "bootstrap-clone van het torrlinny-corpus voor linny-mcp";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      before = [ "linny-mcp.service" "linny-mcp-index.service" ];
      wantedBy = [ "multi-user.target" ];
      environment.GIT_SSH_COMMAND = sshCmd;
      path = [ pkgs.git pkgs.openssh ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = user;
        Group = user;
        # /run/keys is root:keys 0750 -- zonder deze groep is de agenix-secret
        # onbereikbaar, ook al is het bestand zelf eigendom van deze user.
        SupplementaryGroups = [ "keys" ];
      };
      script = ''
        if [ ! -e ${corpusDir}/.git ]; then
          git clone --branch ${cfg.branch} ${cfg.gitRepo} ${corpusDir}
        fi
      '';
    };

    ###### Corpus: bidirectionele sync #######################################
    systemd.services.linny-mcp-git-sync = {
      description = "bidirectionele git-sync van het linny-mcp-corpus";
      after = [ "linny-mcp-clone.service" "network-online.target" ];
      wants = [ "network-online.target" ];
      requires = [ "linny-mcp-clone.service" ];
      environment.GIT_SSH_COMMAND = sshCmd;
      path = [ pkgs.git pkgs.git-sync pkgs.openssh ];
      serviceConfig = {
        Type = "oneshot";
        User = user;
        Group = user;
        # /run/keys is root:keys 0750 -- zonder deze groep is de agenix-secret
        # onbereikbaar, ook al is het bestand zelf eigendom van deze user.
        SupplementaryGroups = [ "keys" ];
        WorkingDirectory = corpusDir;
      };
      script = ''
        git config user.name  "linny-mcp"
        git config user.email "linny-mcp@malandro"
        # git-sync weigert een branch die niet expliciet is opgegeven, en agent-
        # writes zijn untracked tot ze gecommit worden -- vandaar syncNewFiles.
        git config --bool branch.${cfg.branch}.sync true
        git config --bool branch.${cfg.branch}.syncNewFiles true
        exec git-sync -n
      '';
    };

    systemd.timers.linny-mcp-git-sync = {
      description = "draai de git-sync van het linny-mcp-corpus";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "1min";
        OnUnitActiveSec = cfg.syncInterval;
        Unit = "linny-mcp-git-sync.service";
      };
    };

    ###### Index #############################################################
    # `linny-mcp serve` LEEST alleen een index en bouwt er nooit een; bovendien
    # herindexeert het alleen zijn eigen writes. Zonder deze unit zien clients nul
    # documenten en worden notities die via git-sync binnenkomen nooit vindbaar.
    # De gegenereerde index gaat naar de wegwerp-state-dir, nooit in de
    # git-tracked corpus -- anders commit en pusht git-sync index-artefacten.
    systemd.services.linny-mcp-index = {
      description = "linny-mcp corpus-indexer (volledige build + fsnotify-watch)";
      after = [ "linny-mcp-clone.service" ];
      requires = [ "linny-mcp-clone.service" ];
      before = [ "linny-mcp.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        User = user;
        Group = user;
        # /run/keys is root:keys 0750 -- zonder deze groep is de agenix-secret
        # onbereikbaar, ook al is het bestand zelf eigendom van deze user.
        SupplementaryGroups = [ "keys" ];
        Restart = "on-failure";
        RestartSec = 5;
        # ExecStartPre is klaar voordat de unit als gestart geldt, dus
        # linny-mcp.service (erna geordend) ziet een gevulde index.
        ExecStartPre = "${lindexer} build -corpus ${corpusDir} -index ${jsonIndex} -state-dir ${indexStateDir}";
        ExecStart = "${lindexer} watch -corpus ${corpusDir} -index ${jsonIndex} -state-dir ${indexStateDir}";
      };
    };

    ###### Publieke vhost ####################################################
    # BEWUST ZONDER AUTHELIA. Dat is een redirect-gebaseerde browserflow; een
    # MCP-client stuurt alleen `Authorization: Bearer` en volgt geen redirect.
    # De authenticatie zit in linny-mcp zelf (bearer-tokens uit agenix).
    ###### Tokenvalidator ####################################################
    users.groups.linny-mcp-authz = mkIf cfg.oidc.enable { };
    users.users.linny-mcp-authz = mkIf cfg.oidc.enable {
      isSystemUser = true;
      group = "linny-mcp-authz";
      # /run/keys is root:keys 0750 -- zonder deze groep komt de dienst niet bij
      # zijn eigen agenix-secret. Zelfde valkuil als bij linny-mcp zelf.
      extraGroups = [ "keys" ];
    };

    systemd.services.linny-mcp-authz = mkIf cfg.oidc.enable {
      description = "tokenvalidator tussen nginx en linny-mcp";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];
      # De dienst leest het secret één keer bij start, dus een hercodering moet
      # een herstart afdwingen -- anders draait hij stil door met het oude.
      restartTriggers = [ config.age.secrets.linny-mcp-authz-secret.file ];
      environment = {
        AUTHZ_INTROSPECTION_URL = cfg.oidc.introspectionUrl;
        AUTHZ_CLIENT_ID = cfg.oidc.validatorClientId;
        AUTHZ_EXPECTED_CLIENT = cfg.oidc.expectedClientId;
        AUTHZ_CLIENT_SECRET_FILE = config.age.secrets.linny-mcp-authz-secret.path;
        AUTHZ_LISTEN_HOST = "127.0.0.1";
        AUTHZ_LISTEN_PORT = toString cfg.oidc.validatorPort;
        AUTHZ_CACHE_TTL = cfg.oidc.cacheTtl;
        AUTHZ_HOST_HEADER = cfg.oidc.hostHeader;
        PYTHONUNBUFFERED = "1";
      };
      serviceConfig = {
        ExecStart = "${pkgs.python3}/bin/python3 ${./linny-mcp-authz/linny-mcp-authz.py}";
        User = "linny-mcp-authz";
        Group = "linny-mcp-authz";
        Restart = "always";
        RestartSec = 5;
        # Deze dienst heeft niets nodig buiten een socket en één bestand.
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
        RestrictNamespaces = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        SystemCallArchitectures = "native";
      };
    };

    services.nginx.virtualHosts = mkIf cfg.publicEndpoint {
      ${cfg.domain} = {
      forceSSL = true;
      useACMEHost = cfg.acmeHost;
      # LET OP: hieronder wordt op `locations`-niveau samengevoegd, niet op
      # vhost-niveau. `//` is een ONDIEPE merge: een rechterkant met een eigen
      # `locations` gooit de linker `locations` in zijn geheel weg, inclusief "/".
      # Gemeten 2026-09-25: dat leverde een vhost op die 404 gaf op /mcp terwijl
      # de well-known gewoon werkte.
      locations = {
      "/" = {
        proxyPass = "http://${cfg.listenAddress}:${toString cfg.port}";
        # forceert HTTP/1.1 + Upgrade/Connection
        proxyWebsockets = true;
        # De aanbevolen headers zetten `Host $host`, en dat botst met de
        # DNS-rebinding-bescherming van de MCP-SDK: die springt automatisch aan
        # zodra de server op loopback luistert en weigert dan elke Host die geen
        # loopback-naam is (streamable.go: "Forbidden: invalid Host header").
        # Daarom zelf de headers zetten -- twee keer proxy_set_header Host zou
        # nginx allebei meesturen en Go antwoordt dan met 400.
        # `req.Host` wordt in de SDK nergens anders gebruikt dan in die check,
        # dus overschrijven kost geen functionaliteit.
        recommendedProxySettings = false;
        # MCP's streamable-HTTP (SSE) mag niet gebufferd worden en heeft een lange
        # upstream-read nodig, anders stallen of breken langlopende /mcp-streams.
        extraConfig = ''
          proxy_set_header Host localhost;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header X-Forwarded-Host $host;

          proxy_buffering off;
          proxy_request_buffering off;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          chunked_transfer_encoding off;
        '' + optionalString cfg.oidc.enable ''

          # Authelia valideert het bearer-token; pas daarna wisselt de snippet de
          # header om voor het interne token. Volgorde telt: include ná de
          # auth_request, anders zou het interne token al gezet zijn op een
          # verzoek dat nog geweigerd kan worden.
          auth_request /authz-mcp;
          # Wildcard, geen letterlijk pad: nginx valideert zijn config in de
          # build-sandbox, waar /run/agenix niet bestaat. Een `include` met een
          # mask die niets matcht is geen fout; een ontbrekend letterlijk pad wel.
          # Ontbreekt het bestand op de host, dan gaat het verzoek zonder
          # Authorization door en antwoordt linny-mcp 401 -- het faalt dicht.
          # publicWrite kiest het schrijf-snippet (read:*,write:*) in plaats van
          # het leestoken (read:*). Precies één include in beide standen.
          include ${if cfg.publicWrite then cfg.oidc.writeTokenSnippet else cfg.oidc.tokenSnippet}*;

          # Authelia antwoordt met `WWW-Authenticate: Basic`. Een MCP-client
          # heeft daar niets aan -- die zoekt een Bearer-uitdaging met een
          # verwijzing naar de protected-resource-metadata. Vandaar de eigen 401.
          error_page 401 = @mcp_unauthorized;
        '';
      };
      } // optionalAttrs cfg.oidc.enable {
        # Interne location: alleen bereikbaar via auth_request, nooit van buiten.
        "/authz-mcp" = {
          proxyPass = "http://127.0.0.1:${toString cfg.oidc.validatorPort}";
          recommendedProxySettings = false;
          extraConfig = ''
            internal;
            # Poging om Authelia's `WWW-Authenticate: Basic` te onderdrukken.
            # GEMETEN 2026-09-25: dit werkt NIET -- de auth_request-module
            # kopieert de header rechtstreeks uit de subrequest, buiten de
            # proxy-headerfiltering om. De client krijgt dus twee uitdagingen,
            # Basic eerst en onze Bearer erna. RFC 7235 staat meerdere
            # uitdagingen toe en een client hoort de juiste te kiezen; of Claude
            # dat doet is onderdeel van de spike. Blijft staan omdat het geen
            # kwaad kan en de bedoeling documenteert.
            proxy_hide_header WWW-Authenticate;
            proxy_pass_request_body off;
            proxy_set_header Content-Length "";
            # Authelia leidt uit deze twee af wélke bron je opvraagt, en toetst
            # dat tegen de audience van het token en de access_control-regels.
            proxy_set_header X-Original-Method $request_method;
            proxy_set_header X-Original-URL https://${cfg.domain}$request_uri;
          '';
        };

        "@mcp_unauthorized" = {
          extraConfig = ''
            add_header WWW-Authenticate 'Bearer resource_metadata="https://${cfg.domain}/.well-known/oauth-protected-resource"' always;
            add_header Content-Type application/json always;
            return 401 '{"error":"unauthorized"}';
          '';
        };

        # RFC 9728. Moet zonder authenticatie leesbaar zijn -- een client haalt
        # dit juist op omdát hij nog geen token heeft.
        "= /.well-known/oauth-protected-resource" = {
          extraConfig = ''
            default_type application/json;
            return 200 '${builtins.toJSON {
              resource = "https://${cfg.domain}";
              authorization_servers = [ cfg.oidc.issuer ];
              scopes_supported = splitString " " cfg.oidc.scope;
              bearer_methods_supported = [ "header" ];
            }}';
          '';
        };
      };
      };
    };
  };
}
