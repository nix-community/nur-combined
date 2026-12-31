{ lib
, stdenv
, fetchFromGitHub
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "hugomods-ascii";
  version = "0.1.0-unstable-2026-12-27";

  src = fetchFromGitHub {
    owner = "hugomods";
    repo = "ascii";
    rev = "0472ea9bdbd9a72391e2f1b945b6574fa3b10e41";
    hash = "sha256-GoNlL4tSY4yWS8iLsf+EANvuhdOpUXf7D90oxDTzkh0=";
  };

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/hugomods/ascii
    cp -r . $out/share/hugomods/ascii

    runHook postInstall
  '';

  meta = {
    description = "Hugo ASCII Module";
    homepage = "https://github.com/hugomods/ascii.git";
    changelog = "https://github.com/hugomods/ascii/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers =
      let m = lib.maintainers or {};
      in lib.optionals (m ? szanko) [ m.szanko ];
    platforms = lib.platforms.all;
  };
})
