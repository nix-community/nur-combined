# Overlay exported by this NUR repository.
final: prev:
let
  fetchedSrc = final.callPackage ./_sources/generated.nix { };
  doona-web = final.callPackage ./pkgs/doona-web { };
in
{
  blender-npr-port = final.callPackage ./pkgs/blender-npr-port { };
  decky-loader = final.callPackage ./pkgs/decky-loader { };
  inherit doona-web;
  honk-core = final.callPackage ./pkgs/honk-core { inherit doona-web; };
  jmcomic-qt = final.callPackage ./pkgs/jmcomic-qt { sources = fetchedSrc.jmcomic-qt; };
  nexacl = final.callPackage ./pkgs/nexacl { sources = fetchedSrc.nexacl; };
  open-orpheus = final.callPackage ./pkgs/open-orpheus { sources = fetchedSrc.open-orpheus; };
}
