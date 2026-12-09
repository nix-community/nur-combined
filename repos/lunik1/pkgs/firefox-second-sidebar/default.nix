{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "firefox-second-sidebar";
  version = "0-unstable-2026-11-29";

  src = fetchFromGitHub {
    owner = "aminought";
    repo = "firefox-second-sidebar";
    rev = "347483860682a1d20859c73a6acc0fb74614f0a0";
    hash = "sha256-de1hqixf9zUDhZbB4iHO+zN8AEwumntppdGp05K3vMo=";
  };

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/firefox-second-sidebar
    cp -r src/second_sidebar $out/share/firefox-second-sidebar/
    install -Dm644 src/second_sidebar.uc.mjs $out/share/firefox-second-sidebar/second_sidebar.uc.mjs

    runHook postInstall
  '';

  meta = with lib; {
    description = "A second sidebar with web panels for Firefox";
    homepage = "https://github.com/aminought/firefox-second-sidebar";
    license = licenses.mpl20;
    maintainers = with maintainers; [ lunik1 ];
    platforms = platforms.all;
  };
}
