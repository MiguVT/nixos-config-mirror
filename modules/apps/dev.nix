{ lib, pkgs, ... }:

let
  # Prefer project-installed JS CLIs when invoked inside a project, while
  # retaining pinned Nix-provided commands for standalone terminal use.
  projectAwareCli =
    name: package:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [ pkgs.coreutils ];
      text = ''
        current="$PWD"
        while :; do
          candidate="$current/node_modules/.bin/${name}"
          if [[ -f "$current/package.json" && -x "$candidate" ]]; then
            exec "$candidate" "$@"
          fi
          [[ "$current" == "/" ]] && break
          current="$(dirname "$current")"
        done
        exec "${package}/bin/${name}" "$@"
      '';
    };

  biomeCli = projectAwareCli "biome" pkgs.biome;
  prettierCli = projectAwareCli "prettier" pkgs.prettier;

  # Pin extensions from Open VSX and install them through Nix, so the
  # read-only VSCodium profile never downloads or updates extensions itself.
  mkOpenVSXExtension =
    {
      publisher,
      name,
      version,
      hash,
      license,
      targetPlatform ? "universal",
    }:
    let
      platformPath = if targetPlatform == "universal" then "" else "${targetPlatform}/";
      platformSuffix = if targetPlatform == "universal" then "" else "@${targetPlatform}";
    in
    pkgs.vscode-utils.buildVscodeExtension {
      pname = lib.toLower "${publisher}-${name}";
      inherit version;
      vscodeExtPublisher = publisher;
      vscodeExtName = name;
      vscodeExtUniqueId = "${publisher}.${name}";
      src = pkgs.fetchurl {
        url = "https://open-vsx.org/api/${publisher}/${name}/${platformPath}${version}/file/${publisher}.${name}-${version}${platformSuffix}.vsix";
        inherit hash;
      };
      meta = {
        description = "Open VSX extension ${publisher}.${name}";
        homepage = "https://open-vsx.org/extension/${publisher}/${name}";
        inherit license;
        platforms = if targetPlatform == "linux-x64" then [ "x86_64-linux" ] else lib.platforms.all;
      };
    };

  openVSXExtensions = map mkOpenVSXExtension [
    # Existing theme, icon, Nix, Git, Prettier, OpenCode and Calagopus setup.
    {
      publisher = "Catppuccin";
      name = "catppuccin-vsc";
      version = "3.19.0";
      hash = "sha256-6/NHZkg37b6RyZIP89FMltSii+7sC5UTfHYFgyYyl4A=";
      license = lib.licenses.mit;
    }
    {
      publisher = "PKief";
      name = "material-icon-theme";
      version = "5.40.0";
      hash = "sha256-VbVl8gCIGr/YB7r5vlL85F/VL+8BO6cbD4OUmEzhrgY=";
      license = lib.licenses.mit;
    }
    {
      publisher = "jnoortheen";
      name = "nix-ide";
      version = "0.5.13";
      hash = "sha256-5Jp4slwIFUmbusTZlOw8tDXLEznkVXS7bzZxmRoitY0=";
      license = lib.licenses.mit;
    }
    {
      publisher = "arrterian";
      name = "nix-env-selector";
      version = "1.3.2";
      hash = "sha256-wlzze0IfLU1vqDH27Sjq7mKRLlxSS8qz7rAYM0jTWZA=";
      license = lib.licenses.mit;
    }
    {
      publisher = "eamodio";
      name = "gitlens";
      version = "17.11.1";
      hash = "sha256-ili2dj/sDltCrZ8mZVKO80KCHMuD+rGx0njVcm33YvA=";
      license = lib.licenses.mit;
    }
    {
      publisher = "esbenp";
      name = "prettier-vscode";
      version = "12.4.0";
      hash = "sha256-+3MOpDBtCc3Ao6qp6bquKAWMyXpPv86LBWs3egY5qf4=";
      license = lib.licenses.mit;
    }
    {
      publisher = "sst-dev";
      name = "opencode";
      version = "1.0.0";
      hash = "sha256-3eyBWrmkpIGzUeHqKXmWaIpEPZrALLIbfZtCPOMV4MQ=";
      license = lib.licenses.mit;
    }
    {
      publisher = "calagopus";
      name = "calagopus";
      version = "1.1.8";
      hash = "sha256-vR01LUAlW3X9a/3nxtAf7ZoVEJNiLVSQGUuYhwWPcdg=";
      license = lib.licenses.mit;
    }

    # General development and language support.
    {
      publisher = "astro-build";
      name = "astro-vscode";
      version = "2.17.5";
      hash = "sha256-Et49KN7ZWg3RXaqcMJTrfx3kqTZbnsVa8QFhc5FQjnQ=";
      license = lib.licenses.mit;
    }
    {
      publisher = "usernamehw";
      name = "errorlens";
      version = "3.30.0";
      hash = "sha256-sjYAD1CZi5kiibLTVNy9T8mbZMdYUO68u5hveiEMNPQ=";
      license = lib.licenses.mit;
    }
    {
      publisher = "ms-playwright";
      name = "playwright";
      version = "1.1.19";
      hash = "sha256-I/o9mpdZaTWhPrxUYXKiYs+hbrlfTDzg2BpBU856UM4=";
      license = lib.licenses.asl20;
    }
    {
      publisher = "biomejs";
      name = "biome";
      version = "2026.11.20920";
      hash = "sha256-XPaH1ej+EnlZ3WAyXu6LPdXOPaZ8lE+YTVLKpkkVpd8=";
      license = with lib.licenses; [
        mit
        asl20
      ];
    }
    {
      publisher = "dbaeumer";
      name = "vscode-eslint";
      version = "3.0.34";
      hash = "sha256-ylM01G9qOQeedR70YBv8n4a8OkZIPocpHsYJI50WEwg=";
      license = lib.licenses.mit;
    }
    {
      publisher = "stylelint";
      name = "vscode-stylelint";
      version = "3.0.0";
      hash = "sha256-zPALio+jIlSYXVqx5QOkw9Iei8FuwYkLbgSAplqZugs=";
      license = lib.licenses.mit;
    }
    {
      publisher = "EditorConfig";
      name = "EditorConfig";
      version = "0.18.2";
      hash = "sha256-y8A3D/IEvBbYSj7mgwU2/AQ1WFb6DolasGThoDz8uEo=";
      license = lib.licenses.mit;
    }
    {
      publisher = "DavidAnson";
      name = "vscode-markdownlint";
      version = "0.63.1";
      hash = "sha256-o8/Mw3FP6/BriV63CvMBqOtkrFsUAp51J+sCVVgVaWc=";
      license = lib.licenses.mit;
    }
    {
      publisher = "streetsidesoftware";
      name = "code-spell-checker";
      version = "4.10.0";
      hash = "sha256-C1h6OMTHiIenghWPcnu9rd+rLerjzg2A77q0DVZHVjg=";
      license = lib.licenses.gpl3Plus;
    }
    {
      publisher = "redhat";
      name = "vscode-yaml";
      version = "2.1.2026112008";
      hash = "sha256-Et/FIZZgSxagYMflfIGIsbmXX9XyokJumdC+6KtnM+Q=";
      license = lib.licenses.mit;
    }
    {
      publisher = "tombi-toml";
      name = "tombi";
      version = "1.11.3";
      hash = "sha256-M9rpB2W+r8ztmCHmfnbMCiKlsXesC1e5jWgoMOCIbR4=";
      license = lib.licenses.mit;
      targetPlatform = "linux-x64";
    }
    {
      publisher = "mads-hartmann";
      name = "bash-ide-vscode";
      version = "1.43.2";
      hash = "sha256-LrFlY+2Ua4AaRdPSmPDKNaJo05ZW6hjzMGL/nWX8BMI=";
      license = lib.licenses.mit;
    }
    {
      publisher = "docker";
      name = "docker";
      version = "0.19.1";
      hash = "sha256-VJspJ2jj/ppm44UN1XMlFDZ792PM5IZLYhqPchpvRrc=";
      license = lib.licenses.asl20;
      targetPlatform = "linux-x64";
    }
    {
      publisher = "liteclienthq";
      name = "liteclient";
      version = "0.19.5";
      hash = "sha256-k2QwnlQOKdt/aRBGLNAe11YINasc64qsG7rqQtK/J3Y=";
      license = lib.licenses.mit;
    }
    {
      publisher = "golang";
      name = "Go";
      version = "0.56.1";
      hash = "sha256-RTZdpdEoTzUYspSfIYSB8envYiGz2Zmi4wgsy7Yeh0s=";
      license = lib.licenses.mit;
    }
    {
      publisher = "redhat";
      name = "java";
      version = "1.59.2026112708";
      hash = "sha256-i8FnIxicPprWfMfH8ErFoDmW9GVoE6bX2vo4pbAWlnw=";
      license = lib.licenses.epl20;
      targetPlatform = "linux-x64";
    }
    {
      publisher = "llvm-vs-code-extensions";
      name = "vscode-clangd";
      version = "0.6.0";
      hash = "sha256-MgMGlPpsDvQ49OQhn4RnfNMvYDx/qkxxooPvwfW1F1E=";
      license = lib.licenses.mit;
    }
    {
      publisher = "phpactor";
      name = "vscode-phpactor";
      version = "1.7.10";
      hash = "sha256-/upiXJwkMJyZMr4cwknNphl6yJu8Om8NAve/8ONXnTk=";
      license = lib.licenses.mit;
    }
  ];
in
{
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  environment.systemPackages = with pkgs; [
    nil
    nixfmt
    gh
    jq
    gnumake
    gcc
    mono
    msbuild
    android-tools
    # Not in nixpkgs; see pkgs/jattach.nix
    (callPackage ../../pkgs/jattach.nix { })
  ];

  environment.sessionVariables = {
    EDITOR = "codium --wait";
    VISUAL = "codium --wait";
  };

  home-manager.users.miguvt = { pkgs, ... }: {
    programs.vscodium = {
      enable = true;

      profiles.default = {
        # Keep settings.json writable so VSCodium can save changes instead of
        # following a read-only Home Manager symlink into the Nix store.
        mutableUserSettings = true;

        extensions = openVSXExtensions;

        userSettings = {
          "telemetry.telemetryLevel" = "off";
          "update.mode" = "none";

          # Set here to avoid read-only GUI errors
          "git.confirmSync" = false;
          "git.enableSmartCommit" = true;

          "workbench.colorTheme" = "Catppuccin Mocha";
          "workbench.iconTheme" = "material-icon-theme";
          "window.titleBarStyle" = "custom";
          "editor.fontFamily" = "'JetBrains Mono', 'Fira Code', monospace";
          "editor.fontLigatures" = true;
          "editor.formatOnSave" = true;

          # Let project configuration opt into its own formatter and tools.
          "prettier.requireConfig" = true;
          "biome.requireConfiguration" = true;
          "eslint.format.enable" = false;

          # Use the Nix-provided servers/tools; do not download replacements.
          "bashIde.shellcheckPath" = "${pkgs.shellcheck}/bin/shellcheck";
          "bashIde.shfmt.path" = "${pkgs.shfmt}/bin/shfmt";
          "clangd.path" = "${pkgs.clang-tools}/bin/clangd";
          "tombi.path" = "${pkgs.tombi}/bin/tombi";
          "phpactor.path" = "${pkgs.phpactor}/bin/phpactor";
          "go.alternateTools" = {
            "gopls" = "${pkgs.gopls}/bin/gopls";
          };
          "go.toolsManagement.autoUpdate" = false;
          "go.toolsManagement.checkForUpdates" = "off";

          # Disable extension-level telemetry as well as editor telemetry.
          "gitlens.telemetry.enabled" = false;
          "docker.lsp.telemetry" = "off";
          "redhat.telemetry.enabled" = false;

          "nix.enableLanguageServer" = true;
          "nix.serverPath" = "nil";
          "nix.serverSettings" = {
            "nil" = {
              "formatting" = {
                "command" = [ "nixfmt" ];
              };
            };
          };
        };
      };
    };
    home.packages = with pkgs; [
      netbeans
      ghidra

      # Shared editor/terminal tools. Project-specific JS tooling and
      # Playwright dependencies stay in each project's lockfile.
      nodejs_24
      biomeCli
      prettierCli
      go
      delve
      bash-language-server
      shellcheck
      shfmt
      markdownlint-cli2
      tombi
      gopls
      clang-tools
      phpactor
      podman-compose
    ];
  };
}
