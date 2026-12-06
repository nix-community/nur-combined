{
  pkgs,
  ...
}:
let
  versions = builtins.fromJSON (builtins.readFile ./versions.json);
in
{
  tinycast = pkgs.tinycast.overrideAttrs {
    inherit (versions.stable) version;
    src = pkgs.fetchurl {
      url = "https://github.com/abue-ammar/tinycast/releases/download/v${versions.stable.version}/Tinycast-${versions.stable.version}.dmg";
      inherit (versions.stable) hash;
    };
  };
  tinycast-beta = pkgs.tinycast.overrideAttrs {
    inherit (versions.beta) version;
    src = pkgs.fetchurl {
      url = "https://github.com/abue-ammar/tinycast/releases/download/v${versions.beta.version}/Tinycast-${versions.beta.version}.dmg";
      inherit (versions.beta) hash;
    };
  };
}
