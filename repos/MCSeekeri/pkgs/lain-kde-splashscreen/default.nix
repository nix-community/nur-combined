{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:
stdenvNoCC.mkDerivation {
  pname = "lain-kde-splashscreen";
  version = "0-unstable-2026-12-06";

  src = fetchFromGitHub {
    owner = "dgudim";
    repo = "themes";
    rev = "ab8991c694e69247aaa140b758d7e675a8b48ba2";
    hash = "sha256-irdgrd2KvOnrzZuRtLqeoEKjFzXsQ+BQqbX2SfvE2pQ=";
  };
  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/plasma/look-and-feel"
    cp -aR KDE-loginscreens/Lain "$out/share/plasma/look-and-feel/Lain"

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Lain themed KDE Plasma splash screen";
    longDescription = ''
      A KDE Plasma splash screen featuring Lain (Serial Experiments Lain) themed
      artwork. Packaged as a Plasma look-and-feel package.
    '';
    homepage = "https://github.com/dgudim/themes";
    license = lib.licenses.unfree;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
}
