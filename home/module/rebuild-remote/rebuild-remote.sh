#!/usr/bin/env bash
# Deploy een NixOS-host vanaf lobos: bouwen lokaal, activeren op de doelhost
# (--target-host ... --sudo). Ondersteunt malandro en mpenzi.
#
# Gebruik: rebuild-remote <malandro|mpenzi> [switch|boot|test|dry-activate|build] [extra nixos-rebuild-args]
#
# Voor het bouwen wordt elke eigen substituter (alles behalve cache.nixos.org)
# kort getest. Is er één onbereikbaar, dan draait de build met alleen de
# bereikbare substituters; anders blijft nix bij elke store-path hangen op
# timeouts.
#
# Niet als root draaien: de ssh-sleutels komen uit de rbw-agent van de gebruiker.

set -uo pipefail

FLAKE="${REBUILD_FLAKE:-$HOME/data/git/torreirow/torreirow-nixos}"
PUBLIC_CACHE="https://cache.nixos.org"

usage() {
    echo "Gebruik: rebuild-remote <malandro|mpenzi> [switch|boot|test|dry-activate|build] [extra args]" >&2
    exit 2
}

[[ $# -ge 1 ]] || usage
[[ $EUID -ne 0 ]] || { echo "Niet als root draaien (rbw-ssh-agent ontbreekt dan)." >&2; exit 1; }

host="$1"; shift
action="switch"
if [[ ${1:-} =~ ^(switch|boot|test|dry-activate|build)$ ]]; then
    action="$1"; shift
fi

case "$host" in
    malandro)
        targets=(malandro.local)
        host_args=()
        ;;
    mpenzi)
        # Thuis via avahi, onderweg via Nebula (zie docs/mpenzi.md).
        targets=(wtoorren@mpenzi.local wtoorren@10.77.0.3)
        host_args=(--ask-sudo-password)
        ;;
    *)
        usage
        ;;
esac

# --- Doelhost kiezen -------------------------------------------------------
target=""
if [[ $action != "build" ]]; then
    for t in "${targets[@]}"; do
        if ssh -o ConnectTimeout=3 -o BatchMode=yes "$t" true 2>/dev/null; then
            target="$t"
            break
        fi
        echo "· $t niet bereikbaar via ssh"
    done
    if [[ -z $target ]]; then
        echo "Geen enkel adres van $host bereikbaar: ${targets[*]}" >&2
        exit 1
    fi
    echo "✓ doel: $target"
fi

# --- Substituters testen ---------------------------------------------------
netrc="$(nix config show netrc-file 2>/dev/null || true)"
curl_args=(-fsS -o /dev/null --max-time 3)
[[ -n $netrc && -r $netrc ]] && curl_args+=(--netrc-file "$netrc")

read -r -a configured <<<"$(nix config show substituters 2>/dev/null)"
reachable=()
dropped=0
for s in "${configured[@]}"; do
    s="${s%/}"
    if [[ $s == "$PUBLIC_CACHE" ]]; then
        continue
    fi
    if curl "${curl_args[@]}" "$s/nix-cache-info" 2>/dev/null; then
        echo "✓ substituter $s"
        reachable+=("$s")
    else
        echo "✗ substituter $s onbereikbaar, wordt overgeslagen"
        dropped=1
    fi
done
reachable+=("$PUBLIC_CACHE")

subst_args=()
if [[ $dropped -eq 1 ]]; then
    subst_args=(--option substituters "${reachable[*]}")
fi

# --- Bouwen en activeren ---------------------------------------------------
# nice/ionice: de eval draait in dit proces, niet in de (SCHED_IDLE) daemon.
cmd=(nixos-rebuild "$action" --flake "$FLAKE#$host")
[[ -n $target ]] && cmd+=(--target-host "$target" --sudo "${host_args[@]}")
cmd+=("${subst_args[@]}" "$@")

echo "→ ${cmd[*]}"
nice -n 15 ionice -c3 "${cmd[@]}" || exit $?

# --- Derivaties meekopiëren en vastzetten (vulnix) -------------------------
# --target-host kopieert alleen outputs; zonder de .drv's kan vulnix de closure
# niet herleiden (zie docs/vuln-radar.md). Een gekopieerde .drv zonder GC-root
# verdwijnt bij de volgende garbage collection, dus de toplevel-.drv wordt op
# de doelhost een GC-root; die houdt via zijn referenties alle input-.drv's vast.
if [[ $action =~ ^(switch|boot)$ ]]; then
    toplevel="$FLAKE#nixosConfigurations.$host.config.system.build.toplevel"
    gcroot="/nix/var/nix/gcroots/rebuild-remote-system-drv"
    echo "→ derivaties naar $target kopiëren en vastzetten (vulnix)"
    if drv="$(nix path-info --derivation "$toplevel")" \
        && nix copy --derivation "${subst_args[@]}" --to "ssh://$target" "$drv" \
        && ssh -t "$target" sudo ln -sfn "$drv" "$gcroot"; then
        echo "✓ $gcroot -> $drv"
    else
        echo "! derivaties kopiëren/vastzetten mislukt; vulnix valt terug op onbekend" >&2
    fi
fi
