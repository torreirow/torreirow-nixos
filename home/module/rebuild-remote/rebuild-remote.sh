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
nice -n 15 ionice -c3 "${cmd[@]}"
rc=$?

# --- Inventaris voor vuln-radar op malandro -------------------------------
# --target-host kopieert alleen outputs. Vulnix heeft de .drv-closure nodig, en
# die staat na de build alleen op lobos. Daarom gaat de closure van élke host
# naar malandro (niet naar de doelhost) en wordt daar een GC-root in
# /nix/var/nix/gcroots/vuln-radar/<host>. vulnix-json.service scant per root
# dagelijks; hier wordt hij direct op de achtergrond gestart. Zie docs/vuln-radar.md.
VULN_HOST="${VULN_HOST:-malandro.local}"
# Alleen als de doelhost echt op dit systeem staat: nixos-rebuild meldt ook een
# fout als het systeem wel is geactiveerd maar één unit faalt (status 4).
deployed=0
if [[ $action =~ ^(switch|boot)$ ]]; then
    case "$action" in
        switch) live_link=/run/current-system ;;
        boot)   live_link=/nix/var/nix/profiles/system ;;
    esac
    want="$(nix eval --raw "$FLAKE#nixosConfigurations.$host.config.system.build.toplevel.outPath" 2>/dev/null)"
    # tail: malandro print een banner op stdout bij elke ssh-sessie.
    have="$(ssh "$target" readlink -f "$live_link" 2>/dev/null | tail -n1)"
    if [[ -n $want && $want == "$have" ]]; then
        deployed=1
        [[ $rc -eq 0 ]] || echo "! nixos-rebuild gaf exit $rc, maar $target staat op het nieuwe systeem"
    fi
fi

if [[ $deployed -eq 1 ]]; then
    toplevel="$FLAKE#nixosConfigurations.$host.config.system.build.toplevel"
    drv="$(nix path-info --derivation "$toplevel" 2>/dev/null || true)"
    gcroot="/nix/var/nix/gcroots/vuln-radar/$host"
    echo "→ inventaris van $host naar $VULN_HOST (vuln-radar)"
    if [[ -n $drv ]] \
        && nix copy --derivation "${subst_args[@]}" --to "ssh://$VULN_HOST" "$drv" \
        && ssh "$VULN_HOST" sudo ln -sfn "$drv" "$gcroot" \
        && ssh "$VULN_HOST" sudo systemctl start --no-block vulnix-json.service; then
        echo "✓ $VULN_HOST:$gcroot -> $drv (vulnix-scan gestart)"
    else
        echo "! inventaris naar $VULN_HOST mislukt; vuln-radar houdt de vorige scan van $host" >&2
    fi

    # Alleen na switch: de unitcheck leest /etc van de draaiende generatie.
    # Hosts met vulnflow krijgen de drv-closure voor hun lokale vulnix-scan.
    if [[ $action == switch && -n $drv ]] \
        && ssh "$target" 'test -e /etc/systemd/system/vulnflow-scan.service' >/dev/null 2>&1; then
        echo "→ drv-closure van $host naar $target (vulnflow)"
        if nix copy --derivation "${subst_args[@]}" --to "ssh://$target" "$drv"; then
            echo "✓ vulnflow: drv-closure op $target aanwezig"
        else
            echo "! drv-closure naar $target kopiëren mislukt; lokale vulnix-scan kan falen" >&2
        fi
    fi
fi

exit $rc
