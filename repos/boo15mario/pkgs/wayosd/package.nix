{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  wrapGAppsHook4,
  gtk4,
  gtk4-layer-shell,
  speechd,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);
in
stdenv.mkDerivation rec {
  pname = "wayosd";
  # Matches the Fedora COPR package (wayosd.spec 0.1.0-1).
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "wayosd";
    rev = "238906790465000e9eaa5967a1c95a525b031614";
    hash = "sha256-GtYUAIbrhheRMG2X8vX98e/3Zl5jn2HaIADr+U27Kf0=";
  };

  nativeBuildInputs = [ wrapGAppsHook4 ];

  buildInputs = [
    gtk4
    gtk4-layer-shell
  ];

  dontBuild = true;

  # The script preloads libgtk4-layer-shell via ctypes from a
  # hardcoded FHS candidate list; add the store path as a
  # candidate so the preload works on NixOS too.
  postPatch = ''
    substituteInPlace wayosd.py \
      --replace-fail '"/usr/lib64/libgtk4-layer-shell.so.0",' \
        '"${gtk4-layer-shell}/lib/libgtk4-layer-shell.so.0", "/usr/lib64/libgtk4-layer-shell.so.0",'
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 wayosd.py $out/bin/wayosd
    substituteInPlace $out/bin/wayosd \
      --replace-fail "#!/usr/bin/env python3" "#!${pythonEnv}/bin/python3"

    runHook postInstall
  '';

  # Announcements go through spd-say (the RPM Requires
  # speech-dispatcher-utils).
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [ speechd ]}
    )
  '';

  meta = with lib; {
    description = "Transient volume/brightness OSD for Wayland that announces via speech";
    homepage = "https://github.com/Boo15mario/wayosd";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "wayosd";
  };
}
