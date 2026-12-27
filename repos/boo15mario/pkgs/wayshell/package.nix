{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  wrapGAppsHook4,
  gtk4,
  gtk4-layer-shell,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);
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

  meta = with lib; {
    description = "Accessible GTK shell (panel and launcher) for the Access OS WM edition";
    homepage = "https://github.com/Boo15mario/wayshell";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "wayshell-panel";
  };
}
