{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-tools";
  version = "5.0.8";
  hashes = {
    "aarch64-darwin" = "sha256-YUF+tz1QHgYvhc6ukdaoRBQq9pzBm1yNvkmruWjl4nQ=";
    "x86_64-darwin" = "sha256-Mvb9gKp0rpwPiCE4sB64cN9OaOfxOLkZadMMm3qs8lQ=";
    "aarch64-linux" = "sha256-4hNEGSBQGHGzTSD08Fml6hFuduFrjBj7/ExOl8YrZFE=";
    "x86_64-linux" = "sha256-8+V6mFRY0xIREEOH7flLb1n1a17GabNsLGMxYS0gNp4=";
  };
  system = stdenv.hostPlatform.system;
  package = callPackage ../antigravity-manager/release.nix {
    inherit pname version;
    edition = "Tools";
    executable = "antigravity-tools";
    description = "Antigravity account manager and AI protocol proxy";
  };
  src = fetchurl {
    url = "https://github.com/lbjlaq/Antigravity-Manager/releases/download/v${version}/Antigravity.Tools_${version}_${package.assetSuffix}";
    hash = hashes.${system};
  };
in
package.wrap src
