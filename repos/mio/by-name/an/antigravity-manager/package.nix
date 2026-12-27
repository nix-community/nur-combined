{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.25";
  hashes = {
    "aarch64-darwin" = "sha256-0XGy6OmbxxeRe9dc+nieI6R1FzQq22lKp/vwHH6jVbE=";
    "x86_64-darwin" = "sha256-0Lit4rdhsisGVvje9fZyWWwhar9/nx2xLg4f3XwQdlc=";
    "aarch64-linux" = "sha256-nO1vw/HpCCboUnDl1rAH3YhJLHk2ElkNzU9Lhpz/3AE=";
    "x86_64-linux" = "sha256-EAGrUDqq3FDOLrka8zBlnqn7f2EidrcMz8kX6rBWvE8=";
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
