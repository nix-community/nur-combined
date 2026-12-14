{
	pkgs ? import <nixpkgs> { },
}:
let
	mkPackage = package: pkgs.callPackage ./pkgs/nixbox/package.nix { inherit package; };
	nightlyPin = ./pkgs/nixbox/nightly;
	hasNightly = builtins.pathExists (nightlyPin + "/source.json") && builtins.pathExists (nightlyPin + "/Cargo.lock");
	mkNightly = package: pkgs.callPackage ./pkgs/nixbox/package.nix { inherit package; releaseDir = nightlyPin; channel = "nightly"; };
in
{
	nixbox-tui = mkPackage "nixbox-tui";
	nixbox-cli = mkPackage "nixbox-cli";
}
// pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
	nixbox = mkPackage "nixbox";
	nixbox-gui = mkPackage "nixbox";
}
// pkgs.lib.optionalAttrs hasNightly {
	nixbox-tui-nightly = mkNightly "nixbox-tui";
	nixbox-cli-nightly = mkNightly "nixbox-cli";
}
// pkgs.lib.optionalAttrs (hasNightly && pkgs.stdenv.hostPlatform.isLinux) {
	nixbox-nightly = mkNightly "nixbox";
	nixbox-gui-nightly = mkNightly "nixbox";
}
// pkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
	noxi = pkgs.callPackage ./pkgs/noxi/package.nix { };
}
