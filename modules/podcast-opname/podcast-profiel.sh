# podcast-profiel aan|uit|status|toggle: blokkeert tijdens een podcastopname
# slaapstand, schermvergrendeling en scherm-uit via KDE's eigen inhibit-mechanisme.
# De systeemservice podcast-profiel.service draait daarvoor `kde-inhibit ... sleep infinity`.

unit=podcast-profiel.service

say() {
  notify-send -a Podcast -i audio-input-microphone "Podcastprofiel" "$1" 2>/dev/null || true
}

active() {
  systemctl --user is-active --quiet "$unit"
}

enable() {
  if active; then
    echo "podcast-profiel: staat al aan"
    return 0
  fi
  if ! systemctl --user start "$unit"; then
    echo "podcast-profiel: kon niet aan" >&2
    say "Kon niet aanzetten; zie journalctl --user -u $unit."
    return 1
  fi
  say "Aan: scherm en slaapstand blijven aan."
  echo "podcast-profiel: aan"
}

disable() {
  if ! active; then
    echo "podcast-profiel: staat al uit"
    return 0
  fi
  if ! systemctl --user stop "$unit"; then
    echo "podcast-profiel: kon niet uit" >&2
    say "Kon niet uitzetten; zie journalctl --user -u $unit."
    return 1
  fi
  say "Uit: het normale energiebeheer geldt weer."
  echo "podcast-profiel: uit"
}

case "${1:-toggle}" in
  aan|enable|on) enable ;;
  uit|disable|off) disable ;;
  toggle)
    if active; then disable; else enable; fi
    ;;
  status)
    if active; then
      echo "podcast-profiel: aan"
    else
      echo "podcast-profiel: uit"
    fi
    ;;
  *)
    echo "gebruik: podcast-profiel aan|uit|status|toggle" >&2
    exit 2
    ;;
esac
