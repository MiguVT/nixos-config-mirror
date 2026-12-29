{ ... }:

{
  home-manager.users.miguvt = { pkgs, ... }: {
    home.packages = with pkgs; [
      vesktop
      ayugram-desktop
      whatsie
      mumble
      chatterino2
      rustdesk
    ];
  };
}
