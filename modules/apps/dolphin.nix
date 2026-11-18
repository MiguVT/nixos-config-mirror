# Dolphin file-manager integration: KIO workers, thumbnails, and utilities
{
  pkgs,
  ...
}:

{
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
