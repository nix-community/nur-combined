{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  wrapGAppsHook4,
  gtk4,
  gtk4-layer-shell,
  gtk3,
  gtk-layer-shell,
  glib,
  gdk-pixbuf,
  pango,
  harfbuzz,
  graphene,
  gobject-introspection,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);

  # wrapGAppsHook4 alone leaves GI_TYPELIB_PATH unset in the
  # wrappers (no gobject-introspection setup hook runs for
  # this derivation), so panel.py died instantly with
  # "Namespace Gtk not available" on both its GTK 4 path and
  # its GTK 3 fallback. Carry the typelib path explicitly,
  # the same pattern as access-os-cli and waylock. Both GTK
  # generations are listed: the panel tries Gtk 4 +
  # Gtk4LayerShell first and falls back to Gtk 3 +
  # GtkLayerShell. (makeSearchPathOutput "out": glib and
  # pango are multi-output and their typelibs live in the
  # "out" output; the cairo typelib ships in
  # gobject-introspection.)
  giTypelibPath = lib.makeSearchPathOutput "out" "lib/girepository-1.0" [
    gtk4
    gtk4-layer-shell
    gtk3
    gtk-layer-shell
    glib
    gdk-pixbuf
    pango
    harfbuzz
    graphene
    gobject-introspection
  ];
in
stdenv.mkDerivation rec {
  pname = "wayshell";
  # Matches the Fedora COPR package (wayshell.spec 0.1.0-2).
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "wayshell";
    rev = "2bd3cb85ac1077ec95bfed02e82fc4586bf8a759";
    hash = "sha256-zlcIBfUYjto2+Ae22uqkcKh/uP2EK+3820XJaJQ7NGw=";
  };

  nativeBuildInputs = [ wrapGAppsHook4 ];

  buildInputs = [
    gtk4
    gtk4-layer-shell
    # The panel's fallback path uses these; keep their
    # libraries in the closure so the fallback can run.
    gtk3
    gtk-layer-shell
  ];

  dontBuild = true;

  # Same layout as the RPM: modules under lib/wayshell, entry
  # points in bin, the reference MiracleWM session config under
  # share/wayshell. The entry-point scripts hardcode the FHS
  # module path, the gtk4-layer-shell preload path and a bare
  # python3; point all three at the store.
  installPhase = ''
    runHook preInstall

    install -d $out/lib/wayshell/wayshell $out/bin $out/share/wayshell
    install -m644 wayshell/__init__.py wayshell/miracle_ipc.py \
      wayshell/panel.py wayshell/launcher.py \
      $out/lib/wayshell/wayshell/
    install -m755 bin/wayshell-panel bin/wayshell-launcher $out/bin/
    install -m644 data/miracle-wm-config.yaml $out/share/wayshell/

    substituteInPlace $out/bin/wayshell-panel $out/bin/wayshell-launcher \
      --replace-fail "/usr/lib/wayshell" "$out/lib/wayshell" \
      --replace-fail "exec python3 " "exec ${pythonEnv}/bin/python3 "
    # Only the panel script carries the layer-shell preload line.
    substituteInPlace $out/bin/wayshell-panel \
      --replace-fail "/usr/lib64/libgtk4-layer-shell.so.0" \
        "${gtk4-layer-shell}/lib/libgtk4-layer-shell.so.0"

    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix GI_TYPELIB_PATH : "${giTypelibPath}"
    )
  '';

  meta = with lib; {
    description = "Accessible GTK shell (panel and launcher) for the Access OS WM edition";
    homepage = "https://github.com/Boo15mario/wayshell";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "wayshell-panel";
  };
}
