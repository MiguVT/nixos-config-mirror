{
  config,
  lib,
  pkgs,
  ...
}:

{
  services.archisteamfarm = {
    enable = true;
    web-ui.enable = true;
    ipcPasswordFile = config.sops.secrets."asf_ipc_password".path;
  };

  # Bots are created through the web UI. Force Offline status on every bot
  # config so friends never see "playing <game>" while ASF idles cards.
  # Offline matches ASF's recommendation for primary accounts and still farms.
  systemd.services.archisteamfarm.preStart = lib.mkAfter ''
    for f in config/*.json; do
      [[ -f "$f" ]] || continue
      [[ "$(basename "$f")" == "ASF.json" ]] && continue
      if [[ "$(${pkgs.jq}/bin/jq -r '.OnlineStatus // 1' "$f")" != "0" ]]; then
        ${pkgs.jq}/bin/jq '.OnlineStatus = 0' "$f" > "$f.tmp"
        mv "$f.tmp" "$f"
      fi
    done
  '';
}
