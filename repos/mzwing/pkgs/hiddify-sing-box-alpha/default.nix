{
  callPackage,
  source,
}:
callPackage ../hiddify-sing-box/package.nix {
  pname = "hiddify-sing-box-alpha";
  inherit source;
  modules = ./gomod2nix.toml;
}
