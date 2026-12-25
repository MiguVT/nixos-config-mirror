{
  description = "MiguVT's NixOS Modular Flake";

  inputs = {
    # Core
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impeccable = {
      url = "github:pbakaus/impeccable/skill-v4.11.1";
      flake = false;
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    # Desktop shell
    vicinae.url = "github:vicinaehq/vicinae";

    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # VR
    nixpkgs-xr.url = "github:nix-community/nixpkgs-xr";

    # Android in an LXC container with NVIDIA GPU acceleration (Waydroid +
    # Shiro836/waydroid-nvidia patches, packaged for NixOS). Upstream main
    # still pins waydroid-nvidia v0.2.0, which has no nvidia-prolapse ABI
    # profile for the NVIDIA 620 driver nixos-unstable ships (the gate fails
    # with "no exact public ABI profile"). endoze's update/v0.4.0 branch is
    # the same packaging bumped to v0.4.0 (driver 620.85.02 profile included).
    waydroid-nvidia-nix = {
      url = "github:endoze/waydroid-nvidia-nix?ref=update/v0.4.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Gaming
    # PengVIn (Radicle project PengVIn). The seed only exposes the canonical
    # main branch at top level, so the unstable branch is fetched from the
    # delegate's namespace.
    pengvin = {
      url = "git+https://iris.radicle.xyz/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git?ref=refs/namespaces/z6MkkqggdCL9gzKmDcrEYVjT4NW5TbB8E6jmkrnW34sj9oih/refs/heads/unstable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    briar = {
      url = "git+https://git.miguvt.com/MiguVT/Briar";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    butter.url = "github:microlift/butter";

    amethyst = {
      url = "github:ChrisDKN/Amethyst-Mod-Manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    creamlinux-installer = {
      url = "github:Novattz/creamlinux-installer";
      flake = false;
    };

    freesmlauncher.url = "github:FreesmTeam/FreesmLauncher?ref=develop";

    hytale-launcher-flake = {
      url = "github:visoredkon/hytale-launcher-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    larp-launcher = {
      url = "git+https://git.miguvt.com/MiguVT/larp-launcher";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mocktail.url = "github:komaruworld/mocktail";

    yapfast.url = "github:yapfast/yapfast";

    # Temporary Sone pin for upstream UI rendering fixes not yet in nixpkgs.
    sone = {
      url = "github:lullabyX/sone/8ea067dc65ada8f8b4a361bddcacd733d2b59b9d";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spout2pw = {
      url = "git+https://github.com/tasokait/spout2pw.git?rev=a9e4fce86b6d8790f6c35a9f2a64c3702f278647&submodules=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-xr,
      nix-flatpak,
      home-manager,
      vicinae,
      sops-nix,
      ...
    }@inputs:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in
    {
      formatter.x86_64-linux = pkgs.nixfmt;

      devShells.x86_64-linux.default = pkgs.mkShell {
        packages = [
          pkgs.nil
          pkgs.nixfmt
          pkgs.sops
          pkgs.age
          pkgs.ssh-to-age
        ];
      };

      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          { nixpkgs.hostPlatform = "x86_64-linux"; }

          # Overlay exposing pkgs.stable globally
          {
            nixpkgs.overlays = [
              (_final: _prev: {
                stable = inputs.nixpkgs-stable.legacyPackages."x86_64-linux";
              })

              # Exposes pkgs.hytale-launcher (unfree; allowed via allowUnfreePredicate)
              inputs.hytale-launcher-flake.overlays.default

              # ALCOM (vrc-get), Gale, Pandora Launcher, Heroic and HydraLauncher
              # vendor aws-lc-sys, but nixpkgs' cargo-setup-hook forces
              # AWS_LC_SYS_USE_SYSTEM=1 (system AWS-LC), which isn't available
              # in the sandbox. Opt out so aws-lc-sys builds from source.
              (_final: _prev: {
                alcom = _prev.alcom.overrideAttrs (old: {
                  dontCargoUseSystemLibs = true;
                });
                gale = _prev.gale.overrideAttrs (old: {
                  dontCargoUseSystemLibs = true;
                });
                pandora-launcher-unwrapped = _prev.pandora-launcher-unwrapped.overrideAttrs (old: {
                  dontCargoUseSystemLibs = true;
                });
                heroic = _prev.heroic.overrideAttrs (old: {
                  dontCargoUseSystemLibs = true;
                });
                hydralauncher = _prev.hydralauncher.overrideAttrs (old: {
                  dontCargoUseSystemLibs = true;
                });
              })
            ];
          }

          ./configuration.nix
          sops-nix.nixosModules.sops
          nix-flatpak.nixosModules.nix-flatpak
          nixpkgs-xr.nixosModules.nixpkgs-xr

          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.users.miguvt = {
              imports = [
                vicinae.homeManagerModules.default
                ./modules/home/emulators.nix
                ./modules/home/vr.nix
              ];
              home.stateVersion = "24.11";
            };
            home-manager.backupFileExtension = "backup";
          }
        ];
      };
    };
}
