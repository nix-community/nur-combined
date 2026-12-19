{ sources, callPackage, ... }:
callPackage ./package.nix {
  inherit (sources) src version;
}
