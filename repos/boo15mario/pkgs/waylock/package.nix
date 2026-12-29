{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  wrapGAppsHook4,
  gtk4,
  gtk4-layer-shell,
  glib,
  gdk-pixbuf,
  pango,
  harfbuzz,
  graphene,
  gobject-introspection,
  pam,
  speechd,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);

  # wrapGAppsHook4 alone leaves GI_TYPELIB_PATH unset in the
  # wrapper (no gobject-introspection setup hook runs for this
  # derivation), so at runtime Python's gi could not find the
  # Gtk 4 typelib at all and waylock died instantly with
  # "Namespace Gtk not available" -- the session lock failed
  # open. Carry the typelib path explicitly, the same pattern
  # as access-os-cli. (makeSearchPathOutput "out": glib and
  # pango are multi-output and their typelibs live in the
  # "out" output, not the bin output their outPath names;
  # the cairo typelib ships in gobject-introspection.)
  giTypelibPath = lib.makeSearchPathOutput "out" "lib/girepository-1.0" [
    gtk4
    gtk4-layer-shell
    glib
    gdk-pixbuf
    pango
    harfbuzz
    graphene
    gobject-introspection
  ];
in
stdenv.mkDerivation rec {
  pname = "waylock";
  # Matches the Fedora COPR package (waylock.spec 0.1.0-2).
  # NOTE: this is Boo15mario's accessible GTK ext-session-lock
  # locker - a different program from nixpkgs' waylock (Isaac
  # Freund's Zig locker for river), which shares only the name.
  # Through the Access-nix overlay this package replaces the
  # nixpkgs one, which is what the Access OS WM session expects:
  # its bindings and the access-os CLI invoke `waylock` for this
  # program.
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "waylock";
    rev = "254c776ce9f053197a72a9cdc763350fa76ecd0b";
    hash = "sha256-gu+FEhhVxqgV2YWtjbkvzSNpqdhJEuhrj7RiHPaAAns=";
  };

  nativeBuildInputs = [ wrapGAppsHook4 ];

  buildInputs = [
    gtk4
    gtk4-layer-shell
  ];

  dontBuild = true;

  # The script preloads libgtk4-layer-shell via ctypes from a
  # hardcoded FHS candidate list; point the candidates at the
  # store so the preload works on NixOS too.
  postPatch = ''
    substituteInPlace waylock.py \
      --replace-fail '"/usr/lib64/libgtk4-layer-shell.so.0"' \
        '"${gtk4-layer-shell}/lib/libgtk4-layer-shell.so.0"' \
      --replace-fail '"/usr/lib/libgtk4-layer-shell.so.0"' \
        '"${gtk4-layer-shell}/lib/libgtk4-layer-shell.so.0"'
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 waylock.py $out/bin/waylock
    substituteInPlace $out/bin/waylock \
      --replace-fail "#!/usr/bin/env python3" "#!${pythonEnv}/bin/python3"

    runHook postInstall
  '';

  # Authentication dlopen()s libpam.so.0 and events are announced
  # through spd-say (the RPM Requires pam and
  # speech-dispatcher-utils).
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix GI_TYPELIB_PATH : "${giTypelibPath}"
      --prefix PATH : ${lib.makeBinPath [ speechd ]}
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          pam
          gtk4-layer-shell
        ]
      }
    )
  '';

  meta = with lib; {
    description = "Accessible GTK ext-session-lock session locker for Wayland (Boo15mario's, not the river locker of the same name)";
    homepage = "https://github.com/Boo15mario/waylock";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "waylock";
  };
}
