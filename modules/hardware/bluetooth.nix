{ ... }:

{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;

    settings.General = {
      # Enables battery percentage display for connected devices
      Experimental = true;
      FastConnectable = false;
    };
  };

  # The AX200's Bluetooth half is a USB device (8087:0029). nixpkgs' kernel
  # enables btusb runtime autosuspend by default, a known source of A2DP
  # stutter/dropouts: the controller is suspended between USB URBs and the
  # resume latency lands in the middle of the audio stream.
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  # Belt and braces: never let the controller enter USB runtime suspend.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="8087", ATTR{idProduct}=="0029", ATTR{power/control}="on"
  '';
}
