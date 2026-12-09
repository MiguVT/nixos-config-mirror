{ pkgs, ... }:

let
  edid = pkgs.runCommand "valve-index-edid" { } ''
    mkdir -p $out/lib/firmware/edid
    cp ${./valve-index-hmd.bin} $out/lib/firmware/edid/valve-index-hmd.bin
  '';
in
{
  # The Index serves its EDID once per power cycle. After a link teardown it
  # returns a fake 640x480 EDID with non-desktop=0, and only a headset power
  # cycle recovers it. Feed the kernel a captured healthy EDID instead, so it
  # never consults the broken EEPROM and the DRM quirk keeps the connector
  # non-desktop for Monado instead of exposing it as a desktop monitor.
  hardware.firmware = [ edid ];
  boot.initrd.extraFirmwarePaths = [ "edid/valve-index-hmd.bin" ];

  boot.kernelParams = [
    "drm.edid_firmware=DP-1:edid/valve-index-hmd.bin"
    "video=DP-1:e"
    # Keep the Index audio interface from waking the machine from suspend.
    "usbcore.quirks=28de:2613:j"
  ];
}
