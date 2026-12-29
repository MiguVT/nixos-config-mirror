{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  marmalade = pkgs.callPackage ../../pkgs/marmalade.nix { };
  marmaladeDesktopItem = pkgs.makeDesktopItem {
    name = "marmalade";
    desktopName = "Marmalade";
    exec = "marmalade";
    categories = [ "AudioVideo" ];
  };

  # OBS profile must exist in ~/.config/obs-studio/basic/profiles with the same name.
  obsProfile =
    profile:
    pkgs.makeDesktopItem {
      name = "obs-${lib.toLower profile}";
      desktopName = "OBS (${profile})";
      exec = ''obs --profile "${profile}"'';
      icon = "com.obsproject.Studio";
      categories = [
        "AudioVideo"
        "Video"
      ];
    };
in
{
  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;

    package = pkgs.obs-studio.override {
      cudaSupport = true;
    };

    plugins = with pkgs.obs-studio-plugins; [
      obs-pipewire-audio-capture
      obs-backgroundremoval
      obs-vkcapture
      obs-gstreamer
      (pkgs.callPackage ../../pkgs/obs-pwvideo.nix { })
    ];
  };

  environment.systemPackages = with pkgs; [
    v4l-utils
    ffmpeg
  ];

  home-manager.users.miguvt.home.packages = [
    pkgs.losslesscut
    inputs.spout2pw.packages.${pkgs.stdenv.hostPlatform.system}.spout2pw
    marmalade
    marmaladeDesktopItem
    (obsProfile "MediaMTX")
    (obsProfile "Streaming")
  ];

  # Grant the logged-in desktop user access to Elgato Stream Deck (USB + HID)
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTRS{idVendor}=="0fd9", TAG+="uaccess"
    KERNEL=="hidraw*", ATTRS{idVendor}=="0fd9", TAG+="uaccess"
  '';

  # OpenDeck — Stream Deck controller (Elgato plugin ecosystem)
  services.flatpak.packages = [ "me.amankhanna.opendeck" ];
}
