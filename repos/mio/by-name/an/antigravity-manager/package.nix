{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.6";
  hashes = {
    "aarch64-darwin" = "sha256-l6zKk3107zoNxQep1NyQ+k1KBv9QeRch5Ad6seRZWb8=";
    "x86_64-darwin" = "sha256-RLJ2w0xmMK3sMvs5X9cODj43lDb2DJZW7+O/A4NVZ8U=";
    "aarch64-linux" = "sha256-AHBu5qSV9AThbg0be+FoIQFDTX0txc8iddAwyjehEW4=";
    "x86_64-linux" = "sha256-h2jssclXNG4Q00dxlkgYjXkflnpSqwWGcT6Kzq8Rfoc=";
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
