{ callPackage }:
callPackage ../../lib/artcraft {
  pname = "cadcraft";
  source = builtins.fromJSON (builtins.readFile ./source.json);
  description = "Computer-aided design and drafting application";
}
