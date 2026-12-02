{ config, ... }:

{
  # 1. Container Runtime (Podman)
  virtualisation.podman = {
    enable = true;
    # Aliases the docker socket so the runner can use it automatically
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };

  # 2. Forgejo Actions Runner (uses the unstable pkgs.forgejo-runner by default)
  services.forgejo-runner.instances.default = {
    enable = true;

    # Maps workflow 'runs-on' values to container images (podman runtime)
    settings.runner.labels = [
      "ubuntu-latest:docker://ghcr.io/catthehacker/ubuntu:act-latest"
      "nix-latest:docker://nixos/nix:latest"
    ];

    settings.server.connections.default = {
      url = "https://git.miguvt.com/";
      uuid = "c0c99870-2c62-46a3-9f23-2ef0c1c2effc";
      # token: injected from a systemd credential, never stored in the Nix store
    };

    # sops-nix exposes the token at its configured path; the runner module
    # loads it via LoadCredential instead of putting it in the Nix store.
    secrets.server.connections.default.token_url = config.sops.secrets."forgejo_token".path;
  };

  # The NixOS runner module uses the host Podman API for docker-labeled jobs.
  # Keep the runner process sandboxed; only register trusted repositories until
  # the jobs are moved to a separately isolated runtime.
  systemd.services.forgejo-runner-default.serviceConfig = {
    NoNewPrivileges = true;
    PrivateDevices = true;
    PrivateTmp = true;
    ProtectControlGroups = true;
    ProtectHome = true;
    ProtectKernelModules = true;
    ProtectKernelTunables = true;
    ProtectSystem = "strict";
    RestrictSUIDSGID = true;
    LockPersonality = true;
    RestrictAddressFamilies = [
      "AF_UNIX"
      "AF_INET"
      "AF_INET6"
      "AF_NETLINK"
    ];
  };
}
