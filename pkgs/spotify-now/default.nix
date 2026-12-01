# spotify-now: zoek de track die je nu afspeelt (MPRIS/playerctl) in Spotify en like hem
# of zet hem op een playlist via de Spotify Web API (spogo). Zie de usage hieronder.
{ lib, writeShellApplication, spogo, playerctl, jq, fzf, coreutils, gnused }:

writeShellApplication {
  name = "spotify-now";

  runtimeInputs = [ spogo playerctl jq fzf coreutils gnused ];

  text = ''
    usage() {
      cat <<'EOF'
    Gebruik: spotify-now [commando] [zoekterm]

      (geen)            Toon de nu spelende track en de beste Spotify-match
      search [zoekterm] Toon de Spotify-zoekresultaten
      like [zoekterm]   Zoek en sla de track op in je bibliotheek
      unlike [zoekterm] Zoek en verwijder de track uit je bibliotheek
      add [zoekterm]    Zoek en voeg toe aan een playlist (interactieve keuze)
      add-to <playlist> [zoekterm]
                        Zoek en voeg toe aan die playlist (id, uri of url)

    Zonder zoekterm wordt "artiest titel" van de spelende track gebruikt.
    Speler: strawberry als die speelt, anders de eerste MPRIS-speler.
    Overschrijven met SPOTIFY_NOW_PLAYER=<naam>.

    Eenmalig inloggen: spogo auth import --browser firefox
                   of: spogo auth oauth login --client-id <spotify-client-id>
    EOF
    }

    player="''${SPOTIFY_NOW_PLAYER:-}"
    if [ -z "$player" ]; then
      players=$(playerctl -l 2>/dev/null || true)
      if grep -qx 'strawberry' <<<"$players"; then
        player=strawberry
      elif [ -n "$players" ]; then
        player=$(head -n1 <<<"$players")
      else
        echo "spotify-now: geen actieve MPRIS-speler gevonden (playerctl -l is leeg)" >&2
        exit 1
      fi
    fi

    current_query() {
      query=$(playerctl -p "$player" metadata --format '{{artist}} {{title}}' 2>/dev/null || true)
      if [ -z "$query" ]; then
        echo "spotify-now: $player geeft geen artiest/titel" >&2
        exit 1
      fi
      printf '%s' "$query"
    }

    # Zoekt tracks en laat de gebruiker kiezen. Zet track_uri en track_label.
    select_track() {
      if ! results=$(spogo search track "$1" --json --limit 10); then
        echo "spotify-now: zoeken mislukt (auth verlopen? spogo auth status)" >&2
        exit 1
      fi
      rows=$(jq -r '
        .items[] | . as $t |
        [ ($t.uri // ""),
          (((($t.artists // []) | map(if type == "object" then (.name // "") else . end)) | join(", "))),
          ($t.name // $t.title // "") ] | @tsv' <<<"$results")

      if [ -z "$rows" ]; then
        echo "spotify-now: geen resultaten voor: $1" >&2
        exit 1
      fi

      if [ "$(wc -l <<<"$rows")" -eq 1 ]; then
        chosen="$rows"
      elif [ -t 0 ] && [ -t 1 ]; then
        chosen=$(printf '%s\n' "$rows" | fzf --delimiter='\t' --with-nth=2,3 \
          --prompt='Spotify > ' --height=50%) || exit 130
      else
        chosen=$(head -n1 <<<"$rows")
      fi

      [ -n "$chosen" ] || exit 130
      track_uri=$(cut -f1 <<<"$chosen")
      track_label=$(cut -f2,3 <<<"$chosen" | sed 's/\t/ - /')
    }

    # Laat de gebruiker een playlist kiezen. Zet playlist_id en playlist_label.
    select_playlist() {
      if ! lists=$(spogo library playlists list --json --limit 50); then
        echo "spotify-now: playlists ophalen mislukt (auth verlopen? spogo auth status)" >&2
        exit 1
      fi
      rows=$(jq -r '
        .items[] | . as $p |
        [ ($p.id // $p.uri // ""),
          ($p.name // $p.title // "") ] | @tsv' <<<"$lists")

      if [ -z "$rows" ]; then
        echo "spotify-now: je bibliotheek heeft geen playlists" >&2
        exit 1
      fi

      chosen=$(printf '%s\n' "$rows" | fzf --delimiter='\t' --with-nth=2 \
        --prompt='Playlist > ' --height=50%) || exit 130
      [ -n "$chosen" ] || exit 130
      playlist_id=$(cut -f1 <<<"$chosen")
      playlist_label=$(cut -f2 <<<"$chosen")
    }

    # Spotify's Web API geeft bij like/playlist-mutaties soms 429 met een retry-after hint.
    # spogo exit dan met 0 maar print "api error"; daarom op output controleren en herhalen.
    spogo_mutate() {
      attempt=0
      while [ "$attempt" -lt 4 ]; do
        attempt=$((attempt + 1))
        # Niet `out=$(...)` los: met set -e stopt de shell dan meteen bij een non-zero exit.
        rc=0
        out=$("$@" 2>&1) || rc=$?
        if [ "$rc" -eq 0 ] && ! grep -qi 'api error' <<<"$out"; then
          return 0
        fi
        hint=$(sed -n 's/.*retry-after hint \([0-9][0-9]*\)s.*/\1/p' <<<"$out")
        if [ -n "$hint" ] && [ "$attempt" -lt 4 ]; then
          echo "Spotify rate limit; opnieuw over ''${hint}s (poging $attempt/4)..." >&2
          sleep "$hint"
          continue
        fi
        echo "$out" >&2
        return 1
      done
    }

    cmd="''${1:-show}"
    if [ $# -gt 0 ]; then
      shift
    fi

    case "$cmd" in
      show|status)
        echo "$player: $(current_query)"
        select_track "$(current_query)"
        echo "beste match: $track_label"
        echo "  $track_uri"
        ;;
      search)
        select_track "''${*:-$(current_query)}"
        echo "$track_label"
        echo "  $track_uri"
        ;;
      like)
        select_track "''${*:-$(current_query)}"
        spogo_mutate spogo library tracks add "$track_uri"
        echo "opgeslagen: $track_label"
        ;;
      unlike)
        select_track "''${*:-$(current_query)}"
        spogo_mutate spogo library tracks remove "$track_uri"
        echo "verwijderd uit bibliotheek: $track_label"
        ;;
      add)
        select_track "''${*:-$(current_query)}"
        select_playlist
        spogo_mutate spogo playlist add "$playlist_id" "$track_uri"
        echo "toegevoegd aan $playlist_label: $track_label"
        ;;
      add-to)
        if [ $# -eq 0 ]; then
          echo "spotify-now: add-to verwacht een playlist" >&2
          usage >&2
          exit 2
        fi
        playlist_id=$1
        shift
        select_track "''${*:-$(current_query)}"
        spogo_mutate spogo playlist add "$playlist_id" "$track_uri"
        echo "toegevoegd aan $playlist_id: $track_label"
        ;;
      -h|--help|help)
        usage
        ;;
      *)
        echo "spotify-now: onbekend commando: $cmd" >&2
        usage >&2
        exit 2
        ;;
    esac
  '';

  meta = {
    description = "Zoek de spelende track in Spotify en like of playlist hem via spogo";
    mainProgram = "spotify-now";
  };
}
