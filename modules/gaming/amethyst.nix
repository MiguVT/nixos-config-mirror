{ pkgs, ... }:

{
  home-manager.users.miguvt.home.packages = [
    pkgs.amethyst-mod-manager
  ];
}
