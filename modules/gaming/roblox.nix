{ pkgs, inputs, ... }:

let
  # Local Roblox Executor MCP checkout; built from source inside the repo.
  robloxMcpRoot = "/mnt/data/OwnCloud/Projects/bobloxcripting/mcp";

  # Packaged so autoPatchelfHook can patch the prebuilt ELF interpreter and libs.
  tovek = pkgs.callPackage ../../pkgs/tovek.nix { };
in
{
  services.flatpak.packages = [
    "org.vinegarhq.Sober"
    # Reuses the Roblox Android build downloaded by Sober; ships no Roblox code itself.
    {
      appId = "io.github.luohoa97.Cordial";
      origin = "cordial";
    }
  ];

  home-manager.users.miguvt.home.packages = [
    # Pinned via flake.lock; see inputs.mocktail and inputs.briar in flake.nix.
    inputs.mocktail.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.briar.packages.${pkgs.stdenv.hostPlatform.system}.default
    # Exposes luau-lifter for CLI use alongside the web-server service below.
    tovek
  ];

  # Local Tovek web-server decompiler backend, started at login.
  home-manager.users.miguvt.systemd.user.services.tovek = {
    Unit = {
      Description = "Tovek Luau decompiler web server";
      After = [ "network.target" ];
    };
    Service = {
      ExecStart = "${tovek}/bin/web-server";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "default.target" ];
  };

  # Shared Roblox MCP background core; started at login and reused by harness adapters.
  home-manager.users.miguvt.systemd.user.services.roblox-mcp = {
    Unit = {
      Description = "Roblox MCP background core";
      After = [
        "network.target"
        "tovek.service"
      ];
      Wants = [ "tovek.service" ];
      RequiresMountsFor = [ robloxMcpRoot ];
    };
    Service = {
      ExecStart = "${pkgs.nodejs}/bin/node ${robloxMcpRoot}/dist/core-bootstrap.js";
      WorkingDirectory = robloxMcpRoot;
      Environment = [ "ROBLOX_MCP_SERVER_ROOT=${robloxMcpRoot}" ];
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
