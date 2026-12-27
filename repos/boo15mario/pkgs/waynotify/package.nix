{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  wrapGAppsHook3,
  gtk3,
  gtk-layer-shell,
  at-spi2-core,
  atk,
  gdk-pixbuf,
  pango,
}:

let
  pythonEnv = python3.withPackages (ps: [
    ps.pygobject3
    ps.dasbus
  ]);
in
stdenv.mkDerivation rec {
  pname = "waynotify";
  # Matches the Fedora COPR package (waynotify.spec 0.1.0-2). The
  # daemon's own D-Bus server-info string and git tag say 0.2; the
  # RPM - the packaging of record - ships it as 0.1.0, so the Nix
  # package follows the RPM.
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "waynotify";
    rev = "7b746b24d760f0c86a49eccdd8d56cec8b4cb94a";
    hash = "sha256-k1d1mXNPd79NZQ9OQ0xNWBhvhUgOkH4+F8Jv+FxHs9A=";
  };

  nativeBuildInputs = [ wrapGAppsHook3 ];

  # GTK3 + GtkLayerShell popups with AT-SPI announcements; the
  # RPM Requires python3-gobject, python3-dasbus, gtk3,
  # gtk-layer-shell and at-spi2-core.
  buildInputs = [
    gtk3
    gtk-layer-shell
    at-spi2-core
    atk
    gdk-pixbuf
    pango
  ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 src/waynotify $out/bin/waynotify
    install -Dm755 src/waynotify-client $out/bin/waynotify-client
    substituteInPlace $out/bin/waynotify $out/bin/waynotify-client \
      --replace-fail "#!/usr/bin/env python3" "#!${pythonEnv}/bin/python3"

    runHook postInstall
  '';

  meta = with lib; {
    description = "Accessible freedesktop notification daemon for Wayland (GTK3)";
    homepage = "https://github.com/Boo15mario/waynotify";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "waynotify";
  };
}
