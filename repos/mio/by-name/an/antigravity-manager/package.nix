{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.23";
  hashes = {
    "aarch64-darwin" = "sha256-CO7dDlYEkwmt7iaxnyiFwDEQ1K0ucN7cclNHxTYPQV0=";
    "x86_64-darwin" = "sha256-3dIh+lrrC9Zw/WyRp+ybSkOOSWTm/pxtgZ5uRTBkZUo=";
    "aarch64-linux" = "sha256-iITfEqwgEZIJUHqvjLr24YM5qpGAF5nHnyO8KIR4YGQ=";
    "x86_64-linux" = "sha256-XwA8JBQmHGikLyNtTfwVndeBWiDpkgTEpKmhKNJ1/JQ=";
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
