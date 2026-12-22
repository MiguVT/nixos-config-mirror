{ config, pkgs, ... }:

let
  etcHelper =
    name: target:
    pkgs.writeShellScript name ''
      exec ${target} "$@"
    '';
in
{
  # VODKA hardcodes FHS helper paths in its prebuilt launcher; expose the
  # replacements that pkgs/vodka.nix patches in under short /etc names.
  # Wrappers preserve argv[0] semantics (coreutils is a multicall binary).
  environment.etc = {
    "bash".source = etcHelper "bash" "${pkgs.bash}/bin/bash";
    "realpath-vdk".source = etcHelper "realpath-vdk" "${pkgs.coreutils}/bin/realpath";
    "xdg-open-vdk".source = etcHelper "xdg-open-vdk" "${pkgs.xdg-utils}/bin/xdg-open";
    "nvidia-smi-vdk".source =
      etcHelper "nvidia-smi-vdk" "${config.hardware.nvidia.package.bin}/bin/nvidia-smi";
  };

  # VODKA (Xbox Series compatibility layer and desktop launcher). Not packaged
  # in nixpkgs; see pkgs/vodka.nix. Runs the Windows runtime through Proton via
  # umu-launcher (modules/gaming/steam.nix).
  home-manager.users.miguvt.home.packages = [
    (pkgs.callPackage ../../pkgs/vodka.nix { })
  ];
}
