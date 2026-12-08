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

clangStdenv.mkDerivation (
  finalAttrs:
  {
    pname = "gt4recomp-launcher";
    version = "1.3.1-unstable-2026-12-06";

    src = fetchFromGitHub {
      owner = "escarneiro";
      repo = "gt4-staticrecomp";
      rev = "2a2c57e46daecda3553c38626da1c3a7378ccdd0";
      hash = "sha256-vnjVAIwomIRIQATYVfdyYYuogBZ83HP5m1PFJAz2npQ=";
    };

    patches = [
      ./0001-darwin-host-build.patch
      # The sampler fixture includes native/hw_gs/lod/hw_gs_lod.hpp but upstream
      # registers it with the CoreGS 3 core targets, before hw_gs_lod exists.
      ./0002-coregs3-sampler-after-lod.patch
    ];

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

      mkdir -p "$out/libexec/gt4recomp-launcher"
      find . -maxdepth 1 -type f -perm -111 \
        -exec install -m755 {} "$out/libexec/gt4recomp-launcher/" \;
      find . -maxdepth 1 -type f -name '*.a' \
        -exec install -m644 {} "$out/libexec/gt4recomp-launcher/" \;

      install -Dm644 ${finalAttrs.src}/README.md "$out/share/doc/gt4recomp-launcher/README.md"
      install -Dm644 ${finalAttrs.src}/LICENSE "$out/share/licenses/gt4recomp-launcher/LICENSE"
      install -Dm644 ${finalAttrs.src}/native/THIRD_PARTY.md "$out/share/doc/gt4recomp-launcher/THIRD_PARTY.md"
      install -Dm644 ${finalAttrs.src}/docs/linux/L5-COREGS3.md "$out/share/doc/gt4recomp-launcher/L5-COREGS3.md"

      runHook postInstall
    '';

    passthru = {
      hostTests = finalAttrs.finalPackage;
      wgslCargoLock = ./wgsl-spirv-Cargo.lock;
      donorPin = {
        rev = "1b4808793a12c45125262fd2d5f50a9ec9f7c020";
        hash = "sha256-LA8ZQ8xVWP9/HoxYlLSh3YumbRNqYvXEaMRGNuanLRI=";
      };
      updateScript = writeShellApplication {
        name = "update-gt4recomp-launcher";
        runtimeInputs = [
          cacert
          git
          nix
          python3
        ];
        text = ''
          export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
          root="$(${lib.getExe git} rev-parse --show-toplevel)"
          export GT4RECOMP_LAUNCHER_PACKAGE="$root/by-name/gt/gt4recomp-launcher/package.nix"
          exec ${python3}/bin/python3 ${./update.py} "$@"
        '';
      };
    };

    meta = {
      description = "GT4Recomp host-side build and test suite for Linux and macOS";
      longDescription = ''
        Builds the platform-neutral host libraries and their upstream CTest
        fixtures from the upstream Linux port. On Darwin this
        verifies the expanded host layer without requiring the game runtime's
        Vulkan presentation path. The full playable GT4Recomp game remains
        Linux-only until the upstream port grows a macOS game host.
      '';
      homepage = "https://github.com/escarneiro/gt4-staticrecomp/tree/main";
      license = lib.licenses.mit;
      sourceProvenance = [ lib.sourceTypes.fromSource ];
      platforms = [ "x86_64-linux" ] ++ lib.platforms.darwin;
    };
  }
  // lib.optionalAttrs stdenv.buildPlatform.isDarwin {
    # The pacing fixture needs Mach timer wakeups finer than the sandbox allows.
    __noChroot = true;
  }
)
