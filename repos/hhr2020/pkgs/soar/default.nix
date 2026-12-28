{
  lib,
  rustPlatform,
  coreutils,
  fetchFromGitHub,
  nix-update-script,
  pkg-config,
  zstd,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "soar";
  version = "0.15.0";

  src = fetchFromGitHub {
    owner = "pkgforge";
    repo = "soar";
    tag = "v${finalAttrs.version}";
    hash = "sha256-5JPYsKMhdt+tgt1M8CfYPwhg5muDycLcVYel4GWVecI=";
  };

  cargoHash = "sha256-/wJjt6sR4rARJvc4DqVS76rn/hr1XWA+/3FlxxIOcTk=";

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [ zstd ];

  # The Nix sandbox forbids setting setuid/setgid. Exercise the special-bit
  # stripping logic with the sticky bit while retaining the hard-link checks.
  postPatch = ''
    substituteInPlace crates/soar-dl/src/download_tests.rs --replace-fail '0o7700' '0o1700'
    substituteInPlace crates/soar-dl/src/oci_tests.rs --replace-fail '0o4700' '0o1700'

    # The apply tests assume /usr/bin and clear PATH in child processes.
    substituteInPlace crates/soar-operations/src/apply_tests.rs \
      --replace-fail '/usr/bin/true' '${coreutils}/bin/true' \
      --replace-fail 'mkdir -p' '${coreutils}/bin/mkdir -p'
  '';

  # Soar's Landlock rules allow hooks to write retry markers in /tmp.
  preCheck = ''
    export TMPDIR=/tmp
  '';

  # Soar relies on the bundled SQLite's SQLITE_DEFAULT_FOREIGN_KEYS=1.
  # Override cargoSetupHook's system SQLite selection after preConfigure.
  postConfigure = ''
    unset LIBSQLITE3_SYS_USE_PKG_CONFIG
  '';

  # The repository also publishes tags for individual workspace crates.
  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--use-github-releases"
      "--version-regex"
      "^v([0-9]+[.][0-9]+[.][0-9]+)$"
    ];
  };

  meta = {
    description = "Package manager for Static Binaries and Portable Formats";
    homepage = "https://github.com/pkgforge/soar";
    changelog = "https://github.com/pkgforge/soar/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ hhr2020 ];
    mainProgram = "soar";
  };
})
