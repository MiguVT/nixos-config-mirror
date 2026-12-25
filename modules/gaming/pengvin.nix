{ pkgs, inputs, ... }:

let
  pengvin = inputs.pengvin.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  home-manager.users.miguvt.home.packages = [
    # Pinned via flake.lock; see inputs.pengvin in flake.nix.
    # PengVIn dlopens libnvidia-ngx.so.1 by soname; on NixOS the NVIDIA
    # driver libraries live under /run/opengl-driver/lib.
    (pkgs.writeShellScriptBin "pengvin" ''
      export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      exec ${pengvin}/bin/pengvin "$@"
    '')
  ];
}
