{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-tools";
  version = "5.0.7";
  hashes = {
    "aarch64-darwin" = "sha256-z8y9jGA+0VijGB48q7Xfaz3FSOiAYjYiQZko3FA8PHs=";
    "x86_64-darwin" = "sha256-pycrA1NOYtemdUe5opaPOxWTJP7wjykV4dsIO6PnTvQ=";
    "aarch64-linux" = "sha256-EW2WM3+VwW8V69EAVOF8ej9g2Y0MfjuYEXYvIBJjcvE=";
    "x86_64-linux" = "sha256-Z9kLdjXs5bAzCwphB5SZV+Oz/IhoXuI3AIQME8chruU=";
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
