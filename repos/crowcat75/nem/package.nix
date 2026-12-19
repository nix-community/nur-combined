{
  lib,
  mkDerivation,
  aeson,
  async,
  base,
  brick,
  bytestring,
  containers,
  directory,
  filepath,
  makeWrapper,
  nixExecutable,
  process,
  stm,
  text,
  time,
  unix,
  vty,
  vty-unix,
}:

mkDerivation {
  pname = "nem";
  version = "0.1.0.0";
  src = lib.cleanSource ./.;
  isLibrary = false;
  isExecutable = true;
  libraryHaskellDepends = [
    aeson
    base
    bytestring
    containers
    text
    unix
  ];
  executableHaskellDepends = [
    async
    base
    brick
    bytestring
    containers
    directory
    filepath
    process
    stm
    text
    time
    unix
    vty
    vty-unix
  ];
  testHaskellDepends = [
    base
    bytestring
    text
  ];
  buildTools = [ makeWrapper ];
  postInstall = ''
    wrapProgram "$out/bin/nem" --suffix PATH : ${lib.makeBinPath [ nixExecutable ]}
  '';

  description = "Terminal monitor for Nix evaluation";
  homepage = "https://github.com/crowcat75/crowcat-nixpkgs/tree/main/nem";
  license = lib.licenses.mit;
  mainProgram = "nem";
  platforms = [ "x86_64-linux" ];
}
