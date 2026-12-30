{ config, lib, pkgs, ... }:

# Uitgaande systeemmail via de Postfix-relay op malandro over Nebula
# (10.77.0.1:25). Geen credentials op lobos: malandro vertrouwt alleen
# 10.77.0.2/32 als relay-client en stuurt door naar AWS SES.
{
  programs.msmtp = {
    enable = true;
    setSendmail = true;
    accounts.default = {
      host = "10.77.0.1";
      port = 25;
      tls = false;
      auth = false;
      from = "lobos@toorren.net";
    };
  };

  # auditd gebruikt het gecompileerde pad /usr/lib/sendmail voor
  # space_left_action = email; wijs dat naar de NixOS sendmail-wrapper.
  systemd.tmpfiles.rules = [
    "d /usr/lib 0755 root root -"
    "L+ /usr/lib/sendmail - - - - /run/wrappers/bin/sendmail"
  ];
}
