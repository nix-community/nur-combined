{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.13";
  hashes = {
    "aarch64-darwin" = "sha256-6pHu6Q9ZsE460r021pDCwmrlgnh4VCHoDWK2XYt087U=";
    "x86_64-darwin" = "sha256-LjEMEVCQFiSmdFHEUYkWW7Y5ByKlL7mkCzgk/7O7n4o=";
    "aarch64-linux" = "sha256-WQB7tnGj0wCipdew+hspAqNaY3i+gX4zeutHW2cO1qw=";
    "x86_64-linux" = "sha256-64ZOqbm9wPjWCg03ZBxdDAtRLRtdZgVbGvzEe1CUWUs=";
  };
  system = stdenv.hostPlatform.system;
  package = callPackage ./release.nix {
    inherit pname version;
    edition = "Manager";
    executable = "am-gui";
    description = "Antigravity account switcher and quota monitor";
  };
  src = fetchurl {
    url = "https://github.com/lbjlaq/Antigravity-Manager/releases/download/am-v${version}/Antigravity.Manager_${version}_${package.assetSuffix}";
    hash = hashes.${system};
  };
in
package.wrap src
