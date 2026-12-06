{
  lib,
  stdenv,
  clangStdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  sdl3,
  python3,
  cacert,
  git,
  nix,
  writeShellApplication,
}:

clangStdenv.mkDerivation (finalAttrs: {
  pname = "gt4recomp-host";
  version = "1.3.0-unstable-2026-11-26";

  src = fetchFromGitHub {
    owner = "escarneiro";
    repo = "gt4-staticrecomp";
    rev = "4d150dce2fd793c2e2983031ce72934ec467a956";
    hash = "sha256-umQbEAwzbveHzrUt6oon1a+VSWKyQW7hk1lOrgF3g1s=";
  };

  patches = [ ./0001-darwin-host-build.patch ];

  # The upstream pacing fixture exercises real Mach timers. The Darwin
  # sandbox clamps their wakeups to milliseconds and is not representative of
  # the host runtime; Linux keeps the sandbox enabled.
  __noChroot = stdenv.hostPlatform.isDarwin;

  strictDeps = true;

  nativeBuildInputs = [
    cmake
    ninja
  ];

  buildInputs = [ sdl3 ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  doCheck = true;
  checkPhase = ''
    runHook preCheck

    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      /usr/sbin/taskpolicy -B -p $$
    ''}
    ctest --output-on-failure -j1

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/libexec/gt4recomp-host"
    find . -maxdepth 1 -type f -perm -111 \
      -exec install -m755 {} "$out/libexec/gt4recomp-host/" \;
    find . -maxdepth 1 -type f -name '*.a' \
      -exec install -m644 {} "$out/libexec/gt4recomp-host/" \;

    install -Dm644 ${finalAttrs.src}/README.md "$out/share/doc/gt4recomp-host/README.md"
    install -Dm644 ${finalAttrs.src}/LICENSE "$out/share/licenses/gt4recomp-host/LICENSE"
    install -Dm644 ${finalAttrs.src}/native/THIRD_PARTY.md "$out/share/doc/gt4recomp-host/THIRD_PARTY.md"
    install -Dm644 ${finalAttrs.src}/docs/linux/HOST-BUILD.md "$out/share/doc/gt4recomp-host/HOST-BUILD.md"

    runHook postInstall
  '';

  passthru = {
    hostTests = finalAttrs.finalPackage;
    updateScript = writeShellApplication {
      name = "update-gt4recomp-host";
      runtimeInputs = [
        cacert
        git
        nix
        python3
      ];
      text = ''
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        root="$(${lib.getExe git} rev-parse --show-toplevel)"
        export GT4RECOMP_HOST_PACKAGE="$root/by-name/gt/gt4recomp-host/package.nix"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "GT4Recomp host-side build and test suite for Linux and macOS";
    longDescription = ''
      Builds the platform-neutral host libraries and their upstream CTest
      fixtures from the task/074-linux-host-build port. On Darwin this
      verifies the expanded host layer without requiring the game runtime's
      Vulkan presentation path. The full playable GT4Recomp game remains
      Linux-only until the upstream port grows a macOS game host.
    '';
    homepage = "https://github.com/escarneiro/gt4-staticrecomp/tree/task/074-linux-host-build";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
