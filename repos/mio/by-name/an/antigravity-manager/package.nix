{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-manager";
  version = "0.0.27";
  hashes = {
    "aarch64-darwin" = "sha256-0CF+eFOIhqMlM3TfLdcnNqtgYidEfaaX2+MCpmfgBW0=";
    "x86_64-darwin" = "sha256-H8b7Xs64mEHe9MGTLMgf8T6ZhzbyzEvUNMODUvgNaA4=";
    "aarch64-linux" = "sha256-+s1LI6aTvb7sEOgi/S2NMzIggk43GU+ftPybmK6DcVI=";
    "x86_64-linux" = "sha256-WXe1Szny050FnGPl6KN6tuC2EiL7LVJfMYTJGbCnDZw=";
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
