{ pkgs, ... }:

{
  home-manager.users.miguvt.home.packages = with pkgs; [
    pkgs.haruna
    pkgs.sone
    pkgs.persepolis
  ];
}
