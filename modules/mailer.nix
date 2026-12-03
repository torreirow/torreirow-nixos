{ config, pkgs, lib, ... }:

let
  cfg = config.services.contactMailer;

  phpScript = pkgs.writeTextFile {
    name = "mailer-send.php";
    text = ''
      <?php
      // Nette foutpagina i.p.v. een blanco response.
      function fail($code, $msg) {
          http_response_code($code);
          header("Content-Type: text/html; charset=UTF-8");
          $back = htmlspecialchars($_SERVER['HTTP_REFERER'] ?? "/", ENT_QUOTES);
          $safe = htmlspecialchars($msg, ENT_QUOTES);
          echo "<!doctype html><html lang=\"nl\"><head><meta charset=\"utf-8\">";
          echo "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>Formulier</title>";
          echo "<style>body{font-family:sans-serif;max-width:600px;margin:3rem auto;padding:0 1rem;line-height:1.6;color:#141414}a{color:#2563eb}</style>";
          echo "</head><body><p>" . $safe . "</p><p><a href=\"" . $back . "\">&larr; Ga terug / Go back</a></p></body></html>";
          exit;
      }

      if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
          fail(405, "Ongeldig verzoek. / Invalid request.");
      }

      // Noodstop: bestand in de state-map laat de mailer alles weigeren tot het
      // weer weg is. Zo kan een beheerder de mailer stilzetten zonder rebuild.
      if (file_exists('${cfg.stateDir}/disabled')) {
          fail(503, "Het formulier is tijdelijk uitgeschakeld. / The form is temporarily disabled.");
      }

      // Honeypot: stil negeren als het veld ingevuld is
      if (!empty($_POST['website'])) {
          http_response_code(200);
          exit;
      }

      // Origin whitelist: alleen geconfigureerde domeinen
      $recipients = json_decode('${builtins.toJSON cfg.recipients}', true);
      $origin = $_SERVER['HTTP_ORIGIN'] ?? "";
      if (empty($origin)) {
          $referer = $_SERVER['HTTP_REFERER'] ?? "";
          $parsed  = parse_url($referer);
          $origin  = ($parsed['scheme'] ?? "") . "://" . ($parsed['host'] ?? "");
      }
      $domain = parse_url($origin, PHP_URL_HOST) ?: "";
      if (!array_key_exists($domain, $recipients)) {
          fail(403, "Verzoek geweigerd. / Request denied.");
      }
      $toEmail = $recipients[$domain];

      // CORS: de site verstuurt het formulier met fetch en leest de status van
      // het antwoord, zodat hij zelf "limiet bereikt" (429) kan tonen in plaats
      // van deze foutpagina. Alleen voor de whitelisted origin.
      if (preg_match('#^https?://[^/]+$#', $origin)) {
          header("Access-Control-Allow-Origin: " . $origin);
      }

      // Cap (self-hosted) server-side validatie.
      // De widget levert een hidden veld 'cap-token'; wij verifiëren dat via
      // de reCAPTCHA-compatibele siteverify-API met een JSON-body
      // {"secret", "response"} (het token gaat mee als 'response').
      $token = $_POST['cap-token'] ?? "";
      if (empty($token)) {
          fail(403, "Bevestig eerst dat je geen robot bent. / Please confirm you're human first.");
      }
      $secretKey = trim(file_get_contents('${cfg.capSecretFile}'));
      $ch = curl_init('${cfg.capBaseUrl}/${cfg.capSiteKey}/siteverify');
      curl_setopt_array($ch, [
          CURLOPT_POST           => true,
          CURLOPT_HTTPHEADER     => ['Content-Type: application/json'],
          CURLOPT_POSTFIELDS     => json_encode(['secret' => $secretKey, 'response' => $token]),
          CURLOPT_RETURNTRANSFER => true,
          CURLOPT_TIMEOUT        => 10,
          // PHP-FPM heeft geen SSL_CERT_FILE in de omgeving; geef de CA-bundle
          // expliciet mee zodat de HTTPS-call naar Cap niet op SSL-verificatie faalt.
          CURLOPT_CAINFO         => '${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt',
      ]);
      $raw      = curl_exec($ch);
      $curlErr  = curl_error($ch);
      $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
      curl_close($ch);
      $result = json_decode($raw, true);
      if (!($result['success'] ?? false)) {
          error_log("mailer: Cap siteverify faalde http=$httpCode curl=\"$curlErr\" body=" . substr((string)$raw, 0, 300));
          fail(403, "Verificatie mislukt. Probeer het opnieuw. / Verification failed. Please try again.");
      }

      // Valideer verplichte velden
      $naam    = strip_tags(trim($_POST['naam'] ?? ""));
      $email   = filter_var(trim($_POST['email'] ?? ""), FILTER_VALIDATE_EMAIL);
      $bericht = strip_tags(trim($_POST['bericht'] ?? ""));
      if (empty($naam) || !$email || empty($bericht)) {
          fail(400, "Vul alle verplichte velden in. / Please fill in all required fields.");
      }

      // Formuliersoort: bepaalt de limietbucket (contact = streng, signup = ruimer
      // voor een meet-up piek). Onbekende waarden gelden als contact.
      $kinds = json_decode('${builtins.toJSON (lib.mapAttrs (_: v: { perHour = v.perHour; perDay = v.perDay; }) cfg.limits.kinds)}', true);
      $soort = $_POST['soort'] ?? "contact";
      if (!is_string($soort) || !isset($kinds[$soort])) {
          $soort = "contact";
      }
      $meetup = preg_replace("/[^a-z0-9-]/", "", strtolower($_POST["meetup"] ?? ""));

      // Salt voor de hashes van IP en dedupe; eenmalig aangemaakt, 0400.
      $saltFile = "${cfg.stateDir}/salt";
      $salt = @file_get_contents($saltFile);
      if ($salt === false || trim($salt) === "") {
          $h = @fopen($saltFile, "x");
          if ($h !== false) {
              $salt = bin2hex(random_bytes(16));
              fwrite($h, $salt);
              fclose($h);
              @chmod($saltFile, 0400);
          } else {
              $salt = trim((string)@file_get_contents($saltFile));
          }
      }
      $salt = trim($salt);
      $ipHash = hash("sha256", $salt . ":" . ($_SERVER["REMOTE_ADDR"] ?? ""));
      $dedupe = $meetup === "" ? "" : hash("sha256", $salt . ":" . $email . ":" . $soort . ":" . $meetup);

      // Limieten: harde plafonds zodat misbruik nooit veel (SES-)mail oplevert.
      // Sliding window van 24 uur, bijgehouden in één JSON-bestand onder flock.
      $stateFile = "${cfg.stateDir}/ratelimit.json";
      $fh = fopen($stateFile, "c+");
      if ($fh === false || !flock($fh, LOCK_EX)) {
          error_log("mailer: kan $stateFile niet openen of locken");
          fail(503, "Het formulier is tijdelijk niet beschikbaar. / The form is temporarily unavailable.");
      }
      $now = time();
      $sent = json_decode(stream_get_contents($fh), true) ?: [];
      $sent = array_values(array_filter($sent, function ($e) use ($now) {
          return $e["t"] > $now - 86400;
      }));

      // Al aangemeld voor deze meet-up? Dan stil 200 zonder tweede mail.
      if ($dedupe !== "") {
          foreach ($sent as $e) {
              if (($e["d"] ?? "") === $dedupe) {
                  flock($fh, LOCK_UN);
                  fclose($fh);
                  http_response_code(200);
                  header("Location: " . ($_SERVER['HTTP_REFERER'] ?? "https://$domain/") . "?verzonden=1");
                  exit;
              }
          }
      }

      $kindDay = 0;
      $kindHour = 0;
      $ipDay = 0;
      foreach ($sent as $e) {
          if (($e["k"] ?? "contact") === $soort) {
              $kindDay++;
              if ($e["t"] > $now - 3600) {
                  $kindHour++;
              }
          }
          if (($e["ip"] ?? "") === $ipHash) {
              $ipDay++;
          }
      }
      $limits = $kinds[$soort];
      if (count($sent) >= ${toString cfg.limits.totalPerDay}
          || $kindDay >= $limits["perDay"]
          || $kindHour >= $limits["perHour"]
          || $ipDay >= ${toString cfg.limits.perIpPerDay}) {
          flock($fh, LOCK_UN);
          fclose($fh);
          error_log("mailer: limiet bereikt soort=$soort meetup=$meetup totaal=" . count($sent)
              . " soortDag=$kindDay soortUur=$kindHour ipDag=$ipDay");
          fail(429, "Er zijn op dit moment te veel berichten verstuurd. Probeer het later opnieuw. / Too many messages right now. Please try again later.");
      }
      $sent[] = ["t" => $now, "to" => $toEmail, "k" => $soort, "ip" => $ipHash, "d" => $dedupe];
      ftruncate($fh, 0);
      rewind($fh);
      fwrite($fh, json_encode($sent));
      fflush($fh);
      flock($fh, LOCK_UN);
      fclose($fh);

      // Verstuur via Postfix (lokale MTA)
      if ($soort === "signup") {
          $subject = "Signup: " . ($meetup !== "" ? $meetup : "meet-up") . " - " . $domain;
          $body    = "Signup for: " . ($meetup !== "" ? $meetup : "(unknown meet-up)") . "\n"
                   . "Name: $naam\nEmail: $email\n\n$bericht";
      } else {
          $subject = "Contact form - " . $domain;
          $body    = "Name: $naam\nEmail: $email\n\n$bericht";
      }
      $headers = implode("\r\n", [
          "From: noreply@toorren.net",
          "Reply-To: $email",
          "Content-Type: text/plain; charset=UTF-8",
      ]);
      mail($toEmail, $subject, $body, $headers);

      // Optionele Signal-melding. Alleen als het formulier het veld
      // `signalmsg` meestuurt; de nummers staan in de service (agenix), nooit
      // in het formulier. Best-effort: een fout mag de mail nooit blokkeren.
      $signalmsg = trim((string)($_POST["signalmsg"] ?? ""));
      if ($signalmsg !== "") {
          $signalLines = @file("${cfg.signalNumbersFile}", FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
          $signalSender = "";
          $signalRecipient = "";
          foreach (($signalLines ?: []) as $line) {
              if (strpos($line, "SIGNAL_SENDER=") === 0) {
                  $signalSender = trim(substr($line, strlen("SIGNAL_SENDER=")));
              } elseif (strpos($line, "SIGNAL_RECIPIENT=") === 0) {
                  $signalRecipient = trim(substr($line, strlen("SIGNAL_RECIPIENT=")));
              }
          }
          if ($signalSender !== "" && $signalRecipient !== "") {
              $signalText = $subject . "\n" . $naam . " <" . $email . ">\n\n" . $bericht;
              if (strlen($signalText) > 1500) {
                  $signalText = substr($signalText, 0, 1497) . "...";
              }
              $signalCh = curl_init("${cfg.signalApi}");
              curl_setopt_array($signalCh, [
                  CURLOPT_POST           => true,
                  CURLOPT_HTTPHEADER     => ["Content-Type: application/json"],
                  CURLOPT_POSTFIELDS     => json_encode([
                      "message"    => $signalText,
                      "number"     => $signalSender,
                      "recipients" => [$signalRecipient],
                  ]),
                  CURLOPT_RETURNTRANSFER => true,
                  CURLOPT_TIMEOUT        => 5,
              ]);
              curl_exec($signalCh);
              $signalCode = curl_getinfo($signalCh, CURLINFO_HTTP_CODE);
              $signalErr  = curl_error($signalCh);
              curl_close($signalCh);
              if ($signalCode >= 300) {
                  error_log("mailer: signal mislukt http=$signalCode curl=\"$signalErr\"");
              }
          } else {
              error_log("mailer: signalnummers niet gevonden in ${cfg.signalNumbersFile}");
          }
      }

      // Redirect terug met bevestiging
      $back = $_SERVER['HTTP_REFERER'] ?? "https://$domain/";
      header("Location: $back?verzonden=1");
      exit;
    '';
  };

in
{
  options.services.contactMailer = {
    enable = lib.mkEnableOption "contactformulier mailer via PHP-FPM en Postfix";

    recipients = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      description = "Map van domeinnaam naar ontvangst-emailadres.";
      example = lib.literalExpression ''
        { "wereldvanbegrip.nl" = "info@wereldvanbegrip.nl"; }
      '';
    };

    capBaseUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://cap.toorren.net";
      description = "Basis-URL van de self-hosted Cap CAPTCHA-server.";
    };

    capSiteKey = lib.mkOption {
      type = lib.types.str;
      description = "Cap site-key (publiek) gebruikt in de siteverify-URL.";
      example = "eaa5abea30";
    };

    capSecretFile = lib.mkOption {
      type = lib.types.str;
      description = "Pad naar het bestand met de Cap key-secret (via agenix).";
      example = "/run/secrets/cap-mailer-secret";
    };

    stateDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/mailer";
      description = "Map voor de teller van verstuurde berichten (rate limiting).";
    };

    limits = {
      totalPerDay = lib.mkOption {
        type = lib.types.ints.positive;
        default = 150;
        description = "Maximaal aantal berichten per 24 uur, alle soorten en sites samen.";
      };
      perIpPerDay = lib.mkOption {
        type = lib.types.ints.positive;
        default = 8;
        description = "Maximaal aantal berichten per IP-adres per 24 uur (IP wordt gehasht opgeslagen).";
      };
      kinds = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            perHour = lib.mkOption {
              type = lib.types.ints.positive;
              description = "Maximaal aantal berichten van deze soort per uur.";
            };
            perDay = lib.mkOption {
              type = lib.types.ints.positive;
              description = "Maximaal aantal berichten van deze soort per 24 uur.";
            };
          };
        });
        default = {
          contact = { perHour = 6; perDay = 10; };
          signup = { perHour = 30; perDay = 80; };
        };
        description = ''
          Limieten per formuliersoort (het veld `soort` in het formulier).
          Onbekende soorten vallen terug op `contact`. Het formulier van de
          wachtlijst en het contactformulier sturen geen `soort` mee; het
          meet-up-aanmeldformulier stuurt `signup`.
        '';
      };
    };

    signalApi = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:8088/v2/send";
      description = ''
        Lokale signal-cli REST API waar de optionele Signal-melding naartoe gaat.
        Wordt alleen gebruikt als het formulier een niet-leeg veld `signalmsg` meestuurt.
      '';
    };

    signalNumbersFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.age.secretsDir}/signal-numbers-mailer";
      description = ''
        Bestand met SIGNAL_SENDER= en SIGNAL_RECIPIENT= (per regel). Wordt door
        de mailer gelezen; de nummers staan dus nooit in het formulier of de repo.
      '';
    };
  };

  config = lib.mkIf cfg.enable {

    # Kopie van het signal-numbers-secret dat voor nginx leesbaar is, zodat de
    # PHP-FPM-pool de afzender/ontvanger kan lezen zonder clear_env of env-lekken.
    age.secrets.signal-numbers-mailer = {
      file = ../secrets/signal-numbers.age;
      owner = "nginx";
      group = "nginx";
      mode = "0400";
    };

    services.phpfpm.pools.mailer = {
      user = "nginx";
      group = "nginx";

      phpPackage = pkgs.php83.buildEnv {
        extensions = { enabled, all }: enabled ++ (with all; [ curl openssl ]);
        extraConfig = ''
          ; Gebruik de setgid-postdrop wrapper (NixOS), niet de rauwe store-binary:
          ; anders kan postdrop niet in de maildrop schrijven en hangt mail().
          sendmail_path = /run/wrappers/bin/sendmail -t -i
          allow_url_fopen = On
          log_errors = On
          error_log = /dev/stderr
        '';
      };

      settings = {
        "listen.owner" = "nginx";
        "listen.group" = "nginx";
        "pm" = "ondemand";
        "pm.max_children" = 5;
        "pm.process_idle_timeout" = "10s";
        # Zodat PHP error_log()-regels in journald (phpfpm-mailer) verschijnen.
        "catch_workers_output" = "yes";
      };
    };

    services.nginx = {
      commonHttpConfig = ''
        limit_req_zone $binary_remote_addr zone=contactform:10m rate=5r/m;
      '';

      virtualHosts."mailer.toorren.net" = {
        forceSSL = true;
        useACMEHost = "toorren.net";
        root = "/var/www/mailer";

        locations."= /send" = {
          extraConfig = ''
            limit_except POST { deny all; }
            limit_req zone=contactform burst=3 nodelay;
            include ${pkgs.nginx}/conf/fastcgi_params;
            fastcgi_pass unix:${config.services.phpfpm.pools.mailer.socket};
            fastcgi_param SCRIPT_FILENAME ${phpScript};
          '';
        };
      };
    };

    users.users.nginx.extraGroups = [ "keys" ];

    systemd.tmpfiles.rules = [
      "d /var/www/mailer 0755 nginx nginx -"
      "d ${cfg.stateDir} 0750 nginx nginx -"
    ];
  };
}
