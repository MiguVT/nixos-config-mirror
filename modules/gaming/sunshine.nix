{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.sunshine;

  # Launch Sunshine outside the Mullvad tunnel so Moonlight clients can reach
  # it directly instead of through the VPN.
  mullvadExclude = "${config.security.wrapperDir}/mullvad-exclude";
  sunshineBin =
    if cfg.capSysAdmin then "${config.security.wrapperDir}/sunshine" else lib.getExe cfg.package;

  friendplayPort = 48989;

  # Mullvad's input chain drops unsolicited WAN traffic even for
  # mullvad-exclude processes. Mark the forwarded Moonlight ports as
  # split-tunnel traffic before routing/input so replies use the main table.
  # Constants match Mullvad: fwmark 0x6d6f6c65 ("mole"), ct mark 0xf41.
  mullvadIncomingRules = pkgs.writeText "sunshine-mullvad-incoming.nft" ''
    table inet sunshine_incoming
    delete table inet sunshine_incoming
    table inet sunshine_incoming {
      chain prerouting {
        type filter hook prerouting priority -100; policy accept;
        ip daddr 192.168.1.3 tcp dport { 47984, 47989, 48010, 48984, 48989, 49010 } meta mark set 0x6d6f6c65 accept
        ip daddr 192.168.1.3 udp dport 47998-48000 meta mark set 0x6d6f6c65 accept
        ip daddr 192.168.1.3 udp dport 48998-49000 meta mark set 0x6d6f6c65 accept
      }
      chain input {
        type filter hook input priority -100; policy accept;
        ip daddr 192.168.1.3 tcp dport { 47984, 47989, 48010, 48984, 48989, 49010 } ct mark set 0x00000f41 accept
        ip daddr 192.168.1.3 udp dport 47998-48000 ct mark set 0x00000f41 accept
        ip daddr 192.168.1.3 udp dport 48998-49000 ct mark set 0x00000f41 accept
      }
    }
  '';

  friendplayApps = (pkgs.formats.json { }).generate "sunshine-friendplay-apps.json" {
    env = { };
    apps = [
      { name = "Desktop"; }
    ];
  };

  friendplayConfig = (pkgs.formats.keyValue { }).generate "sunshine-friendplay.conf" {
    sunshine_name = "FriendPlay";
    port = friendplayPort;
    origin_web_ui_allowed = "pc";
    file_apps = "${friendplayApps}";
    output_name = "DP-3"; # Primary HPN OMEN display
    keyboard = "disabled";
    mouse = "disabled";
    native_pen_touch = "disabled";
    controller = "enabled";
    system_tray = "disabled";
  };

  # Desktop launchers start the systemd user units so they keep the
  # mullvad-exclude wrapper and capability wrapper. The personal launcher
  # overrides the upstream "Sunshine" entry with higher priority.
  personalLauncher = lib.meta.setPrio 3 (
    pkgs.makeDesktopItem {
      name = "dev.lizardbyte.app.Sunshine";
      desktopName = "Sunshine";
      comment = "Start personal Sunshine game stream host";
      exec = "systemctl --user start sunshine";
      icon = "dev.lizardbyte.app.Sunshine";
      categories = [
        "Network"
        "RemoteAccess"
      ];
    }
  );

  friendplayLauncher = pkgs.makeDesktopItem {
    name = "sunshine-friendplay";
    desktopName = "Sunshine (FriendPlay)";
    comment = "Start restricted Sunshine for friends";
    exec = "systemctl --user start sunshine-friendplay";
    icon = "dev.lizardbyte.app.Sunshine";
    categories = [
      "Network"
      "RemoteAccess"
    ];
  };
in
{
  assertions = [
    {
      assertion = config.services.mullvad-vpn.enable && config.services.mullvad-vpn.enableExcludeWrapper;
      message = "Sunshine needs the mullvad-exclude wrapper from services.mullvad-vpn.";
    }
  ];

  environment.systemPackages = [
    personalLauncher
    friendplayLauncher
  ];

  services.sunshine = {
    enable = true;
    autoStart = false;
    capSysAdmin = true;
    openFirewall = true;
  };

  # Personal instance keeps the existing ~/.config/sunshine config; only wrap
  # its process in mullvad-exclude.
  systemd.user.services.sunshine.serviceConfig.ExecStart =
    lib.mkForce "${mullvadExclude} ${sunshineBin}";

  # Restricted instance: controller-only input, single Desktop app, separate
  # state/config directory and port range.
  networking.firewall = {
    allowedTCPPorts = [
      (friendplayPort - 5)
      friendplayPort
      (friendplayPort + 21)
    ];
    allowedUDPPorts = [
      (friendplayPort + 9)
      (friendplayPort + 10)
      (friendplayPort + 11)
      (friendplayPort + 13)
      (friendplayPort + 21)
    ];
  };

  systemd.services.sunshine-mullvad-incoming = {
    description = "Allow incoming Moonlight ports through the Mullvad firewall";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-pre.target" ];
    wants = [ "network-pre.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.nftables}/bin/nft -f ${mullvadIncomingRules}";
      ExecStop = "${pkgs.nftables}/bin/nft delete table inet sunshine_incoming";
    };
  };

  systemd.user.services.sunshine-friendplay = {
    description = "Sunshine FriendPlay game stream host";
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    environment.XDG_CONFIG_HOME = "%h/.config/sunshine-friendplay";
    serviceConfig = {
      ExecStart = "${mullvadExclude} ${sunshineBin} ${friendplayConfig}";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
