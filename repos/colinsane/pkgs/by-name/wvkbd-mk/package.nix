{
  unstableGitUpdater,
  cairo,
  fetchFromGitHub,
  glib,
  harfbuzz,
  lib,
  libxkbcommon,
  pango,
  pkg-config,
  scdoc,
  stdenv,
  wayland,
  wayland-scanner,
}:

stdenv.mkDerivation {
  pname = "wvkbd-mk";
  version = "0-unstable-2025-02-23";

  src = fetchFromGitHub {
    owner = "federvieh";
    repo = "wvkbd";
    rev = "dc075753d568e24ccf57e552ea78d1642341864c";
    hash = "sha256-x9ZTrnyZkzmw4JrwWBPtjzgxwBPAbqX5XvVin083orY=";
  };

  # tell it where to find pkg-config when cross-compiling:
  postPatch = ''
    substituteInPlace Makefile \
      --replace-fail "pkg-config" "$PKG_CONFIG"
  '';

  nativeBuildInputs = [
    pkg-config
    scdoc
    wayland-scanner
  ];
  buildInputs = [
    cairo
    glib
    harfbuzz
    libxkbcommon
    pango
    wayland
  ];
  installFlags = [ "PREFIX=$(out)" ];

  passthru.updateScript = unstableGitUpdater { };

  meta = {
    homepage = "https://github.com/federvieh/wvkbd";
    description = "On-screen keyboard for wlroots optimized for one finger input";
    longDescription = ''
      wvkbd-mk is optimized for single finger input and is quite a different
      from other keyboards. It uses a 3 by 3 grid for the main input. Keys are
      pressed by tapping or swiping the grid.

      N.B.: invoke as `wvkbd-anihortes --motion-keys` or else it behaves like
      stock `wvkbd` with a funny layout.
    '';
    maintainers = [ lib.maintainers.colinsane ];
    platforms = lib.platforms.linux;
    license = lib.licenses.gpl3Plus;
    mainProgram = "wvkbd-anihortes";
  };
}
