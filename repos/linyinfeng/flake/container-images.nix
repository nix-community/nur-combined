{ self, lib, ... }:

let
  platforms = [
    {
      system = "x86_64-linux";
      arch = "amd64";
      os = "ubuntu-latest";
    }
    {
      system = "aarch64-linux";
      arch = "arm64";
      os = "ubuntu-24.04-arm";
    }
  ];

  shouldPublish = p: lib.isDerivation p && (p.publishImage or false) && (p ? image);

  buildEntries = lib.concatMap (
    platform:
    let
      pkgsForSystem = lib.filterAttrs (_: shouldPublish) (self.packages.${platform.system} or { });
    in
    lib.mapAttrsToList (attr: _: {
      inherit attr;
      id = builtins.replaceStrings [ "/" ] [ "-" ] attr;
      inherit (platform) system arch os;
      name = "${attr} (${platform.arch})";
    }) pkgsForSystem
  ) platforms;

  groupedByAttr = lib.groupBy (entry: entry.attr) buildEntries;

  publishEntries = lib.mapAttrsToList (
    attr: entries:
    let
      first = builtins.head entries;
      inherit (self.packages.${first.system}.${attr}) image;
    in
    {
      inherit attr;
      inherit (first) id;
      inherit (image) imageName imageTag;
      archs = map (entry: entry.arch) entries;
    }
  ) groupedByAttr;
in
{
  flake.containerImages = {
    buildMatrix.include = buildEntries;
    publishMatrix.include = publishEntries;
  };
}
