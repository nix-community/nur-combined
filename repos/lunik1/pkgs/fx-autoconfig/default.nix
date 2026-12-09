{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "fx-autoconfig";
  version = "0-unstable-2026-07-23";

  src = fetchFromGitHub {
    owner = "MrOtherGuy";
    repo = "fx-autoconfig";
    rev = "dfdab5684faffc112b76ccb1d8cab7f75da0102c";
    hash = "sha256-bpOt/fD8zZiKbb2sRQHl7eobuGklY9c2QI/jmYi9WE4=";
  };

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/fx-autoconfig/chrome
    install -Dm644 program/config.js $out/share/fx-autoconfig/config.js
    cp -r profile/chrome/utils $out/share/fx-autoconfig/chrome/
    cp -r profile/chrome/resources $out/share/fx-autoconfig/chrome/

    runHook postInstall
  '';

  meta = with lib; {
    description = "Load custom JavaScript in the browser context (userChrome.js loader)";
    homepage = "https://github.com/MrOtherGuy/fx-autoconfig";
    license = licenses.mpl20;
    maintainers = with maintainers; [ lunik1 ];
    platforms = platforms.all;
  };
}
