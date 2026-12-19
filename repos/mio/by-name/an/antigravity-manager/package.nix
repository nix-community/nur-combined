{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.19";
  hashes = {
    "aarch64-darwin" = "sha256-jP6KEOhINQBYD3wsfEuUiVlHGRe81fIiLc7XvEGuYok=";
    "x86_64-darwin" = "sha256-WAIH9cKbD+swvDY1Zip/Lh6cpdJtP36oVDJhj9+aTvw=";
    "aarch64-linux" = "sha256-34O0yfQIau8TZ1CGea7HdKMUqEh9/eu9rLjb/cKNZd4=";
    "x86_64-linux" = "sha256-74d7krSYSaesbCtXhtE1eoisfBkmoqjKgyEVXyL0qP8=";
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
