{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  makeWrapper,
  sox,
  pulseaudio,
  alsa-utils,
}:

stdenv.mkDerivation rec {
  pname = "waysounds";
  # Matches the Fedora COPR package (waysounds.spec 0.1.0-2).
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "waysounds";
    rev = "8501e418dceccdc1c014552e74c92fb6fd61bfbd";
    hash = "sha256-rqprYqKd6lHaeplr2wFQR0eXE+rv2AgBnGZF11dxIL4=";
  };

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  # Single stdlib-only Python daemon. Its default sound map is
  # sox synth commands and it falls back to paplay/aplay for
  # files, so the players go on its PATH (the RPM Requires sox).
  installPhase = ''
    runHook preInstall

    install -Dm755 waysounds.py $out/bin/waysounds
    install -Dm644 config.example.json $out/share/waysounds/config.example.json
    substituteInPlace $out/bin/waysounds \
      --replace-fail "#!/usr/bin/env python3" "#!${python3}/bin/python3"

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/waysounds \
      --prefix PATH : ${
        lib.makeBinPath [
          sox
          pulseaudio
          alsa-utils
        ]
      }
  '';

  meta = with lib; {
    description = "Sound events for the Access OS WM edition from the compositor IPC event stream";
    homepage = "https://github.com/Boo15mario/waysounds";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "waysounds";
  };
}
