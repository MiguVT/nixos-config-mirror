{
  config,
  lib,
  pkgs,
  ...
}:

let
  vendor = import ./eac/vendor.nix { inherit pkgs; };
  esp = config.boot.loader.efi.efiSysMountPoint;
  limineEfi = "${esp}/${
    if config.boot.loader.limine.efiInstallAsRemovable then "EFI/BOOT" else "EFI/limine"
  }/BOOTX64.EFI";

  # Sync the vendor boot chain, kernel and initrd onto the ESP, and register
  # the firmware entry. Runs after Limine's own installer (see limine.nix).
  install = pkgs.writeShellApplication {
    name = "eac-install";
    runtimeInputs = with pkgs; [
      coreutils
      diffutils
      gawk
      gnugrep
      gnused
      util-linux
      efibootmgr
    ];
    text = ''
      ESP=${lib.escapeShellArg esp}
      DIR="$ESP/EFI/eac"
      force=0
      if [ "''${1:-}" = "--force" ]; then
        force=1
      fi
      TOP=$(readlink -f /nix/var/nix/profiles/system/specialisation/eac)
      if [ ! -e "$TOP/kernel" ]; then
        echo "eac-install: no eac specialisation in the current generation" >&2
        exit 0
      fi

      mkdir -p "$DIR/kernels" "$DIR/entries"

      copy_atomic() {
        src=$1
        dst=$2
        if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
          return 0
        fi
        install -Dm644 "$src" "$dst.tmp"
        mv -f "$dst.tmp" "$dst"
      }

      copy_atomic ${vendor.bootChain}/EFI/fedora/shimx64.efi "$DIR/shimx64.efi"
      copy_atomic ${vendor.bootChain}/EFI/fedora/mmx64.efi "$DIR/mmx64.efi"
      copy_atomic ${vendor.bootChain}/EFI/fedora/grubx64.efi "$DIR/grubx64.efi"

      # Name the copies after their store directories, not just bzImage /
      # initrd: otherwise every update overwrites the same two files and the
      # "previous" entry silently points at the new kernel and initrd.
      K=$(basename "$(dirname "$(readlink -f "$TOP/kernel")")")
      I=$(basename "$(dirname "$(readlink -f "$TOP/initrd")")")
      copy_atomic "$(readlink -f "$TOP/kernel")" "$DIR/kernels/$K"
      copy_atomic "$(readlink -f "$TOP/initrd")" "$DIR/kernels/$I"

      ENTRY="$DIR/entries/nixos-eac.conf"
      PREV="$DIR/entries/nixos-eac-previous.conf"
      if [ -f "$ENTRY" ]; then
        sed 's/^title .*/title NixOS EAC (previous)/' "$ENTRY" > "$PREV.tmp"
        mv -f "$PREV.tmp" "$PREV"
      fi

      {
        echo "title NixOS EAC"
        echo "version $(date +%s)"
        echo "linux /EFI/eac/kernels/$K"
        echo "initrd /EFI/eac/kernels/$I"
        echo "options init=$TOP/init $(< "$TOP/kernel-params")"
      } > "$ENTRY.tmp"
      mv -f "$ENTRY.tmp" "$ENTRY"

      # Keep only the kernel/initrd files the current and previous entries use.
      keep=" $K $I "
      for e in "$PREV" "$ENTRY"; do
        [ -f "$e" ] || continue
        keep="$keep $(sed -n 's#^\(linux\|initrd\) /EFI/eac/kernels/##p' "$e")"
      done
      for f in "$DIR/kernels"/*; do
        [ -e "$f" ] || continue
        b=$(basename "$f")
        case " $keep " in
          *" $b "*) ;;
          *) rm -f "$f" ;;
        esac
      done

      printf '%s\n' \
        'set timeout=3' \
        'set blsdir=/EFI/eac/entries' \
        'function load_video { insmod all_video; }' \
        'blscfg' > "$DIR/grub.cfg"

      BOOTS=$(efibootmgr)
      if ! grep -q 'NixOS EAC' <<< "$BOOTS"; then
        ESP_DEV=$(findmnt -no SOURCE "$ESP")
        PART=$(basename "$(readlink -f "$ESP_DEV")")
        NUM=$(cat "/sys/class/block/$PART/partition")
        DISK=$(basename "$(dirname "$(readlink -f "/sys/class/block/$PART")")")
        efibootmgr --create-only --disk "/dev/$DISK" --part "$NUM" \
          --label "NixOS EAC" --loader '\EFI\eac\shimx64.efi'
      fi

      BOOTS=$(efibootmgr)
      NUM=$(sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} NixOS EAC.*/\1/p' <<< "$BOOTS" | head -1)
      if [ -n "$NUM" ]; then
        ORDER=$(sed -n 's/^BootOrder: //p' <<< "$BOOTS")
        case ",$ORDER," in
          *",$NUM,"*) ;;
          *) efibootmgr --bootorder "''${ORDER:+$ORDER,}$NUM" ;;
        esac
      fi

      # The eac specialisation must not be booted through Limine: that bypasses
      # shim/grub and the measured chain. Remove its generated menu block.
      LIMINE_CONF="$ESP/limine/limine.conf"
      changed=0
      if [ -f "$LIMINE_CONF" ]; then
        awk '
          tolower($0) ~ /^\/+eac$/ { skip=1; next }
          skip && /^[a-zA-Z_]+:/ { next }
          skip && /^[[:space:]]*$/ { next }
          { skip=0; print }
        ' "$LIMINE_CONF" > "$LIMINE_CONF.tmp"
        if cmp -s "$LIMINE_CONF" "$LIMINE_CONF.tmp"; then
          rm -f "$LIMINE_CONF.tmp"
        else
          mv -f "$LIMINE_CONF.tmp" "$LIMINE_CONF"
          changed=1
        fi
      fi

      # Limine enrolled a BLAKE2b of limine.conf before this script removed
      # the EAC entry. Rewriting it invalidates that hash, so Secure Boot
      # panics with a config checksum mismatch. Re-enroll the stripped config
      # and re-sign the loader.
      ${lib.optionalString config.boot.loader.limine.secureBoot.enable ''
        if { [ "$changed" = 1 ] || [ "$force" = 1 ]; } && [ -f ${lib.escapeShellArg limineEfi} ]; then
          # Limine hashes the file's exact bytes (f->size), not a stripped
          # string. Hash the rewritten file as-is, including its newline.
          HASH=$(b2sum "$LIMINE_CONF" | cut -d' ' -f1)
          # Start from a fresh unsigned copy. The installed EFI still carries
          # the installer's signature over the pre-edit config; adding a new
          # signature would leave that stale one in the image and fail
          # verification.
          install -m 0644 ${config.boot.loader.limine.package}/share/limine/BOOTX64.EFI ${lib.escapeShellArg limineEfi}
          ${config.boot.loader.limine.package}/bin/limine enroll-config ${lib.escapeShellArg limineEfi} "$HASH"
          rm -f ${lib.escapeShellArg (limineEfi + ".signed")}
          ${pkgs.sbsigntool}/bin/sbsign \
            --key /var/lib/sbctl/keys/db/db.key \
            --cert /var/lib/sbctl/keys/db/db.pem \
            --output ${lib.escapeShellArg (limineEfi + ".signed")} \
            ${lib.escapeShellArg limineEfi}
          mv -f ${lib.escapeShellArg (limineEfi + ".signed")} ${lib.escapeShellArg limineEfi}
          if ! grep -a -F "$HASH" ${lib.escapeShellArg limineEfi} >/dev/null; then
            echo "eac-install: limine config hash was not written to the EFI" >&2
            exit 1
          fi
          ${pkgs.sbsigntool}/bin/sbverify \
            --cert /var/lib/sbctl/keys/db/db.pem \
            ${lib.escapeShellArg limineEfi}
        fi
      ''}
    '';
  };

  reboot = pkgs.writeShellApplication {
    name = "eac-reboot";
    runtimeInputs = with pkgs; [
      coreutils
      gnused
      efibootmgr
      mokutil
      systemd
    ];
    text = ''
      force=0
      if [ "''${1:-}" = "--force" ]; then
        force=1
      fi

      BOOTS=$(efibootmgr)
      NUM=$(sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} NixOS EAC.*/\1/p' <<< "$BOOTS" | head -1)
      if [ -z "$NUM" ]; then
        echo "eac-reboot: no NixOS EAC firmware entry; run 'sudo eac-install'" >&2
        exit 1
      fi

      # Refuse to reboot into an EAC path that cannot work yet. --force skips
      # this when the checks are known to be stale or unavailable.
      if [ "$force" = 0 ]; then
        sb=$(od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-* 2>/dev/null | tr -d ' ' || true)
        if [ "$sb" != "1" ]; then
          echo "eac-reboot: Secure Boot is not enabled; enroll keys first, or use --force" >&2
          exit 1
        fi
        if ! mokutil --test-key ${vendor.mokCert}/akmods-ublue.der >/dev/null 2>&1; then
          echo "eac-reboot: Universal Blue MOK is not enrolled; run 'sudo eac-enroll-mok' and enroll it in MokManager, or use --force" >&2
          exit 1
        fi
        for f in ${esp}/EFI/eac/shimx64.efi ${esp}/EFI/eac/mmx64.efi ${esp}/EFI/eac/grubx64.efi ${esp}/EFI/eac/entries/nixos-eac.conf; do
          if [ ! -f "$f" ]; then
            echo "eac-reboot: missing $f; run 'sudo eac-install', or use --force" >&2
            exit 1
          fi
        done
      fi

      efibootmgr --bootnext "$NUM"
      systemctl reboot
    '';
  };

  eacDesktop = pkgs.makeDesktopItem {
    name = "nixos-eac";
    desktopName = "NixOS EAC";
    comment = "Reboot into the Easy Anti-Cheat boot entry";
    exec = "/run/wrappers/bin/pkexec ${reboot}/bin/eac-reboot";
    icon = "system-reboot";
    categories = [ "Game" ];
    terminal = false;
  };

  enroll = pkgs.writeShellApplication {
    name = "eac-enroll-mok";
    runtimeInputs = [ pkgs.mokutil ];
    text = ''
      mokutil --import ${vendor.mokCert}/akmods-ublue.der
      echo "Now run: sudo eac-reboot --force, then choose Enroll MOK in MokManager."
      echo "(--force is required because the key is not enrolled until MokManager runs.)"
    '';
  };

  check = pkgs.writeShellApplication {
    name = "eac-check";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gnugrep
      mokutil
    ];
    text = ''
      fail=0
      ok() { printf '%-20s OK\n' "$1"; }
      bad() { printf '%-20s FAIL (%s)\n' "$1" "$2"; fail=1; }

      sb=$(od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-* 2>/dev/null | tr -d ' ')
      if [ "$sb" = 1 ]; then ok secure-boot; else bad secure-boot "Secure Boot not enabled"; fi
      if [ -e /dev/tpm0 ]; then ok tpm; else bad tpm "no /dev/tpm0"; fi
      if grep -q '\[integrity\]' /sys/kernel/security/lockdown; then
        ok lockdown
      else
        bad lockdown "$(< /sys/kernel/security/lockdown)"
      fi
      if [ "$(< /proc/sys/kernel/kexec_load_disabled)" = 1 ]; then ok kexec; else bad kexec "kexec enabled"; fi
      if grep -q bpf /sys/kernel/security/lsm; then ok bpf-lsm; else bad bpf-lsm "bpf not active"; fi
      cmdline=$(< /proc/cmdline)
      for token in lockdown=integrity iommu.passthrough=0 intel_iommu=on module.sig_enforce=1 sysctl.kernel.kexec_load_disabled=1; do
        if tr ' ' '\n' <<< "$cmdline" | grep -qxF "$token"; then
          ok "cmdline:$token"
        else
          bad "cmdline:$token" "missing"
        fi
      done
      if [ -x /usr/local/bin/easyanticheat_eos ]; then
        ok eac-service
      else
        bad eac-service "binary not installed"
      fi
      if [ -n "$(find /sys/class/iommu -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null)" ]; then
        ok iommu
      else
        bad iommu "no IOMMU"
      fi
      case "$(uname -r)" in
        *ogc*) ok vendor-kernel ;;
        *) bad vendor-kernel "$(uname -r)" ;;
      esac
      if mokutil --test-key ${vendor.mokCert}/akmods-ublue.der >/dev/null 2>&1; then
        ok mok
      else
        bad mok "Universal Blue MOK not enrolled"
      fi

      if [ "$fail" = 0 ]; then echo "all checks passed"; else exit 1; fi
    '';
  };
in
{
  specialisation.eac.configuration =
    { config, lib, ... }:
    {
      # Boot NixOS on Bazzite's signed kernel.
      boot.kernelPackages = lib.mkForce vendor.linuxPackages;

      # The vendor 615 NVIDIA driver crashes KWin's Wayland greeter on this
      # machine (EGL/DRM abort), leaving graphical.target without a greeter.
      # KWin's DRM color pipeline triggers these NVIDIA crashes; keep it off
      # for this boot path too.
      environment.sessionVariables.KWIN_DRM_USE_COLOR_PIPELINE = lib.mkForce "0";
      # Use SDDM's X11 greeter here; the normal boot keeps the Wayland one.
      services.displayManager.sddm.wayland.enable = lib.mkForce false;

      boot.kernelParams = lib.mkAfter [
        "lockdown=integrity"
        "amd_iommu=on"
        "intel_iommu=on"
        "iommu.passthrough=0"
        "module.sig_enforce=1"
        "sysctl.kernel.kexec_load_disabled=1"
      ];
      security.lsm = lib.mkForce [
        "landlock"
        "lockdown"
        "yama"
        "integrity"
        "bpf"
      ];
      boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;
      boot.initrd.allowMissingModules = true;

      # Vendor kernel modules plus Universal Blue's signed NVIDIA modules.
      # Locally built modules (openrazer, xpadneo, ...) cannot load under
      # lockdown and are left out of this boot path.
      system.modulesTree = lib.mkForce [
        (lib.getOutput "modules" vendor.kernel)
        vendor.nvidiaModules
      ];

      hardware.nvidia = lib.mkIf config.hardware.nvidia.enabled {
        package = lib.mkForce vendor.nvidia;
        open = lib.mkForce true;
      };
      hardware.openrazer.enable = lib.mkForce false;
      hardware.xpadneo.enable = lib.mkForce false;

      # sched_ext BPF is not part of the EAC path.
      services.scx-loader.enable = lib.mkForce false;
    };

  environment.systemPackages = [
    install
    reboot
    enroll
    check
    eacDesktop
  ];
  system.build.eacInstall = install;

  # EAC's host setup installs its service binary under /usr/local/bin and its
  # unit/drop-ins under /usr/lib/systemd/system. NixOS does not create those
  # paths; systemd searches the latter. The files are vendor-managed and live
  # outside the Nix store, so nixos-rebuild neither updates nor removes them.
  systemd.tmpfiles.rules = [
    "d /usr/lib 0755 root root -"
    "d /usr/lib/systemd 0755 root root -"
    "d /usr/lib/systemd/system 0755 root root -"
    "d /usr/local 0755 root root -"
    "d /usr/local/bin 0755 root root -"
    # Root's PATH under pkexec does not include the NixOS profile.
    "L+ /usr/local/bin/systemctl - - - - /run/current-system/sw/bin/systemctl"
    "L+ /usr/local/bin/systemd-run - - - - /run/current-system/sw/bin/systemd-run"
  ];
}
