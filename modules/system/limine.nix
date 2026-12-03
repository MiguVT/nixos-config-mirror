{ config, lib, ... }:

{
  boot.loader.systemd-boot.enable = false;
  boot.loader.limine = {
    enable = true;
    # Each generation copies a kernel and initrd to the 1 GiB ESP, and EAC
    # keeps its own pair. Bound the menu so a run of switches cannot fill it.
    maxGenerations = 6;

    # Sign the Limine EFI binary with our own sbctl keys so the firmware can
    # verify it once Secure Boot is enabled. Keys are generated on the first
    # activation; enroll them from firmware Setup Mode with:
    #   sudo sbctl enroll-keys --microsoft --custom
    # (ASUS boards: do not pass --firmware-builtin, it can duplicate entries.)
    secureBoot = {
      enable = true;
      autoGenerateKeys = true;
      # Enrollment is done by hand while the firmware is in Setup Mode;
      # auto-enrollment would fail while the factory keys are still enrolled.
      autoEnrollKeys.enable = false;
    };
  };
  boot.loader.efi.canTouchEfiVariables = true;

  # Start the EAC path through its signed shim/GRUB chain from Limine too.
  # This entry is part of the generated config, so it is covered by the
  # enrolled config hash; no post-install edit is involved.
  boot.loader.limine.extraEntries = ''
    /NixOS EAC (GRUB)
      protocol: efi
      path: boot():/EFI/eac/shimx64.efi
  '';

  # Keep the vendor EAC boot path in sync after Limine installs. Fail the
  # installation if this fails: a half-written EAC entry or a limine.conf edit
  # without re-enrollment would leave the next boot broken.
  boot.loader.limine.extraInstallCommands = lib.mkAfter ''
    if ! ${config.system.build.eacInstall}/bin/eac-install; then
      echo "error: EAC boot files were not updated; fix 'sudo eac-install' before rebooting" >&2
      exit 1
    fi
  '';
}
