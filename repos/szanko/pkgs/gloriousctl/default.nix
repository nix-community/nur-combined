{ lib
, stdenv
, fetchFromGitHub
, hidapi
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "gloriousctl";
  version = "0-unstable-2026-03-25";

  src = fetchFromGitHub {
    owner = "enkore";
    repo = "gloriousctl";
    rev = "ad5772fccbfffd85e69c94d17a2228191480e19f";
    hash = "sha256-lqFw6GZ5THp8kAZVxtYqoqYeoncXcr1pxEmlBCsGu6w=";
  };

  buildInputs = [
    hidapi
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 gloriousctl $out/bin/gloriousctl
    runHook postInstall
  '';

  meta = {
    description = "A utility to adjust the settings of Model O/D mice on Linux/BSD";
    homepage = "https://github.com/enkore/gloriousctl";
    license = lib.licenses.eupl12;
    maintainers =
      let m = lib.maintainers or {};
      in lib.optionals (m ? szanko) [ m.szanko ];
    mainProgram = "gloriousctl";
    platforms = lib.platforms.all;
  };
})
