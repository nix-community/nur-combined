{ callPackage, fetchFromGitHub }:
callPackage ../nix/unpaxer.nix {
  version = "0.4.0";
  src = fetchFromGitHub {
    owner = "Kris-Taileer";
    repo = "UNpaXer";
    rev = "fa28c89323e69111a05f8d2dd11aaf2cee938c65";
    hash = "sha256-hxnzD0hIiz/USggDW4AWTIvpGJ8HkeiEWjNbqSKeJNs=";
  };
  cargoHash = "sha256-a7Y0NAVfKGrLhb6f5SgVzWIUA+frD3ycbtuaPN/dC08=";
}
