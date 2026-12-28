{
  lib,
  fetchFromGitHub,
  fetchpatch,
  rustPlatform,
  llvmPackages,
  pkg-config,
  elfutils,
  zlib,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "landlock-observability";
  version = "0-unstable-2026-12-21";

  src = fetchFromGitHub {
    owner = "landlock-lsm";
    repo = "landlock-observability";
    rev = "c159a8165ed6b701e03d5811a67aca3cea23db13";
    hash = "sha256-hFyKBe0vHWQ/sJy0HeUWfCOXsEFSQ0NIbEsUdWkj2Zg=";
  };

  patches = [
    # Linux v7.4 changed things
    (fetchpatch {
      url = "https://github.com/Skyb0rg007/landlock-observability/commit/696b16d1800f65931b0c871bde8dcbcc78c0f5da.patch";
      hash = "sha256-1t66trq8szMbT5ZibE1Y6Y2Mf/EDRfXBE0bt6gYXQWA=";
    })
  ];

  cargoHash = "sha256-FB+q+B2M/eElxrcwG1v2n2Nqe3yhHh4igWOa8c5mtpw=";

  nativeBuildInputs = [
    pkg-config
    # The BPF program is built with -Werror, which trips on cc-wrapper flags
    llvmPackages.clang-unwrapped
  ];

  buildInputs = [
    elfutils
    zlib
  ];

  cargoBuildFlags = [ "--package=landlock-top" ];
  cargoTestFlags = [ "--package=landlock-top" ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Library for observing Landlock";
    homepage = "https://github.com/landlock-lsm/landlock-observability";
    license =
      with lib.licenses;
      AND [
        (OR [
          mit
          asl20
        ])
        gpl2Only
      ];
    mainProgram = "landlock-top";
    maintainers = [ lib.maintainers.skyesoss ];
    platforms = lib.platforms.linux;
    badPlatforms = [ "aarch64-linux" ];
  };
})
