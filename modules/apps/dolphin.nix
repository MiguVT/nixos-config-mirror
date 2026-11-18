# Dolphin file-manager integration: KIO workers, thumbnails, and utilities
{
  pkgs,
  ...
}:

{
  # Mission Center extra setup:
  # - per-process network usage needs nethogs runnable as root without sudo
  #   (setcap wrapper, per upstream wiki Home/Nethogs)
  security.wrappers.nethogs = {
    source = "${pkgs.nethogs}/bin/nethogs";
    owner = "root";
    group = "root";
    capabilities = "cap_net_admin,cap_net_raw,cap_dac_read_search,cap_sys_ptrace=pe";
  };

  # - CPU power draw needs read access to the RAPL powercap sysfs (per upstream
  #   wiki Home/CPU; grant to the wheel group, not world)
  services.udev.extraRules = ''
    SUBSYSTEM=="powercap", KERNEL=="intel-rapl*", RUN+="${pkgs.coreutils}/bin/chgrp -R wheel /sys/%p/", RUN+="${pkgs.coreutils}/bin/chmod -R g+r /sys/%p/"
  '';

  environment.systemPackages = with pkgs.kdePackages; [
    # Dolphin context-menu plugins (SVN/Git, file templates, mount ISO, ...)
    dolphin-plugins
    # Extra KIO workers (SFTP, SMB, MTP, tar/zip, recently-used, ...)
    kio-extras
    # Fuse bridge so non-KIO apps can open remote/encrypted locations
    kio-fuse
    # Admin:// KIO worker (root operations from Dolphin via polkit)
    kio-admin
    # Thumbnail generators: video (ffmpegthumbs) and PS/EPS/DjVu/raw (kdegraphics)
    ffmpegthumbs
    kdegraphics-thumbnailers
    # Baloo metadata / preview panel widgets for Dolphin
    baloo-widgets

    # Detailed GUI file search without relying entirely on indexing
    kfind
    # Quickly find special characters and Unicode symbols
    kcharselect
  ]
  ++ (with pkgs; [
    # Visually compare and merge files and folders
    kdiff3
    # Benchmark SSDs and USB storage
    kdiskmark
    # Detailed graphical resource monitor
    mission-center
  ]);
}
