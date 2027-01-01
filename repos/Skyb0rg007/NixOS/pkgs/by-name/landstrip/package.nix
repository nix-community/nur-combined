{
  lib,
  fetchFromGitHub,
  jq,
  nix-update-script,
  nixosTests,
  rustPlatform,
  versionCheckHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "landstrip";
  version = "0.28.4";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "landstrip";
    repo = "landstrip";
    tag = finalAttrs.version;
    hash = "sha256-Dh5YmjDEFnoAaLZarMxvlvdObs4Cv5RAbziTzUueTss=";
  };

  cargoHash = "sha256-HIbAso5rUJYvGRRvWrfSGo/xbiN1bnLgLM7cUh6qVDs=";

  postPatch = ''
    patchShebangs scripts/landstrip-executable.sh
  '';

  nativeBuildInputs = [ jq ];
  nativeInstallCheckInputs = [ versionCheckHook ];

  doCheck = false; # Requires permissions, see passthru.tests.nixos
  doInstallCheck = true;

  # Upstream's install target also runs `cargo build --release`
  dontBuild = true;
  dontCargoInstall = true;
  makeFlags = [ "PREFIX=${placeholder "out"}" ];
  preInstall = ''
    export CARGO_BUILD_JOBS=$NIX_BUILD_CORES
  '';

  passthru = {
    updateScript = nix-update-script { };
    tests.nixos = nixosTests.landstrip;
  };

  meta = {
    description = "Run tools in OS-level sandboxes";
    homepage = "https://github.com/landstrip/landstrip";
    changelog = "https://github.com/landstrip/landstrip/releases/tag/${finalAttrs.src.tag}";
    mainProgram = "landstrip";
    maintainers = [ lib.maintainers.skyesoss ];
    license = lib.licenses.AND [
      lib.licenses.lgpl21Plus
      lib.licenses.asl20 # Varlink interfaces
    ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin ++ lib.platforms.windows;
  };
})
