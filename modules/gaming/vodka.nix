{ pkgs, ... }:

{
  # VODKA (Xbox Series compatibility layer and desktop launcher). Not packaged
  # in nixpkgs; see pkgs/vodka.nix. Runs the Windows runtime through Proton via
  # umu-launcher (modules/gaming/steam.nix).
  home-manager.users.miguvt.home.packages = [
    (pkgs.callPackage ../../pkgs/vodka.nix { })
  ];
}
