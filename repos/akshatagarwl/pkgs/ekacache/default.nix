/**
  ekacache (MIT): a compile cache for C, C++, Rust and Go. `ec` wraps a compiler and `ecd` serves
  the cache on a local socket. Upstream finished 0.3.0 without tagging it, and 0.2.0 shares nothing
  between build directories, so this pins a commit after 0.3.0.
*/
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ekacache";
  version = "0.3.0-unstable-2027-01-01";

  src = fetchFromGitHub {
    owner = "ekala-project";
    repo = "ekacache";
    rev = "1beb1830f3580857c3f77aa8d2bcc58021744cdb";
    hash = "sha256-1y9WzuNvNUrP4k9Zq6pI4l2NbTC2wN3l2jNrErh0Mt4=";
  };

  cargoHash = "sha256-TRtXls2z2HgQDISQI/bT8LDCWVvpVgPwoVy1Jb3HAjM=";

  nativeBuildInputs = [pkg-config];
  buildInputs = [zstd];

  # Part of every cache key, and where ec looks for the socket by default.
  env.EKACACHE_STORE_DIR = builtins.storeDir;

  cargoBuildFlags = ["-p" "ekacache" "-p" "ekacached"];
  # Tests that need a real compiler skip themselves.
  cargoTestFlags = ["--workspace"];
  # It writes 128 KiB to a socket before anything reads it. macOS holds 8 KiB, so it never ends.
  checkFlags = lib.optionals stdenv.hostPlatform.isDarwin ["--skip=client::tests::large_values_read_directly"];

  # ec takes its mode from the name it is called by.
  postInstall = ''
    mkdir -p $out/libexec/ekacache
    for name in cache slot rustcwrap gocacheprog cc c++ gcc g++ clang clang++; do
      ln -s ../../bin/ec $out/libexec/ekacache/$name
    done
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    mkdir -m700 $TMPDIR/run
    export EKACACHE_SOCK=$TMPDIR/run/s EKACACHE_LOG=$TMPDIR/log
    XDG_CACHE_HOME=$TMPDIR/cache $out/bin/ecd $EKACACHE_SOCK &
    for _ in $(seq 50); do [ -S $EKACACHE_SOCK ] && break; sleep 0.1; done
    echo 'int main(void) { return 0; }' > hello.c
    $out/bin/ec "$(command -v $CC)" -c hello.c -o first.o
    $out/bin/ec "$(command -v $CC)" -c hello.c -o first.o
    kill %1
    cat $EKACACHE_LOG
    grep -q cached $EKACACHE_LOG
    runHook postInstallCheck
  '';

  meta = {
    description = "Compile cache for C, C++, Rust and Go, with a per-machine daemon";
    homepage = "https://github.com/ekala-project/ekacache";
    changelog = "${finalAttrs.meta.homepage}/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "ec";
    platforms = lib.platforms.unix;
  };
})
