{ lib, stdenv, fetchurl, fetchFromGitHub, llvmPackages_latest
, nix-update-script
}:

let
  version = "14";
  nnueFile = "berserk-9b84c340af7e.nn";
  nnueVersion = "14";
  nnue = fetchurl {
    name = nnueFile;
    url = "https://github.com/jhonnold/berserk/releases/download/${nnueVersion}/${nnueFile}";
    hash = "sha256-m4TDQK9+RfbgfwBGI1zLMn9K4IQMjuLEuXuZEh5cUIQ=";
  };
in stdenv.mkDerivation rec {
  pname = "berserk";
  inherit version;

  src = fetchFromGitHub {
    owner = "jhonnold";
    repo = "berserk";
    rev = "refs/tags/${version}";
    hash = "sha256-UxgKCXNV8NqFlciPKhParq7OwufxeQEUvy0Vz7llI/U=";
  };

  nativeBuildInputs = [ llvmPackages_latest.llvm ];

  preConfigure = ''
    cd src
    substituteInPlace makefile --replace-fail native x86-64-v3
    substituteInPlace makefile --replace-fail ": download-network" ":"
    cp ${nnue} ${nnueFile}
  '';

  installPhase = ''
    mkdir -p $out/bin
    install berserk $out/bin/
    install ${nnueFile} $out/bin/
  '';

  makeFlags = [ "VERBOSE=1" "VERSION=${version}" "PREFIX=$(out)" ];
  enableParallelBuilding = true;

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    homepage = "https://github.com/jhonnold/berserk";
    description = "Strong open source UCI chess engine written in C";
    #maintainers = with maintainers; [ foolnotion ];
    platforms = [ "x86_64-linux" "i686-linux" "x86_64-darwin" "aarch64-linux" ];
    license = licenses.gpl3Only;
  };
}
