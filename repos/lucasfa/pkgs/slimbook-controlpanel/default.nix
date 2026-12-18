{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  qt6,
  libslimbook,
  nix-update-script,
}:

stdenv.mkDerivation {
  pname = "slimbook-controlpanel";
  version = "0-unstable-2026-12-18";

  src = fetchFromGitHub {
    owner = "Slimbook-Team";
    repo = "slimbook-controlpanel";
    rev = "6204722bcd18dc423ca17f6109fe1b2b954cd21d";
    hash = "sha256-LPKs7tYFToiDmeMQkzP+sJ59kPQ5cK1dxId5bfmWxw4=";
  };

  postPatch = ''
    substituteInPlace com.slimbook.controlpanel.desktop \
      --replace-fail "/usr/bin/" "$out/bin/"
    substituteInPlace com.slimbook.controlpanel.service \
      --replace-fail "/usr/bin/" "$out/bin/"
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtsvg
    libslimbook
  ];

  # The server is started as root by D-Bus activation and has no GUI
  dontWrapQtApps = true;
  postFixup = ''
    wrapQtApp $out/bin/slimbook-controlpanel
  '';

  # No releases yet
  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Slimbook control panel: sensors dashboard, power profiles and TDP";
    longDescription = ''
      Needs the root helper registered on the system bus. On NixOS:
      services.dbus.packages = [ pkgs.slimbook-controlpanel ];
      Power profiles go through power-profiles-daemon.
    '';
    homepage = "https://github.com/Slimbook-Team/slimbook-controlpanel";
    # No LICENSE file, but every source file carries an SPDX header
    license = lib.licenses.gpl3Plus;
    mainProgram = "slimbook-controlpanel";
    platforms = lib.platforms.linux;
  };
}
