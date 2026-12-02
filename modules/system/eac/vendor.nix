# Minimal local packaging of Bazzite's signed kernel and boot chain for the
# EAC boot entry. Everything stays byte-for-byte as shipped: the kernel is
# Authenticode-signed and its modules carry signatures from a key built into
# that exact vmlinuz, so `dontFixup` is mandatory.
{ pkgs }:

let
  lib = pkgs.lib;
  sources = import ./sources.nix;
  inherit (sources) bazzite fedora;

  ghcrFetch =
    name: src:
    pkgs.fetchurl {
      inherit name;
      inherit (src) url hash;
      curlOptsList = [
        "-H"
        "Authorization: Bearer QQ=="
      ];
    };

  akmodsLayer = ghcrFetch "bazzite-akmods.tar.gz" bazzite.akmods;
  nvidiaLayer = ghcrFetch "bazzite-nvidia-open.tar.gz" bazzite.nvidia;

  kernelDrv = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "linux-bazzite";
    inherit (bazzite) version;
    src = akmodsLayer;
    nativeBuildInputs = with pkgs; [
      rpm
      cpio
      kmod
    ];
    unpackPhase = "tar -xzf $src";
    installPhase = ''
      runHook preInstall
      for r in kernel-rpms/kernel-core-${bazzite.modDirVersion}.rpm \
               kernel-rpms/kernel-modules-${bazzite.modDirVersion}.rpm; do
        rpm2cpio "$r" | cpio -idm --quiet
      done
      m=lib/modules/${bazzite.modDirVersion}
      install -Dm444 "$m/vmlinuz" $out/bzImage
      rm -rf "$m"/{.vmlinuz.hmac,build,source,updates,weak-updates,systemtap}
      mkdir -p $out/lib/modules
      mv "$m" $out/lib/modules/
      depmod -b $out ${bazzite.modDirVersion}
      # The NixOS module aggregator merges these empty certificates.
      cd $out/lib/modules/${bazzite.modDirVersion}
      touch modules.cer
      comm -13 <(LC_ALL=C sort modules.order) \
        <(find . -name '*.ko*' -printf '%P\n' | sed -E 's/\.(xz|zst|gz)$//' | LC_ALL=C sort) \
        | sed 's/$/.cer/' | xargs -r touch
      runHook postInstall
    '';
    dontFixup = true;
    passthru = {
      inherit (bazzite) version modDirVersion;
      # Vanilla source, only for kernelPackages tools.
      src = pkgs.fetchurl { inherit (bazzite.upstream) url hash; };
      stdenv = pkgs.stdenv;
      patches = [ ];
      target = "bzImage";
      isModular = true;
      buildDTBs = false;
      kernelOlder = lib.versionOlder bazzite.version;
      kernelAtLeast = lib.versionAtLeast bazzite.version;
      configfile = "${finalAttrs.finalPackage}/lib/modules/${bazzite.modDirVersion}/config";
      # Defining `features` makes NixOS skip its kernel-config assertions.
      # Only two kconfig checks exist in NixOS; both hold for Bazzite.
      config = {
        isSet = _: true;
        isYes = _: true;
        isNo = _: false;
        isModule = _: true;
        isEnabled = _: true;
        isDisabled = _: false;
      };
      features = {
        ia32Emulation = true;
        efiBootStub = true;
      };
    };
  });

  # NixOS's boot.kernelPackages applies kernelPatches/randstructSeed through
  # kernel.override. The vendor kernel is fixed, so the override is a no-op.
  kernel = lib.makeOverridable (_: kernelDrv) { };

  # Universal Blue's MOK certificate; verifies the kernel signature at build.
  mokCert = pkgs.stdenvNoCC.mkDerivation {
    pname = "ublue-mok";
    inherit (bazzite) version;
    src = akmodsLayer;
    nativeBuildInputs = with pkgs; [
      rpm
      cpio
      openssl
      sbsigntool
    ];
    unpackPhase = "tar -xzf $src";
    installPhase = ''
      runHook preInstall
      rpm2cpio rpms/ublue-os/ublue-os-akmods-addons-*.rpm | cpio -idm --quiet
      der=etc/pki/akmods/certs/akmods-ublue.der
      openssl x509 -inform DER -in "$der" -out cert.pem
      rpm2cpio kernel-rpms/kernel-core-${bazzite.modDirVersion}.rpm \
        | cpio -idm --quiet ./lib/modules/${bazzite.modDirVersion}/vmlinuz
      sbverify --cert cert.pem lib/modules/${bazzite.modDirVersion}/vmlinuz
      install -Dm444 "$der" $out/akmods-ublue.der
      runHook postInstall
    '';
    dontFixup = true;
  };

  bootChain = pkgs.stdenvNoCC.mkDerivation {
    pname = "fedora-boot-chain";
    version = "shim-${fedora.shim.version}-${fedora.shim.release}+grub-${fedora.grub.version}-${fedora.grub.release}";
    srcs = [
      (pkgs.fetchurl { inherit (fedora.shim) url hash; })
      (pkgs.fetchurl { inherit (fedora.grub) url hash; })
    ];
    nativeBuildInputs = with pkgs; [
      rpm
      cpio
    ];
    unpackPhase = ''
      for s in $srcs; do
        rpm2cpio "$s" | cpio -idm --quiet
      done
    '';
    installPhase = ''
      runHook preInstall
      shim=usr/lib/efi/shim/${fedora.shim.version}-${fedora.shim.release}/EFI/fedora
      grub="usr/lib/efi/grub2/1:${fedora.grub.version}-${fedora.grub.release}/EFI/fedora"
      install -Dm444 -t $out/EFI/fedora \
        "$shim/shimx64.efi" "$shim/mmx64.efi" "$grub/grubx64.efi"
      runHook postInstall
    '';
    dontFixup = true;
  };

  nvidiaModules = pkgs.stdenvNoCC.mkDerivation {
    pname = "nvidia-open-bazzite";
    inherit (bazzite.nvidia) version;
    src = nvidiaLayer;
    nativeBuildInputs = with pkgs; [
      rpm
      cpio
      kmod
    ];
    unpackPhase = "tar -xzf $src rpms/kmods/${bazzite.nvidia.kmod}";
    installPhase = ''
      runHook preInstall
      rpm2cpio rpms/kmods/${bazzite.nvidia.kmod} | cpio -idm --quiet
      d=lib/modules/${bazzite.modDirVersion}
      for m in $(find "$d" -name 'nvidia*.ko*'); do
        v=$(modinfo -F version "$m")
        if [ "$v" != "${bazzite.nvidia.version}" ]; then
          echo "$m is NVIDIA $v, expected ${bazzite.nvidia.version}" >&2
          exit 1
        fi
      done
      mkdir -p $out/lib/modules
      cp -a "$d" $out/lib/modules/
      find $out -name '*.ko*' | sed -E 's/\.(xz|zst|gz)$//; s/$/.cer/' | xargs -r touch
      runHook postInstall
    '';
    dontFixup = true;
    passthru.eac.vendorSigned = true;
  };

  linuxPackages = pkgs.linuxPackagesFor kernel;
in
{
  inherit
    kernel
    bootChain
    mokCert
    nvidiaModules
    linuxPackages
    ;

  nvidia =
    (
      (linuxPackages.nvidiaPackages.mkDriver {
        inherit (bazzite.nvidia) version;
        inherit (bazzite.nvidia.userspace)
          sha256_64bit
          settingsSha256
          persistencedSha256
          ;
      }).override
        { firmware = true; }
    ).overrideAttrs
      (old: {
        passthru = old.passthru // {
          open = nvidiaModules;
          mod = throw "Bazzite's kernel only has NVIDIA's open modules";
        };
      });
}
