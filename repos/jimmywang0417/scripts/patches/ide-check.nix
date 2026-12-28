# Public packaging input only. Never evaluate hdx or source the PKGBUILD.
let
  f = builtins.getFlake (toString ../..);
  p = f.inputs.nixpkgs.legacyPackages.x86_64-linux;
  src = p.callPackage ../../pkgs/deveco-studio/linux.nix { };
in p.runCommand "deveco-packaging-contract" { nativeBuildInputs = [ p.patch ]; } ''
  cp ${src}/PKGBUILD .
  chmod u+w PKGBUILD
  substituteInPlace PKGBUILD --replace-fail '7z x -y' '7zz x -y'
  patch --batch -p1 --fuzz=0 < ${../../pkgs/deveco-studio/reuse-tools.patch}
  bash -n PKGBUILD
  cp PKGBUILD "$out"
''
