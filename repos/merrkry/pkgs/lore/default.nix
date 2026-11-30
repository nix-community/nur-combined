{
  coreutils,
  fetchFromGitHub,
  installShellFiles,
  lib,
  pkg-config,
  rustPlatform,
  stdenv,
  testers,
  versionCheckHook,
  yq-go,
  zstd,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  __structuredAttrs = true;

  pname = "lore";
  version = "0.14.0";

  src = fetchFromGitHub {
    owner = "EpicGames";
    repo = "lore";
    tag = "v${finalAttrs.version}";
    hash = "sha256-RYXcS6FVVd1iD7PRdNq2MmotK3Zjcwqg/djLvGEIoog=";
  };

  cargoHash = "sha256-sKSx6ltBgIgIp7tkkruXbjr/iC0e79UZCiPH2BwMXw4=";

  outputs = [
    "out"
    "server"
  ];

  strictDeps = true;
  nativeBuildInputs = [
    installShellFiles
    pkg-config
    yq-go
  ];
  buildInputs = [ zstd ];

  # The tagged sources carry a development version, while upstream's release binaries
  # report the tag's version.
  postPatch = ''
    old_version=$(sed -n '/^\[workspace\.package\]/,/^\[/s/^version = "\(.*\)"$/\1/p' Cargo.toml)
    substituteInPlace Cargo.toml \
      --replace-fail "version = \"$old_version\"" 'version = "${finalAttrs.version}"'

    substituteInPlace lore/tests/service_api.rs \
      --replace-fail '"/usr/bin/true"' '"${lib.getExe' coreutils "true"}"'
  '';

  cargoBuildFlags = [
    "--package=lore-client"
    "--package=lore-server"
  ];

  # The [target.<triple>] rustflags that cargoSetupHook writes take precedence over upstream's
  # [build] rustflags in .cargo/config.toml, which the code needs, e.g. `--cfg tokio_unstable`.
  # Cargo uses an upstream [target.<triple>] entry first, so the lookup does too.
  preConfigure = ''
    RUSTFLAGS=$(yq -p toml -o yaml \
      '.target["${stdenv.hostPlatform.rust.rustcTarget}"].rustflags // .build.rustflags | join(" ")' \
      .cargo/config.toml)
    export RUSTFLAGS
  '';

  # Creating a repository writes to the user-level configuration directory.
  preCheck = ''
    export HOME=$(mktemp -d)
  '';

  checkFlags = [
    # The sandbox refuses to set the setgid bit.
    "--skip=clone::directories_keep_permissions_the_creation_mask_clears"
    # Fails where the build directory reports no free inodes, as on btrfs.
    "--skip=fs::fuse::write_mount::statfs_reports_the_free_space_of_the_write_file_system"
  ];

  postInstall = ''
    moveToOutput bin/loreserver "$server"
  ''
  + lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    installShellCompletion --cmd lore \
      --bash <("$out/bin/lore" completions bash) \
      --fish <("$out/bin/lore" completions fish) \
      --zsh <("$out/bin/lore" completions zsh)
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.tests.loreserver = testers.runNixOSTest (import ./test.nix finalAttrs.finalPackage);

  meta = {
    description = "Next-generation, open source version control system";
    homepage = "https://lore.org";
    changelog = "https://github.com/EpicGames/lore/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "lore";
  };
})
