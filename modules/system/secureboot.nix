{ pkgs, ... }:

{
  # Secure Boot tooling. Limine is signed with these keys (see limine.nix);
  # the firmware must trust them before Secure Boot is enabled.
  environment.systemPackages = with pkgs; [
    sbctl
    sbsigntool
    efitools
    mokutil
    tpm2-tools
  ];

  # TPM 2.0 support for measured boot and TPM-backed secrets.
  security.tpm2.enable = true;
}
