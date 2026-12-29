{
  lib,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix

    # Hardware
    ./modules/hardware/bluetooth.nix
    ./modules/hardware/cpu.nix
    ./modules/hardware/lg4ff.nix
    ./modules/hardware/madmouse.nix
    ./modules/hardware/nvidia.nix
    ./modules/hardware/openrgb.nix
    ./modules/hardware/printer.nix
    ./modules/hardware/razer.nix
    ./modules/hardware/storage.nix
    ./modules/hardware/valve-index.nix

    # Gaming
    ./modules/gaming/amethyst.nix
    ./modules/gaming/aurora.nix
    ./modules/gaming/creamlinux.nix
    ./modules/gaming/games.nix
    ./modules/gaming/larp-launcher.nix
    ./modules/gaming/launchers.nix
    ./modules/gaming/macos.nix
    ./modules/gaming/minecraft.nix
    ./modules/gaming/pengvin.nix
    ./modules/gaming/roblox.nix
    ./modules/gaming/steam.nix
    ./modules/gaming/sunshine.nix
    ./modules/gaming/tools.nix
    ./modules/gaming/vrcnext.nix
    ./modules/gaming/vrcx0.nix
    ./modules/gaming/vr.nix
    # Disabled: upstream skuza-oss/vodka is blocked on GitHub (DMCA), so the
    # icon and release tarball cannot be fetched. Re-enable when a fork or
    # mirror exists.
    # ./modules/gaming/vodka.nix
    ./modules/gaming/waydroid.nix
    ./modules/gaming/xbox.nix

    # System
    ./modules/system/audio.nix
    ./modules/system/building.nix
    ./modules/system/display.nix
    ./modules/system/eac.nix
    ./modules/system/firewall.nix
    ./modules/system/forgejo.nix
    ./modules/system/limine.nix
    ./modules/system/locale.nix
    ./modules/system/maintenance.nix
    ./modules/system/mullvad.nix
    ./modules/system/nix.nix
    ./modules/system/nix-ld.nix
    ./modules/system/scx.nix
    ./modules/system/secureboot.nix
    ./modules/system/sops.nix
    ./modules/system/zram.nix

    # Applications
    ./modules/apps/ai.nix
    ./modules/apps/alcom.nix
    ./modules/apps/archisteamfarm.nix
    ./modules/apps/archive.nix
    ./modules/apps/audio.nix
    ./modules/apps/davinci.nix
    ./modules/apps/bitwarden.nix
    ./modules/apps/chat.nix
    ./modules/apps/chromium.nix
    ./modules/apps/cli.nix
    ./modules/apps/dev.nix
    ./modules/apps/dolphin.nix
    ./modules/apps/editor.nix
    ./modules/apps/firefox.nix
    ./modules/apps/flatpak.nix
    ./modules/apps/fun.nix
    ./modules/apps/git.nix
    ./modules/apps/graphics.nix
    ./modules/apps/isoimagewriter.nix
    ./modules/apps/launcher.nix
    ./modules/apps/maps.nix
    ./modules/apps/media.nix
    ./modules/apps/monero.nix
    ./modules/apps/office.nix
    ./modules/apps/phone.nix
    ./modules/apps/streaming.nix
    ./modules/apps/terminal.nix
    ./modules/apps/thunderbird.nix
    ./modules/apps/tor.nix
    ./modules/apps/virt-manager.nix
    ./modules/apps/virt-viewer.nix
  ];

  nixpkgs.config.allowUnfreePredicate =
    pkg:
    let
      name = lib.getName pkg;
    in
    lib.elem name [
      "nvidia-x11"
      "nvidia-settings"
      "nvidia-persistenced"
      "steam"
      "steam-original"
      "steam-run"
      "steam-unwrapped"
      "steam-with-millennium"
      "unityhub"
      "corefonts"
      "vista-fonts"
      "sm64coopdx"
      "baserom.us.z64"
      "cccl"
      "davinci-resolve-studio"
      "cuda_cudart"
      "cuda_nvcc"
      "cuda_nvml_dev"
      "libnvvm"
      "cuda_crt"
      "ookla-speedtest"
      "libcublas"
      "cuda_nvrtc"
      "hytale-launcher"
      "rpcs3"
      "libsciter"
    ];

  # Accept NVIDIA's driver licence (the vendor EAC path also uses it).
  nixpkgs.config.nvidia.acceptLicense = true;

  networking.hostName = "nixos";
  networking.networkmanager.enable = true;

  users.users."miguvt" = {
    isNormalUser = true;
    description = "MiguVT";
    extraGroups = [
      "networkmanager"
      "wheel"
      "uinput"
    ];
  };

  system.stateVersion = "26.05";
}
