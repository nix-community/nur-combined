/**
  Casita (https://casita.rs, Apache-2.0): Cachix's content-addressed store for
  source code and build artifacts. A pre-release with no tags yet, so this pins a
  commit of main. No telemetry; the S3 and registry features are left out.
*/
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  zstd,
}:
rustPlatform.buildRustPackage {
  pname = "casita";
  version = "0.1.0-unstable-2026-12-28";

  src = fetchFromGitHub {
    owner = "cachix";
    repo = "casita";
    rev = "a2cf5160d089d7cb87421b6b82022ea736630f72";
    hash = "sha256-7ACKUF0qt9HxoBO5M0T9qnWG5O/dQe2uN/sEQ0Itv8w=";
  };

  # Upstream does not commit a lock file.
  cargoLock = {
    lockFile = ./Cargo.lock;
    outputHashes."s3wal-0.1.0" = "sha256-5Tb8URLArcoZazSh2jzqo6D8tbqq+U17Cg/wFFXNHdw=";
  };
  postPatch = "ln -s ${./Cargo.lock} Cargo.lock";

  nativeBuildInputs = [pkg-config];
  buildInputs = [zstd];

  buildAndTestSubdir = "crates/casita";
  buildFeatures = ["git" "ssh"];

  # The suite needs a writable home, SSH and several gigabytes of scratch space.
  doCheck = false;
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME=$TMPDIR
    mkdir -p in/dir && echo hello > in/dir/file
    casita="$out/bin/casita --repository $TMPDIR/repo"
    $casita init
    $casita import in --root test
    $casita checkout "$($casita root ls --long | awk '{print $1; exit}')" restored
    diff -r in restored
    runHook postInstallCheck
  '';

  meta = {
    description = "Content-addressed store for source code and build artifacts (pre-release)";
    homepage = "https://casita.rs";
    license = lib.licenses.asl20;
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "casita";
    platforms = lib.platforms.unix;
  };
}
