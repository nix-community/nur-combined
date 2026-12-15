{
  callPackage,
  source,
}:
callPackage ./package.nix {
  pname = "hiddify-sing-box";
  inherit source;
  modules = ./gomod2nix.toml;
}
