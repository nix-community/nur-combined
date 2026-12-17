{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  makeWrapper,
  pkg-config,
  nix-update-script,
  aquamarine,
  cairo,
  gtest,
  hyprgraphics,
  hyprland-protocols,
  hyprlang,
  hyprtoolkit,
  hyprutils,
  hyprwayland-scanner,
  libdrm,
  libei,
  libgbm,
  libuuid,
  libxdmcp,
  libxkbcommon,
  pipewire,
  pixman,
  sdbus-cpp_2,
  slurp,
  systemd,
  wayland,
  wayland-protocols,
  wayland-scanner,
  debug ? false,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "xdg-desktop-portal-hyprland";
  version = "1.5.0-unstable-2026-12-15";

  # upstream with the RemoteDesktop and Clipboard portals: #428, its keyboard
  # fixes, screen casts in remote desktop sessions, and the portal's own input
  # methods from #402
  src = fetchFromGitHub {
    owner = "spotdemo4";
    repo = "xdg-desktop-portal-hyprland";
    rev = "415cc247a34923a8c104612156fc34c5b83ae33b";
    hash = "sha256-/oO+w1bVWA+A6VxkJaNq0KG+SxeHRZ7INQFr45nbtxI=";
  };

  depsBuildBuild = [
    pkg-config
  ];

  nativeBuildInputs = [
    cmake
    makeWrapper
    pkg-config
    hyprwayland-scanner
  ];

  buildInputs = [
    aquamarine
    # hyprgraphics' headers include it, for the picker
    cairo
    hyprgraphics
    hyprland-protocols
    hyprlang
    hyprtoolkit
    hyprutils
    libdrm
    libei
    libgbm
    libuuid
    libxdmcp
    libxkbcommon
    pipewire
    # and hyprutils' this
    pixman
    sdbus-cpp_2
    systemd
    wayland
    wayland-protocols
    wayland-scanner
  ];

  checkInputs = [
    gtest
  ];

  cmakeBuildType = if debug then "Debug" else "RelWithDebInfo";

  doCheck = true;

  dontStrip = debug;

  postInstall = ''
    wrapProgramShell $out/bin/hyprland-share-picker \
      --prefix PATH ":" ${lib.makeBinPath [ slurp ]}

    wrapProgramShell $out/libexec/xdg-desktop-portal-hyprland \
      --prefix PATH ":" ${lib.makeBinPath [ (placeholder "out") ]}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--commit"
      "--version=branch=master"
      # the fork's tags are upstream's, prefixed with v
      "--version-regex='v(.*)'"
      finalAttrs.pname
    ];
  };

  meta = {
    description = "xdg-desktop-portal backend for Hyprland, with RemoteDesktop and Clipboard support";
    homepage = "https://github.com/spotdemo4/xdg-desktop-portal-hyprland";
    changelog = "https://github.com/spotdemo4/xdg-desktop-portal-hyprland/commits/master";
    mainProgram = "hyprland-share-picker";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.linux;
  };
})
