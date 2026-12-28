{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.26";
  hashes = {
    "aarch64-darwin" = "sha256-t25w2llccbcfXhpLY/cwcd6/znZyg5ITuXqJs2DmFDM=";
    "x86_64-darwin" = "sha256-GB76tSy/IY+31oKzQbyX69OxD7B4jPjVsEackm9Q4u4=";
    "aarch64-linux" = "sha256-x1Fwzxila6LHzMnxU+cV/7hqUYcVjESsx1UVjhaAKJU=";
    "x86_64-linux" = "sha256-3McOFlmYUeR0hDPTs614H+ysyB8+abUDJdnS2TnjxmA=";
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
