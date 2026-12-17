# Both the IDE assembly and standalone Hvigor need the Linux previewer fix.
{ fetchFromGitHub }:
fetchFromGitHub {
  owner = "alex3236";
  repo = "devecostudio-linux";
  rev = "f7afbf391f5ea96fce6a1034d835274d6327bfe3";
  hash = "sha256-KQ6DCwurkFOSr/Fkboraiw/6EIGQG2PZS3DmKLJlhOU=";
}
