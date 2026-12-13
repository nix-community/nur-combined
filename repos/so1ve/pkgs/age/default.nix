{
  age,
  callPackage,
  source ? callPackage ./source.nix { },
}:

age.overrideAttrs {
  inherit (source) src vendorHash version;
}
