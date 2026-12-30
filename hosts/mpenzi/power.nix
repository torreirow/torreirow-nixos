# Slaapstand op de IdeaPad 5 14ARE05 (BIOS DTCN24WW, alleen s2idle).
#
# Wekken kan met toets, touchpad, deksel of de aan/uit-knop. Maar udev laadt naast `button` ook
# `tiny_power_button` (alias acpi*:LNXPWRBN:*), en die stuurt bij elke druk zelf SIGRTMIN+4 naar
# PID 1: poweroff, buiten logind en Plasma om, dus ook bij de wek-druk. Het uitzetten bleef dan
# hangen op de bevroren sessies. Gezien op 2026-11-05 (SIGRTMIN+4 vlak na "PM: suspend entry", geen logind-melding).
#
# Zonder tiny_power_button is de knop een gewone toets (KEY_POWER) voor logind/Plasma; logind
# negeert hem vlak na het wekken (HoldoffTimeoutSec).
{ pkgs, ... }:

{
  boot.blacklistedKernelModules = [ "tiny_power_button" ];

  # Hibernate ("Slaapstand naar schijf"): het image komt op de swap (LUKS, in de initrd
  # ontgrendeld). systemd-initrd vindt het ook via de EFI-variabele HibernateLocation, maar met
  # resume= hangt het hervatten daar niet van af.
  boot.resumeDevice = "/dev/mapper/luks-ef7880b0-64cd-4dbb-8fa8-56faceca9e77";

  # Eenmalig de tijdelijke energie-instellingen van Maaike terugzetten naar de
  # Plasma/defaults. De podcast-opname gebruikte "nooit in slaapstand" voor zowel batterij als
  # lader; daarvoor is nu het aparte podcastprofiel (modules/podcast-opname). Bewaar het oude
  # bestand als .bak-<datum>, zodat een eerdere keuze terug te halen is.
  system.activationScripts.mpenzi-power-defaults = {
    deps = [ "users" ];
    text = ''
      marker=/var/lib/.mpenzi-power-defaults-reset
      if [[ ! -e "$marker" ]]; then
        home=/home/maaike
        stamp=$(${pkgs.coreutils}/bin/date +%Y%m%d-%H%M%S)
        for name in powermanagementprofilesrc powerdevilrc; do
          cfg="$home/.config/$name"
          if [[ -e "$cfg" || -L "$cfg" ]]; then
            ${pkgs.coreutils}/bin/mv "$cfg" "$cfg.bak-$stamp"
          fi
        done
        ${pkgs.coreutils}/bin/touch "$marker"

        # Plasma leest deze bestanden bij het starten van PowerDevil; herstart de gebruikersdienst
        # als Maaike is ingelogd, zodat de defaults direct actief zijn.
        uid=$(${pkgs.coreutils}/bin/id -u maaike)
        runtime=/run/user/$uid
        if [[ -S "$runtime/bus" ]]; then
          ${pkgs.util-linux}/bin/runuser -u maaike -- ${pkgs.coreutils}/bin/env XDG_RUNTIME_DIR="$runtime" DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus" ${pkgs.systemd}/bin/systemctl --user restart plasma-powerdevil.service || true
        fi
      fi
    '';
  };
}
