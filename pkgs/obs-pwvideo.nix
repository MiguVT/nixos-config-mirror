{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  obs-studio,
  pipewire,
  libdrm,
  libGL,
}:

stdenv.mkDerivation {
  pname = "obs-pwvideo";
  version = "unstable-2026-11-22";

  src = fetchFromGitHub {
    owner = "hoshinolina";
    repo = "obs-pwvideo";
    rev = "ba64bf322ad450f8fe8c43236878e83669fb677d";
    hash = "sha256-QxCPtDNtZ71N0fqMSbacjA9S26DXotR5G+dbQAD8dSM=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
  ];

  buildInputs = [
    obs-studio
    pipewire
    libdrm
    libGL
  ];

  cmakeFlags = [
    "-DCMAKE_INSTALL_PREFIX=${placeholder "out"}"
  ];

  meta = {
    description = "Generic PipeWire video source for OBS Studio";
    homepage = "https://github.com/hoshinolina/obs-pwvideo";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
  };
}
