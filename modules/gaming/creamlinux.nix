{ pkgs, inputs, ... }:

{
  home-manager.users.miguvt.home.packages = [
    # Pinned via flake.lock; see inputs.creamlinux-installer in flake.nix.
    # Pass the current top-level X11 packages instead of the deprecated xorg set.
    (pkgs.callPackage "${inputs.creamlinux-installer}/package.nix" {
      xorg = {
        libX11 = pkgs.libX11;
        libxcb = pkgs.libxcb;
      };
    })
  ];
}
