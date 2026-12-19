{
  lib,
  fetchFromGitHub,
  git,
  nixVersions,
  rustPlatform,
  writableTmpDirAsHomeHook,
}:

let
  # Pin test nixpkgs to avoid rebuilding on every nixpkgs update.
  testNixpkgs = fetchFromGitHub {
    owner = "NixOS";
    repo = "nixpkgs";
    tag = "26.11";
    hash = "sha256-T8KUB70oTLD9fjeCP0yS2gNVD4FiVTParnFUtZy42oI=";
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "flake-show-ng";
  version = "0.2.2";

  src = fetchFromGitHub {
    owner = "nix-config";
    repo = "flake-show-ng";
    tag = "v${finalAttrs.version}";
    hash = "sha256-SPv3/HlLeC/XcaFCgp1dSC2hWR27A3ywS5iJxaXbcS8=";
  };

  cargoHash = "sha256-0DjRcRT1RBb/x8bHv8HjHSNe/AZ6Y8dsGFNsMIsT1h8=";

  doCheck = true;

  nativeCheckInputs = [
    git
    # Keep the nix version aligned with nixVersions.stable in the pinned test nixpkgs.
    nixVersions.nix_2_35
    writableTmpDirAsHomeHook
  ];

  preCheck = ''
    export NIX_CONFIG="extra-experimental-features = nix-command flakes"
    export NIX_PATH="nixpkgs=${testNixpkgs}"
  '';

  meta = {
    description = "Show the complete tree of a flake's outputs";
    homepage = "https://github.com/nix-config/flake-show-ng";
    changelog = "https://github.com/nix-config/flake-show-ng/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ knightfemale ];
    mainProgram = "fsn";
    platforms = [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ];
  };
})
