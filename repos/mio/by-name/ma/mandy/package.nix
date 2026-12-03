{
  lib,
  pkgsCross,
  fetchFromGitHub,
  gnused,
  nix,
  nix-update,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
in
mingw.rustPlatform.buildRustPackage (finalAttrs: {
  pname = "mandy";
  version = "0.1.0-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "ProjectLeonida";
    repo = "mandy";
    rev = "516c9eaabfd9134ef971a9446d6b9fae715e1231";
    hash = "sha256-FASU2adFNcApVxGeGp3V7gr14qXu+N9jYURTlavHToA=";
  };

  cargoRoot = "d3d12";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoHash = "sha256-DtJfNpcvzZlqMwG7O7JYXzZB95uF3j6iakSUxVzLaDY=";
  buildType = "play";
  cargoBuildFlags = [
    "-p"
    "leonida"
  ];
  buildFeatures = [ "diagnostics" ];
  doCheck = false; # The test binaries target Windows.

  passthru.updateScript = writeShellApplication {
    name = "update-mandy";
    runtimeInputs = [
      gnused
      nix
      nix-update
    ];
    text = ''
      nix-update --flake --version=branch=main mandy
      # Mandy has no release tags. Use the runtime workspace version as the base.
      sed -i 's/^  version = "[0]-unstable-/  version = "0.1.0-unstable-/' by-name/ma/mandy/package.nix
    '';
  };

  meta = {
    description = "Direct3D 12 runtime for running Xbox games on Windows";
    homepage = "https://github.com/ProjectLeonida/mandy";
    license = lib.licenses.gpl3Plus;
    mainProgram = "leonida.exe";
    platforms = [ "x86_64-windows" ];
  };
})
