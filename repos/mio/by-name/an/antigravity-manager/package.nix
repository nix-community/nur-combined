{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.24";
  hashes = {
    "aarch64-darwin" = "sha256-yeewSp/D9r718OWuNJ2wQ8gb/gOjI7sCuiKRYR6oWvw=";
    "x86_64-darwin" = "sha256-YEWNnmcVLkiuK6sczG8hCPTZmHJsogAdiqNzUhj0LJw=";
    "aarch64-linux" = "sha256-VsqIuU3ZJZQ1g/RIhSRANJbE/NE0tCL31/KU+NZW2HA=";
    "x86_64-linux" = "sha256-PUlWYOkpJWjnxi0LE5mPUbOXeVRZQ6RDjIZnmVtMjEs=";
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
