{ lib
, fetchFromGitHub
, buildDubPackage
, ldc
, clang
, pkg-config
, openssl
, zlib
, cacert
, libplist
, makeWrapper
}:

buildDubPackage {
  pname = "anisette-v3-server";
  version = "0-unstable-2026-11-26";

  src = fetchFromGitHub {
    owner = "Dadoum";
    repo = "anisette-v3-server";
    rev = "e270640b965b4dfb98270995aca6ce9fced47410";
    hash = "sha256-SSGEVztR8m3+JV1MfPolFSYoZ2r1WrepJ+OXpQIMTvA=";
  };

  dubLock = ./dub-lock.json;
  compiler = ldc;
  dubBuildType = "release";


  nativeBuildInputs = [
    ldc
    clang
    pkg-config
    makeWrapper
  ];

  buildInputs = [
    openssl
    zlib
    libplist
  ];

  propagatedBuildInputs = [
    cacert
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    install -m755 anisette-v3-server $out/bin/.anisette-v3-server-unwrapped

    makeWrapper $out/bin/.anisette-v3-server-unwrapped $out/bin/anisette-v3-server \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libplist openssl zlib ]}"

    runHook postInstall
  '';


  meta = {
    description = "Sidestore's anisette-v3 compatible server";
    homepage = "https://github.com/Dadoum/anisette-v3-server.git";
    license = lib.licenses.unfree; # FIXME: nix-init did not find a license
    mainProgram = "anisette-v3-server";
    maintainers =
      let m = lib.maintainers or {};
      in lib.optionals (m ? szanko) [ m.szanko ];
    platforms = lib.platforms.all;
  };
}
