{
  callPackage,
  go_1_27,
}:

callPackage ./generic.nix {
  go = go_1_27;
  version = "1.27.5";
  hash = "sha256-cri6xmlmaxpycG8HA7q/iTbzFhg6/UzcR5rbKlmzR3k=";
}
