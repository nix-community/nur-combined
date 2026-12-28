{
  lib,
  fetchFromGitHub,
  nix-update-script,
  rustPlatform,
  versionCheckHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "landstrip";
  version = "0.27.19";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "landstrip";
    repo = "landstrip";
    tag = finalAttrs.version;
    hash = "sha256-334tsQ6QNR4siLUUx9jhgOGq43OkVmJ/Kx7y2P+d2Hk=";
  };

  cargoHash = "sha256-p6YDALCofWltRyU2p5FUITAGW3Bm+oezgGDPxFmQc3c=";

  nativeInstallCheckInputs = [ versionCheckHook ];

  doCheck = false; # Requires permissions
  doInstallCheck = true;

  # Upstream's install target also runs `cargo build --release`
  dontBuild = true;
  dontCargoInstall = true;
  makeFlags = [
    "-C"
    "packages/landstrip"
    "PREFIX=${placeholder "out"}"
  ];
  preInstall = ''
    export CARGO_BUILD_JOBS=$NIX_BUILD_CORES
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Run tools in OS-level sandboxes";
    homepage = "https://github.com/landstrip/landstrip";
    changelog = "https://github.com/landstrip/landstrip/releases/tag/${finalAttrs.src.tag}";
    mainProgram = "landstrip";
    maintainers = [ lib.maintainers.skyesoss ];
    license = lib.licenses.lgpl21Plus;
    platforms = lib.platforms.linux ++ lib.platforms.darwin ++ lib.platforms.windows;
  };
})
