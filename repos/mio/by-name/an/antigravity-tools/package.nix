{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-tools";
  version = "5.0.6";
  hashes = {
    "aarch64-darwin" = "sha256-42/2+KMmf+SHKcFIXaVN0/BMDAB9alTdsVfB3eBAPLQ=";
    "x86_64-darwin" = "sha256-lv3G+z11WAw3Cf9tJ5Glfy9PAta5Cpb+NoPvbdQ8JwI=";
    "aarch64-linux" = "sha256-8bRrK5KOyaDRaE0Hgj2/dXpXwXOE+b7Fm7GCEnmtVmM=";
    "x86_64-linux" = "sha256-QR1ov6/2/3aEVEeh3qhSOeGrsidgrilg+vGkc1F9g9w=";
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
