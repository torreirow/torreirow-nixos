{ unstable, pkgs, lib, ... }: {
    programs.opencode = {
      enable = true;
      # opencode-mem gebruikt onnxruntime-node; dat heeft libstdc++ nodig in LD_LIBRARY_PATH
      package = pkgs.symlinkJoin {
        name = "opencode-with-libstdc++";
        paths = [ unstable.opencode ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/opencode \
            --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib ]}
        '';
      };
      agents = { };
      context = ./codevibing/global-rules.md;
      commands = (import ./codevibing/_cc-commands.nix) // {
        i-have-adhd = ./codevibing/i-have-adhd-command.md;
      };
      settings = {
        share = "manual";
        update = "notify";
        permissions = [
          { action = "read"; resource = "*.env"; effect = "allow"; }
          { action = "read"; resource = "*.env.*"; effect = "allow"; }
        ];
        plugins = [
          "@tarquinen/opencode-dcp@latest"
          "opencode-snip@latest"
          "opencode-mem@latest"
        ];
        providers = {
          anthropic = {
            settings = {
              baseURL = "https://api.anthropic.com/v1";
            };
          };
        };
        # Vikunja-MCP voor de skill vikunja-afspraak. Het token staat buiten de
        # nix-store in ~/.config/opencode/vikunja-token (eenmalig zelf aanmaken).
        mcp.servers.vikunja = {
          type = "remote";
          url = "https://tasks.toorren.net/api/v2/mcp";
          headers.Authorization = "Bearer {file:~/.config/opencode/vikunja-token}";
          # "auto" probeert eerst MCP 2026-07-28; Vikunja kent dat niet, wat per
          # verbinding ~30s kost (subscriptions/listen ack timed out) vóór de fallback.
          protocol = "legacy";
        };
        # LinnyTRW: het notitieboek (linny-mcp op malandro) rechtstreeks over
        # nebula -- malandro's nebula-interface is een trusted interface, dus
        # geen ssh-tunnel en geen rbw-afhankelijkheid meer. Het `claude-web`-token
        # (read:*,write:*, uit Vaultwarden) staat buiten de nix-store in
        # ~/.config/opencode/linny-token. Zie docs/linny-mcp.md.
        mcp.servers.linny = {
          type = "remote";
          url = "http://10.77.0.1:8096/mcp";
          headers.Authorization = "Bearer {file:~/.config/opencode/linny-token}";
        };
        compaction = {
          auto = true;
          keep = { tokens = 15000; };
          buffer = 16000;
        };
      };
      themes = { };
    };
    # V2 leest TUI-instellingen uit cli.json (home-manager genereert alleen V1 tui.json)
    xdg.configFile."opencode/cli.json" = {
      force = true;
      text = ''
        {
          "$schema": "https://opencode.ai/v2/cli.json",
          "theme": {
            "name": "opencode"
          }
        }
      '';
    };
    # embeddingUseTaskPrefixes: 3.x zet dit standaard aan; de shards uit 2.x zijn zonder prefixes
    # gemaakt en hebben geen fingerprint, dus 3.x weigert dan elke write ("embedding config
    # mismatch", sinds de auto-update van @latest op 2026-12-07). Uit = oude vectors blijven geldig,
    # geen re-embed nodig.
    xdg.configFile."opencode/opencode-mem.jsonc".text = ''
      {
        "opencodeProvider": "opencode-go",
        "opencodeModel": "inherit",
        "embeddingUseTaskPrefixes": false
      }
    '';
    xdg.configFile."opencode/dcp.jsonc".text = ''
      {
        "$schema": "https://raw.githubusercontent.com/Opencode-DCP/opencode-dynamic-context-pruning/master/dcp.schema.json",
        "compress": {
          "minContextLimit": "40%",
          "maxContextLimit": "75%",
          "permission": "allow"
        },
        "strategies": {
          "deduplication": { "enabled": true },
          "purgeErrors": { "enabled": true, "turns": 4 }
        }
      }
    '';
    xdg.configFile."opencode/skills/i-have-adhd/SKILL.md".source = ./codevibing/skills/i-have-adhd/SKILL.md;
    # Zelfde bestand als de Claude Code-skill; de tekst is omgevingsonafhankelijk.
    xdg.configFile."opencode/skills/vikunja-afspraak/SKILL.md".source = ./codevibing/skills/vikunja-afspraak/SKILL.md;
    xdg.configFile."opencode/plugins/rtk.js".source = ./codevibing/opencode-rtk-plugin.js;
}
