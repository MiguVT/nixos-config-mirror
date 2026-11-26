{
  inputs,
  pkgs,
  ...
}:

let
  sone = inputs.sone.packages.${pkgs.stdenv.hostPlatform.system}.sone.overrideAttrs (old: {
    pnpmDeps = old.pnpmDeps.overrideAttrs (_: {
      outputHash = "sha256-zaX+fsEWaNmgL2Ib3LG5+k2AYbJO/QexXnOtQeHaCDk=";
    });
  });
in
{
  home-manager.users.miguvt.home.packages = with pkgs; [
    pkgs.haruna
    sone
    pkgs.persepolis
  ];
}
