{ pkgs, ... }:

{
  services.xserver.enable = true; # Xwayland compatibility
  services.desktopManager.plasma6.enable = true;

  # KWin's DRM color pipeline crashes with the NVIDIA driver (KDE bug 520842),
  # taking down the Wayland greeter/session before graphical.target is usable.
  environment.sessionVariables = {
    KWIN_DRM_USE_COLOR_PIPELINE = "0";
  };

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    inter
    # Microsoft fonts (Verdana, Arial, Calibri, ...) for Unity editors / ALCOM
    corefonts
    vista-fonts
  ];

  fonts.fontconfig = {
    antialias = true;
    subpixel = {
      rgba = "rgb";
      lcdfilter = "default";
    };
    hinting = {
      enable = true;
      style = "slight";
    };
  };

  environment.systemPackages = with pkgs; [
    ddcutil
    plasma-panel-colorizer
    klassy
    kdePackages.qtstyleplugin-kvantum
  ];

  # ddcutil 3.0.2 already has "VLV-Index HMD-37288" in its built-in ignore
  # list. Keep the explicit model id as well: DDC/CI reads at I2C 0x37 make the
  # Index firmware stop answering EDID reads, and this also covers PowerDevil's
  # libddcutil path if the built-in list ever changes.
  home-manager.users.miguvt.xdg.configFile."ddcutil/ddcutilrc".text = ''
    [global]
    options: --ignore-mmid VLV-Index_HMD-37288

    [libddcutil]
    options: --ignore-mmid VLV-Index_HMD-37288
  '';

  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    merkuro
    kontact
    kmail
    akonadiconsole

    # Games
    kpat
    kmahjongg
    kmines
    ksudoku

    # Educational
    kanagram
    kgeography
    khangman
    kiten
    ktouch
    kturtle
    kwordquiz

    # Productivity/Utilities they don't want
    akregator
    dragon
    kolourpaint
    konversation
    konsole
    kcalc
    kompare

    # Accessibility
    kmag
    kmousetool
    kmouth

    # Development (except kate which they want to keep)
    kdevelop
  ];

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  programs.kde-pim.enable = false;
  # Copy (not symlink) the user's KWin layout into sddm's config dir at boot so
  # the greeter matches the session; a symlink is unreadable since /home/miguvt is 0700.
  systemd.tmpfiles.rules = [
    "d /var/lib/sddm/.config 0750 sddm sddm -"
    "R! /var/lib/sddm/.config/kwinoutputconfig.json"
    "C /var/lib/sddm/.config/kwinoutputconfig.json 0644 sddm sddm - /home/miguvt/.config/kwinoutputconfig.json"
  ];

  # System-wide PowerDevil defaults: idle never auto-suspends, so the machine
  # only locks the screen (kscreenlocker defaults: Autolock=true, Timeout=5)
  # and may turn the display off. KConfig cascades /etc/xdg before ~/.config,
  # so manual sleep and any explicit change made in System Settings still win.
  environment.etc."xdg/powerdevilrc".text = ''
    [AC][SuspendAndShutdown]
    AutoSuspendAction=0

    [Battery][SuspendAndShutdown]
    AutoSuspendAction=0

    [LowBattery][SuspendAndShutdown]
    AutoSuspendAction=0
  '';

  # Defer power/lid handling to Plasma 6 instead of systemd-logind. Plasma owns
  # the session and already handles the power/suspend/hibernate buttons; letting
  # logind also act on them can cause double-handling conflicts.
  services.logind.settings.Login = {
    HandlePowerKey = "ignore";
    HandleSuspendKey = "ignore";
    HandleHibernateKey = "ignore";
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
    HandleLidSwitchDockedExternalPower = "ignore";
  };
}
