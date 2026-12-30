#!/bin/sh
# Offline stub-PATH-test voor rebuild-remote: geen nix, ssh of netwerk nodig.
set -eu

script="${1:?pad naar rebuild-remote.sh ontbreekt}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

stubbin="$work/bin"
flake="$work/flake"
want_system="/nix/store/00000000000000000000000000000000-nixos-system-mpenzi-test"
want_drv="/nix/store/11111111111111111111111111111111-nixos-system-mpenzi-test.drv"
copylog="$work/nix-copy.log"
deploylog="$work/deploy.log"
outlog="$work/out.log"
mkdir -p "$stubbin" "$flake"
: > "$copylog"
: > "$deploylog"

cat > "$stubbin/nix" <<'EOF'
#!/bin/sh
set -eu
case "${1:-} ${2:-}" in
  "config show")
    case "${3:-}" in
      netrc-file) echo "/nonexistent-netrc" ;;
      substituters) echo "https://cache.nixos.org" ;;
      *) exit 0 ;;
    esac
    ;;
  "eval --raw") echo "${WANT_SYSTEM:?}" ;;
  "path-info --derivation") echo "${WANT_DRV:?}" ;;
  "copy --derivation")
    shift 2
    target=""
    while [ "$#" -gt 0 ]; do
      if [ "$1" = "--to" ]; then
        shift
        target="$1"
      fi
      shift
    done
    echo "$target" >> "${NIX_COPY_LOG:?}"
    if [ "$target" = "${FAIL_TARGET:-}" ]; then
      exit 1
    fi
    ;;
  *)
    echo "onverwachte nix-aanroep: $*" >&2
    exit 1
    ;;
esac
EOF

cat > "$stubbin/nixos-rebuild" <<'EOF'
#!/bin/sh
echo "$*" >> "${DEPLOY_LOG:?}"
exit "${DEPLOY_RC:-0}"
EOF

cat > "$stubbin/ssh" <<'EOF'
#!/bin/sh
set -eu
while [ "$#" -gt 0 ]; do
  case "${1:-}" in
    -o) shift 2 ;;
    -*) shift ;;
    *) break ;;
  esac
done
target="${1:?}"
shift
cmd="$*"
case "$cmd" in
  true) exit 0 ;;
  *"readlink -f /run/current-system"*) echo "${WANT_SYSTEM:?}"; exit 0 ;;
  *"readlink -f /nix/var/nix/profiles/system"*) echo "${WANT_SYSTEM:?}"; exit 0 ;;
  "test -e /etc/systemd/system/vulnflow-scan.service")
    [ "${HAS_VULNFLOW:-0}" = "1" ] && exit 0 || exit 1
    ;;
  *"ln -sfn"*|*"systemctl start"*) exit 0 ;;
  *)
    echo "onverwachte ssh-aanroep: $target :: $cmd" >&2
    exit 1
    ;;
esac
EOF

cat > "$stubbin/nice" <<'EOF'
#!/bin/sh
if [ "${1:-}" = "-n" ]; then shift 2; fi
exec "$@"
EOF

cat > "$stubbin/ionice" <<'EOF'
#!/bin/sh
case "${1:-}" in
  -c3) shift ;;
  -c) shift 2 ;;
esac
exec "$@"
EOF

chmod +x "$stubbin"/*

run_rebuild() {
  env PATH="$stubbin:$PATH" \
    REBUILD_FLAKE="$flake" \
    WANT_SYSTEM="$want_system" \
    WANT_DRV="$want_drv" \
    NIX_COPY_LOG="$copylog" \
    DEPLOY_LOG="$deploylog" \
    "$@" bash "$script" mpenzi switch > "$outlog" 2>&1
}

reset_logs() {
  : > "$copylog"
  : > "$deploylog"
  : > "$outlog"
}

# 1. Host met vulnflow: drv-closure wordt naar de doelhost gekopieerd.
reset_logs
run_rebuild HAS_VULNFLOW=1
grep -qx "ssh://wtoorren@mpenzi.local" "$copylog"
grep -q "vulnflow: drv-closure op wtoorren@mpenzi.local aanwezig" "$outlog"

# 2. Host zonder vulnflow: geen extra kopie naar de doelhost.
reset_logs
run_rebuild HAS_VULNFLOW=0
if grep -qx "ssh://wtoorren@mpenzi.local" "$copylog"; then
  echo "onverwachte drv-kopie naar host zonder vulnflow" >&2
  exit 1
fi
if grep -q "vulnflow: drv-closure" "$outlog"; then
  echo "onverwachte vulnflow-melding voor host zonder vulnflow" >&2
  exit 1
fi

# 3. Mislukken van de drv-kopie geeft alleen een waarschuwing en verandert de exitcode niet.
reset_logs
run_rebuild HAS_VULNFLOW=1 FAIL_TARGET="ssh://wtoorren@mpenzi.local"
if grep -q "vulnflow: drv-closure op" "$outlog"; then
  echo "onverwachte succesmelding bij mislukte kopie" >&2
  exit 1
fi
grep -q "drv-closure naar wtoorren@mpenzi.local kopiëren mislukt" "$outlog"

# 4. Bij boot geen drv-kopie naar de doelhost.
reset_logs
env PATH="$stubbin:$PATH" \
  REBUILD_FLAKE="$flake" \
  WANT_SYSTEM="$want_system" \
  WANT_DRV="$want_drv" \
  NIX_COPY_LOG="$copylog" \
  DEPLOY_LOG="$deploylog" \
  HAS_VULNFLOW=1 \
  bash "$script" mpenzi boot > "$outlog" 2>&1
if grep -qx "ssh://wtoorren@mpenzi.local" "$copylog"; then
  echo "onverwachte drv-kopie bij boot" >&2
  exit 1
fi

echo "rebuild-remote-test: alle scenario's geslaagd"
