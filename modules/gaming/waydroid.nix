{ inputs, ... }:

{
  # GPU-accelerated Waydroid on NVIDIA: Shiro836/waydroid-nvidia, packaged by
  # yigexuanmu/waydroid-nvidia-nix. The upstream module enables LXC, the
  # binder_linux kernel module, waydroid0 firewall trust, tmpfiles, udev rules
  # and the container unit; we only pick the package and the driver mode.
  #
  # `mode = "nvidia-prolapse"` is upstream's default and works with the open
  # kernel module on Ampere (RTX 3090, driver 620). The setup step itself is
  # imperative: after every `nh os switch` that changes the NVIDIA driver or
  # this package, run `sudo waydroid-nvidia-setup` (it installs the vendor
  # image and writes waydroid.cfg). Empty on purpose so the venus socket
  # server (wd-venus) is not started for the modes that don't use it.
  imports = [ inputs.waydroid-nvidia-nix.nixosModules.waydroid-nvidia ];

  services.waydroid-nvidia = {
    enable = true;
    package = inputs.waydroid-nvidia-nix.packages.x86_64-linux.waydroid-nvidia-full;
    mode = "nvidia-prolapse";
  };
}
