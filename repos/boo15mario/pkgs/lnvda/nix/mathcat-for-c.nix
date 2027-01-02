# Vendored copy of nix/mathcat-for-c.nix from getlinda/linda at
# ca81ee54b4737e2980b9e3a72fbac009a71bd1a2 (see ../package.nix for why this is vendored).
# Verbatim apart from this header.
# The C interface and its matching rules are one runtime dependency. Neither
# the Python version nor Linda's engine workspace enters this build.
{ lib, rustPlatform, fetchurl }:
let
  inherit (builtins.fromJSON (builtins.readFile ../packaging/mathcat/source.json)) version revision sha256;
  cargoDeps = rustPlatform.importCargoLock { lockFile = ../packaging/mathcat/Cargo.lock; };
in
rustPlatform.buildRustPackage {
  pname = "mathcat-for-c";
  inherit version cargoDeps;
  src = fetchurl {
    name = "MathCATForC-${version}.tar.gz";
    url = "https://codeload.github.com/daisy/MathCATForC/tar.gz/${revision}";
    inherit sha256;
  };

  patches = [ ../packaging/mathcat/catch-panics.patch ];
  postPatch = ''
    cp ${../packaging/mathcat/Cargo.lock} Cargo.lock
  '';

  installPhase = ''
    runHook preInstall
    sh ${../packaging/mathcat/install.sh} target/*/release/liblibmathcat_c.so \
      ${cargoDeps}/mathcat-${version} "$out/lib" "$out/share"
    runHook postInstall
  '';

  meta = {
    description = "MathCAT C interface and rules for mathematical speech, braille and navigation";
    homepage = "https://github.com/daisy/MathCATForC";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
