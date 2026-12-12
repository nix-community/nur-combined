{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.14";
  hashes = {
    "aarch64-darwin" = "sha256-RyHsK1YA/7kUKKYWY3QtHyCFn77FnASpEYQJnX1ieFg=";
    "x86_64-darwin" = "sha256-VpX/8XAEI3lUXiImJIj7xQ4vITv7lB+sn38k++a/Mk0=";
    "aarch64-linux" = "sha256-QgdFqWtVKQPOpiAaH+AdQOh9NDNl9xwCpjm5A/Lo520=";
    "x86_64-linux" = "sha256-EyodiZvoFt/mqfflLgClV0YOBNslhTBJNWHwS1k8iXc=";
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
