{ pkgs, ... }:

{
  # Required by EasyEffects to persist settings/presets
  programs.dconf.enable = true;

  home-manager.users.miguvt =
    { lib, pkgs, ... }:
    {
      home.packages = with pkgs; [
        # Effects chain
        calf
        deepfilternet
        dragonfly-reverb
        easyeffects
        lsp-plugins
        rnnoise

        # Recording and editing
        audacity
      ];

      services.easyeffects.enable = true;

      # EasyEffects keeps its live chain in mutable INI files under
      # ~/.config/easyeffects/db/ and rewrites them on exit, so they cannot be
      # read-only home-manager symlinks (the app would fail to save). Seed the
      # tuned baseline instead, one file at a time: anything already present is
      # left alone, so GUI edits are never clobbered and a partially deleted
      # state directory self-heals. See easyeffects-db/README.md.
      home.activation.easyeffectsSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        db="$HOME/.config/easyeffects/db"
        ${pkgs.coreutils}/bin/mkdir -p "$db"
        for f in ${./easyeffects-db}/*rc; do
          b=$(basename "$f")
          if [ ! -e "$db/$b" ]; then
            ${pkgs.coreutils}/bin/install -m 0644 "$f" "$db/$b"
          fi
        done
      '';
    };

  # LV2/VST3 discovery for apps that run outside their Nix wrappers.
  environment.sessionVariables = {
    LV2_PATH = "$HOME/.nix-profile/lib/lv2:$HOME/.local/share/lv2";
    VST3_PATH = "$HOME/.nix-profile/lib/vst3:$HOME/.vst3";
  };
}
