{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  autoPatchelfHook,
  gtk4,
  libv4l,
  libglvnd,
}:

stdenvNoCC.mkDerivation rec {
  pname = "marmalade";
  version = "0.5.0";

  src = fetchurl {
    url = "https://github.com/RanAwaySuccessfully/marmalade/releases/download/v${version}/marmalade.zip";
    hash = "sha256-uwvuE+7LfFz47B17dPPkRhGoog+QMALBCuU15SAwO5c=";
  };

  nativeBuildInputs = [
    unzip
    autoPatchelfHook
  ];

  buildInputs = [
    gtk4
    libv4l
    libglvnd
  ];

  runtimeDependencies = [ "${placeholder "out"}/share/marmalade/lib" ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/marmalade" "$out/bin"
    unzip -q "$src" -d "$out/share/marmalade"
    rm "$out/share/marmalade/marmalade" "$out/share/marmalade/marmalade-gtk3"

    cat > "$out/bin/marmalade" <<'EOF'
    #!${stdenvNoCC.shell}
    set -eu

    bundle="@bundle@"
    dataDir="''${XDG_DATA_HOME:-$HOME/.local/share}/marmalade"
    mkdir -p "$dataDir"

    for file in config.json fourcc.json; do
      if [ ! -e "$dataDir/$file" ]; then
        cp "$bundle/$file" "$dataDir/$file"
      fi
    done

    ln -sfn "$bundle/mediapipe" "$dataDir/mediapipe"
    ln -sfn "$bundle/lib" "$dataDir/lib"

    mkdir -p "$dataDir/tasks"
    export LD_LIBRARY_PATH="@libraryPath''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    cd "$dataDir"
    exec "$bundle/marmalade-gtk4" "$@"
    EOF

    substituteInPlace "$out/bin/marmalade" \
      --replace-fail @bundle@ "$out/share/marmalade" \
      --replace-fail @libraryPath "$out/share/marmalade/lib:${lib.makeLibraryPath buildInputs}"

    chmod +x "$out/bin/marmalade"

    runHook postInstall
  '';

  meta = {
    description = "MediaPipe face, hand, and pose tracking for VTuber apps";
    homepage = "https://github.com/RanAwaySuccessfully/marmalade";
    license = lib.licenses.mit;
    mainProgram = "marmalade";
    platforms = [ "x86_64-linux" ];
  };
}
