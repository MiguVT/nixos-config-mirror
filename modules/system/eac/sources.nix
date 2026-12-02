# Pinned vendor artifacts for the EAC boot path.
#
# Bazzite's kernel and signed NVIDIA modules come from Universal Blue's akmods
# images on ghcr.io. Fedora's shim and grub come from Koji. Bump the kernel,
# modules, shim and grub together.
#
# Bump procedure:
#  - Bazzite: take the content digest of the matching
#    ghcr.io/ublue-os/akmods and akmods-nvidia-open layers, then convert it:
#    nix hash convert --hash-algo sha256 --from base16 --to sri <digest>
#  - Keep version/modDirVersion/upstream, the kmod RPM name and the userspace
#    hashes in sync. ghcr prunes old tags, so bump before the pin disappears.
#  - Refresh modules/system/eac/bazzite-kernel-config from the new kernel-core
#    RPM: rpm2cpio kernel-core-<modDir>.rpm | cpio -idm
#         ./lib/modules/<modDir>/config
#    The kernel build fails if it does not match the RPM.
#  - Fedora: update the Koji shim/grub RPM URLs and hashes together with the
#    kernel; only release tested together.
{
  bazzite = {
    version = "7.2.9";
    modDirVersion = "7.2.9-ogc3.1.fc44.x86_64";

    # Vanilla source of the same version, only for kernelPackages tools.
    upstream = {
      url = "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.2.9.tar.xz";
      hash = "sha256-tMXfvlGjZKbH8DhpIA+IyOH3dANTkAXxS3/GvJG42Lo=";
    };

    # ghcr.io/ublue-os/akmods:ogc-44-7.2.9-ogc3.1.fc44.x86_64
    akmods = {
      url = "https://ghcr.io/v2/ublue-os/akmods/blobs/sha256:e0282fd2bba3dd1f386c791c40c1d57b0dcc2b49586653a1a62659cb5859f7db";
      hash = "sha256-4Cgv0ruj3R84bHkcQMHVew3MK0lYZlOhpiZZy1hZ99s=";
    };

    # Universal Blue's signed open NVIDIA modules for the same kernel, plus
    # the matching userspace version.
    nvidia = {
      version = "615.78.08";
      url = "https://ghcr.io/v2/ublue-os/akmods-nvidia-open/blobs/sha256:29f0ea644b7095f517f0f2643f8d5a1ceaba3797f3063dee800d680be7ee2406";
      hash = "sha256-KfDqZEtwlfUX8PJkP41aHOq6N5fzBj3ugA1oC+fuJAY=";
      kmod = "kmod-nvidia-7.2.9-ogc3.1.fc44.x86_64-615.78.08-1.fc44.x86_64.rpm";
      userspace = {
        sha256_64bit = "sha256-Pj9t3cLudnoIGFMAr3vjyyhuznZpjS3eNSRZl4LQf/4=";
        settingsSha256 = "sha256-inDRpG02sdDgHmlqgu/DsgK8OFdOt1fZIYyXdhlGC/c=";
        persistencedSha256 = "sha256-RzeR6Ldct6MUxjnXRyThdh5Y3jjMehTVg85MtwuWNX4=";
      };
    };
  };

  fedora = {
    shim = {
      version = "16.1";
      release = "7";
      url = "https://kojipkgs.fedoraproject.org/packages/shim/16.1/7/x86_64/shim-x64-16.1-7.x86_64.rpm";
      hash = "sha256-ChGfNIjl2ifKVcGGTujhMa+l7PJ2iThboJuAXrAN1gg=";
    };
    grub = {
      version = "2.12";
      release = "81.fc45";
      url = "https://kojipkgs.fedoraproject.org/packages/grub2/2.12/81.fc45/x86_64/grub2-efi-x64-2.12-81.fc45.x86_64.rpm";
      hash = "sha256-MNK3sowzjbOcunL4gRLe/NMrz/n18c5FT8FCA2hZnp0=";
    };
  };
}
