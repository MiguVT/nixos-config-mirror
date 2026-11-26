{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    tree
    wget
    curl
    aria2
    openssl
    btop
    ripgrep
    nh
    nix-output-monitor
    lftp
    uv
    distrobox
    bubblewrap
    mullvad-vpn
    ookla-speedtest
  ];

  environment.sessionVariables = {
    NH_FLAKE = "/etc/nixos";
  };
}
