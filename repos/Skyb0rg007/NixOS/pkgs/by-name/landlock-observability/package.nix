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
  version = "0-unstable-2026-12-15";

  src = fetchFromGitHub {
    owner = "landlock-lsm";
    repo = "landlock-observability";
    rev = "342133f26f48841f25560c5dacd9dcd6b28418d0";
    hash = "sha256-nbHpJgp3yyFx0RpOl4yR/GHl9TA4uqVLqm2I6zRNxLo=";
  };

  patches = [
    # Linux v7.4 changed things
    (fetchpatch {
      url = "https://github.com/Skyb0rg007/landlock-observability/commit/696b16d1800f65931b0c871bde8dcbcc78c0f5da.patch";
      hash = "sha256-1t66trq8szMbT5ZibE1Y6Y2Mf/EDRfXBE0bt6gYXQWA=";
    })
  ];

  cargoHash = "sha256-BjbnOnJOSEzRLlRVvtpMVK47r3CFZ0/06l1q+IVAwk8=";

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
