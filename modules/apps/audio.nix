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
      # tuned baseline once instead: on a fresh install the chain comes up
      # exactly as tuned here, afterwards EasyEffects owns the files again.
      home.activation.easyeffectsSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        db="$HOME/.config/easyeffects/db"
        if [ ! -e "$db/easyeffectsrc" ]; then
          ${pkgs.coreutils}/bin/mkdir -p "$db"
          ${pkgs.coreutils}/bin/install -m 0644 ${./easyeffects-db}/* "$db/"
        fi
      '';
    };

  # LV2/VST3 discovery for apps that run outside their Nix wrappers.
  environment.sessionVariables = {
    LV2_PATH = "$HOME/.nix-profile/lib/lv2:$HOME/.local/share/lv2";
    VST3_PATH = "$HOME/.nix-profile/lib/vst3:$HOME/.vst3";
  };
}
