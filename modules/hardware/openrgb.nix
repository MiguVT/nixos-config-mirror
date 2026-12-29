{ lib, pkgs, ... }:

let
  openrgb = lib.getExe pkgs.openrgb;
in
{
  services.hardware.openrgb.enable = true;

  # Turn the lights off while suspended so the case looks powered down, then
  # reload the colors that were active before sleep once the system wakes.
  # The OpenRGB SDK server runs as root and the CLI talks to it on loopback,
  # so the saved profile lives in root's config.
  systemd.services.openrgb-sleep = {
    description = "Turn off RGB during system sleep and restore it afterwards";
    wantedBy = [ "sleep.target" ];
    before = [ "sleep.target" ];
    unitConfig.StopWhenUnneeded = true;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "openrgb-sleep-off" ''
        set -e
        ${openrgb} --save-profile suspend-backup
        ${openrgb} --mode static --color 000000
      '';
      ExecStop = "${openrgb} --profile suspend-backup";
    };
  };
}
