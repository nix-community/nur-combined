{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  coreutils,
  procps,
  rustc,
  tzdata,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "brush";
  version = "0.5.0-unstable-2026-12-31";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "reubeno";
    repo = "brush";
    rev = "b53d3a7bf5f01d6589e82595d048ab4eaaf32704";
    hash = "sha256-jFxBo5L8BMU0PzE5uqtp3If/uE8rKloVW7pqLa06xio=";
  };

  cargoHash = "sha256-7il8CFx4A79lQ3HxBhhVn4Z/7zs6fHmET7hcAbdym9I=";

  postPatch = ''
    rm brush-shell/tests/compat_tests.rs
    sed -i -e '/^\[\[test\]\]$/{N;/name = "brush-compat-tests"/{N;N;N;d}}' brush-shell/Cargo.toml
    substituteInPlace brush-core/tests/cancellation_tests.rs \
      --replace-fail /bin/ ${coreutils}/bin/
    substituteInPlace brush-core/tests/kill_on_drop_tests.rs \
      --replace-fail PATH=/bin:/usr/bin PATH=${coreutils}/bin
  '';

  nativeCheckInputs = [
    procps
    tzdata
  ];
  # The setup hook of tzdata, which sets TZDIR, only runs when there is a
  # dependency for the host platform
  checkInputs = [ tzdata ];
  # The workspace's only default member is brush-shell
  cargoTestFlags = [
    "--workspace"
    "--no-fail-fast"
  ];
  checkFlags = [
    # Expects $out to be unset
    "--skip=exec_runs_only_the_program_it_resolved"
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version=branch"
      "--version-regex=^brush-v([0-9.]+-unstable-[0-9-]+)$"
    ];
  };

  meta = {
    description = "Bash/POSIX-compatible shell implemented in Rust";
    homepage = "https://github.com/reubeno/brush";
    changelog = "https://github.com/reubeno/brush/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.skyesoss ];
    mainProgram = "brush";
    inherit (rustc.meta) platforms;
    hydraPlatforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
