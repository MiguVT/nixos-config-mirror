{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  glibc,
  libgcc,
}:

stdenvNoCC.mkDerivation rec {
  pname = "tovek";
  version = "3.0";

  src = fetchurl {
    url = "https://github.com/Kiet1308/Tovek/releases/download/v${version}/Tovek-V3-linux-x86_64.tar.gz";
    hash = "sha256-+3Bb1WISx/YCfow1licinqKxee4WLic3ygQw2NUPQxE=";
  };

  sourceRoot = "Tovek-V3-linux-x86_64";

  nativeBuildInputs = [ autoPatchelfHook ];

  # libm and libc come from glibc; libgcc_s comes from libgcc's lib output.
  buildInputs = [
    glibc
    libgcc.lib
  ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 web-server "$out/bin/web-server"
    install -Dm755 luau-lifter "$out/bin/luau-lifter"
    install -Dm644 LICENSE.txt "$out/share/doc/tovek/LICENSE.txt"
    install -Dm644 NOTICES.md "$out/share/doc/tovek/NOTICES.md"

    runHook postInstall
  '';

  meta = {
    description = "Luau decompiler with a local web server and CLI lifter";
    homepage = "https://github.com/Kiet1308/Tovek";
    license = lib.licenses.mit;
    mainProgram = "luau-lifter";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
