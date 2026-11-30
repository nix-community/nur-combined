{
  callPackage,
  fetchurl,
  stdenv,
}:

let
  pname = "antigravity-tools";
  version = "5.0.4";
  hashes = {
    "aarch64-darwin" = "sha256-8DW3VtANnrV7/aWygasIUc5ECybqz0TgKEZGfjAgd0I=";
    "x86_64-darwin" = "sha256-PpPWcpbHjtcEoerKoZAFMN1q9He6/uU3nYXuo/8E1eQ=";
    "aarch64-linux" = "sha256-y4XU6mebuV84YxhIsmQUM11/+xeUpLtOXPDbJI1PNsk=";
    "x86_64-linux" = "sha256-sKrngQ3T6j2OdQ8qxWHeJWZBsvb2ybNspWjMTr55fDk=";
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
