{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  nodejs_24,
  gtk3,
  gdk-pixbuf,
  cairo,
  glib,
  dbus,
  libsoup_3,
  webkitgtk_4_1,
  gsettings-desktop-schemas,
  bash,
  coreutils,
  gnugrep,
  curl,
  cabextract,
  xdg-utils,
  umu-launcher,
}:

let
  version = "0.9.0";

  runtimeDeps = [
    bash
    coreutils
    gnugrep
    curl
    cabextract
    xdg-utils
    umu-launcher
  ];

  gsettingsSchemaDirs = lib.concatStringsSep ":" (
    map (package: glib.getSchemaPath package) [
      gsettings-desktop-schemas
      gtk3
      webkitgtk_4_1
    ]
  );

  icon = fetchurl {
    url = "https://raw.githubusercontent.com/skuza-oss/vodka/v${version}/launcher/src-tauri/icons/icon.png";
    hash = "sha256-J3+ZNryxJQPZFwKmbb5y61kgjLR4NAGwSqKitZpm49o=";
  };

  # Microsoft Windows SDK x64 D3DCompiler_47, matching the exact cabinet and
  # DLL checksums in linux/common.sh. VODKA normally downloads it on demand;
  # bundle it so the launcher preflight works without a runtime download.
  microsoftSdkCab = fetchurl {
    url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
    hash = "sha256-2VHx7vwFFkPtKKC6i+6AQJe7nW5+4wnVwb4E+CcsBIY=";
  };
  sdkCompilerMember = "fil3585cb2ea5db13cc0838f8d06b5c9679";
  compilerSha256 = "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914";
in
stdenvNoCC.mkDerivation {
  pname = "vodka";
  inherit version;

  src = fetchurl {
    url = "https://github.com/skuza-oss/vodka/releases/download/v${version}/vodka-linux-x86_64.tar.gz";
    hash = "sha256-7aPzPQTre2+ZWOefNQYWTI07bjz+rvBE2E9XuLGY1c8=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    cabextract
    nodejs_24
  ];

  buildInputs = [
    gtk3
    gdk-pixbuf
    cairo
    glib
    dbus
    libsoup_3
    webkitgtk_4_1
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/vodka" "$out/bin" "$out/share/applications" \
      "$out/share/icons/hicolor/256x256/apps"
    cp -r . "$out/share/vodka"

    # VODKA's setup preflight requires Microsoft's D3DCompiler_47 next to
    # vodka.exe unless it is already installed in the Wine prefix. Bundle the
    # verified SDK DLL here instead of relying on setup --install-compiler.
    cabextract -q -L -F ${sdkCompilerMember} -d "$out/share/vodka" ${microsoftSdkCab}
    mv "$out/share/vodka/${sdkCompilerMember}" "$out/share/vodka/d3dcompiler_47.dll"
    echo "${compilerSha256}  $out/share/vodka/d3dcompiler_47.dll" | sha256sum -c -

    # Fix NixOS-incompatible hardcoded paths and the WebKitGTK onboarding
    # layout regression in the prebuilt launcher.
    chmod u+w "$out/share/vodka/vodka-launcher"
    node ${./vodka-patch-assets.cjs} "$out/share/vodka/vodka-launcher"

    install -Dm644 ${icon} "$out/share/icons/hicolor/256x256/apps/vodka.png"

    cat > "$out/share/applications/vodka.desktop" <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=VODKA
    Comment=Xbox Series compatibility layer and desktop launcher
    Exec=vodka-launcher
    Icon=vodka
    Categories=Game;
    Terminal=false
    EOF

    # The launcher expects a writable copy of the release tree (it installs
    # the shader compiler beside vodka.exe and restores shader-replace files),
    # so stage a per-user copy under XDG_DATA_HOME on first run or update.
    cat > "$out/bin/vodka-launcher" <<'EOF'
    #!${stdenvNoCC.shell}
    set -eu

    bundle="${placeholder "out"}/share/vodka"

    if [ -z "''${HOME:-}" ]; then
      echo "vodka: HOME must be set" >&2
      exit 1
    fi

    case "''${XDG_DATA_HOME:-}" in
      /*) data_home=$XDG_DATA_HOME ;;
      *) data_home="$HOME/.local/share" ;;
    esac

    install_dir="$data_home/vodka/package"
    marker="$install_dir/.vodka-version"

    ensure_install() {
      if [ -r "$marker" ] && [ "$(cat "$marker")" = "$bundle" ] && [ -x "$install_dir/vodka-launcher" ]; then
        return 0
      fi
      mkdir -p "$install_dir"
      rm -rf "$install_dir/linux" "$install_dir/shader-replace" "$install_dir/licenses"
      cp -r "$bundle/." "$install_dir/"
      chmod -R u+w "$install_dir"
      printf '%s\n' "$bundle" > "$marker.tmp"
      mv -f "$marker.tmp" "$marker"
    }

    export PATH="${lib.makeBinPath runtimeDeps}:$PATH"
    # GTK/WebKitGTK need their GSettings schemas outside a desktop profile.
    export GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDirs}''${GSETTINGS_SCHEMA_DIR:+:$GSETTINGS_SCHEMA_DIR}"
    # WebKitGTK/Tauri fails to present the window on Wayland here; use the
    # session's XWayland backend unless the caller explicitly overrides it.
    : "''${GDK_BACKEND:=x11}"
    export GDK_BACKEND
    ensure_install

    exec "$install_dir/vodka-launcher" "$@"
    EOF
    chmod +x "$out/bin/vodka-launcher"

    runHook postInstall
  '';

  meta = {
    description = "Xbox Series compatibility layer and desktop launcher";
    homepage = "https://github.com/skuza-oss/vodka";
    license = lib.licenses.gpl3Only;
    mainProgram = "vodka-launcher";
    platforms = [ "x86_64-linux" ];
  };
}
