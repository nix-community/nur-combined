{ callPackage, fetchFromGitHub }:
callPackage ../nix/unpaxer.nix {
  version = "0.3.2";
  src = fetchFromGitHub {
    owner = "Kris-Taileer";
    repo = "UNpaXer";
    rev = "cb07e3e208b9c972c4015a7310f49b5903cfcfc3";
    hash = "sha256-5dzdXv/mt3u+W1emMJJtnUfRVgSz6xuXYGOLnZZfkQ8=";
  };
  cargoHash = "sha256-b05SjcUhURssNwFV5stI37WTgHik0Cwp4yK5vVdLaaE=";
}
