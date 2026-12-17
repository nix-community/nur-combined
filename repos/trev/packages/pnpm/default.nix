# pnpm 12 built from source like nixpkgs' pnpm_12, which lags behind upstream.
# nixpkgs' pnpm 12.9.0 rejects t3code's lockfile as outdated, because of the
# specifiers its catalog overrides write into it; upstream uses pnpm 12.26.0.
{
  aws-lc,
  fetchFromGitHub,
  installShellFiles,
  lib,
  makeWrapper,
  nix-update-script,
  nodejs-slim,
  pkg-config,
  rustPlatform,
  sqlite,
  stdenv,
  testers,
  zstd,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "pnpm";
  version = "12.30.1";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "pnpm";
    repo = "pnpm";
    tag = "v${finalAttrs.version}";
    hash = "sha256-b7y8rOAfOlvw7aZl4pXfrq9K00WzjV60y6gdpXPCfvM=";
  };

  cargoHash = "sha256-pz72yyYtpwVgoySuBEZkhP2KaxAyzZVRUR2KxZn6C70=";

  postPatch = ''
    # upstream duplicates some sources in .cargo/config.toml
    # that's also defined in Cargo.toml, cargo fails with duplicate definitions
    sed -i '/# >>> pnpm-managed cargo sources >>>/,/# <<< pnpm-managed cargo sources <<</d' .cargo/config.toml
  '';

  nativeBuildInputs = [
    installShellFiles
    makeWrapper
    pkg-config
  ];

  buildInputs = [
    aws-lc
    sqlite
    zstd
  ];

  cargoBuildFlags = [ "--bin=pnpm" ];

  env = {
    # upstream's fat LTO with one codegen unit runs rustc out of memory on CI's
    # 6 GiB aarch64-linux VMs
    CARGO_PROFILE_RELEASE_LTO = "thin";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
  };

  # Tests take way too long to run
  doCheck = false;

  postInstall = ''
    makeWrapper "$out"/bin/pnpm "$out"/bin/pnpx \
      --add-flag "dlx"

    ln -s "$out"/bin/pnpm "$out"/bin/pn
    ln -s "$out"/bin/pnpx "$out"/bin/pnx
  ''
  + lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    "$out"/bin/pnpm completion bash > pnpm.bash
    "$out"/bin/pnpm completion fish > pnpm.fish
    "$out"/bin/pnpm completion zsh > pnpm.zsh
    installShellCompletion pnpm.{bash,fish,zsh}
  '';

  passthru = {
    majorVersion = lib.versions.major finalAttrs.version;
    # fetchPnpmDeps runs pnpm with this
    inherit nodejs-slim;

    tests.version = testers.testVersion { package = finalAttrs.finalPackage; };

    updateScript = nix-update-script {
      extraArgs = [
        "--commit"
        "--version-regex=v(.*)"
        "${finalAttrs.pname}-latest"
      ];
    };
  };

  meta = {
    description = "Fast, disk space efficient package manager for JavaScript";
    homepage = "https://pnpm.io/";
    changelog = "https://github.com/pnpm/pnpm/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    mainProgram = "pnpm";
    platforms = lib.platforms.unix;
  };
})
