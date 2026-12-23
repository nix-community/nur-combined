{ callPackage, fetchFromGitHub }:
callPackage ../nix/unpaxer.nix {
  version = "0.4.1";
  src = fetchFromGitHub {
    owner = "Kris-Taileer";
    repo = "UNpaXer";
    rev = "fa65e753e44ddbbff1b5d11d1b313e2886a6c4e1";
    hash = "sha256-wmP78iU/7SGvX/E5jkYML2kgccMI1IZ7sBmllc3AT38=";
  };
  cargoHash = "sha256-zzWUxAcC446uOK3XXSpdMDHH5NfNX07GepXdlP6R71Q=";
}
