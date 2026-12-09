{ pkgs, inputs, ... }:

{
  home-manager.users.miguvt.home.packages = [
    # Pinned via flake.lock; see inputs.larp-launcher in flake.nix.
    # Runs through Proton via umu-launcher (modules/gaming/steam.nix).
    inputs.larp-launcher.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
