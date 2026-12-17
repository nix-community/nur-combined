# Wraps swiftPackages.stdenv.mkDerivation with swift and swiftpm, whose hook
# builds with `swift build` and installs the executables. The check phase runs
# `swift test` (only with test targets) in its own scratch path, .build-test, as
# it rebuilds every module with testing enabled. `swiftpmDeps` is built from
# Package.resolved (read from the source, or `resolved`), so a hash isn't
# needed.
#
# Every dependency is fetched at the commit pinned in Package.resolved with
# builtins.fetchGit during evaluation (see ./deps.nix). The dependency
# derivation is named without the version, and only changes with the pins.
# Without Package.resolved (no dependencies), `swiftpmDeps` is null.
#
# Only git dependencies are supported, and binary targets aren't, as their
# checksums are in the dependency's manifest. With `swiftpmDepsHash`,
# `swiftpmDeps` is fetched with nixpkgs' fetchSwiftPMDeps instead, which
# supports binary targets and doesn't read the source during evaluation.
#
# The dependencies are compiled in a separate derivation (`swiftpmArtifacts`),
# from a copy of the source with only the manifests (see ./stubSrc.nix) and an
# empty stub for each target (see ./stubs.sh), whose .build directory is
# restored (with .build-test) before the build. Source changes and version bumps
# then only rebuild the package's own targets, whose sources are touched, as
# they're older than the stubs. The check phase runs there too, against the
# stubs, so the dependencies are built for testing as well. SwiftPM records
# absolute paths, so it's only done on Linux, where the build directory is
# always the same, and not with `swiftpmDepsHash`, which would need the source
# during evaluation. The timestamps in .build have to stay exact, so it's
# archived in the pax format, which keeps nanoseconds.
{
  callPackage,
  fetchSwiftPMDeps,
  jq,
  lib,
  stdenv,
  swiftPackages,
  zstd,
}:

let
  mkSwiftpmDeps = callPackage ./deps.nix { };
  mkStubSrc = callPackage ./stubSrc.nix { };

  # attributes that are specific to the real source or output. The check phase
  # is kept, so the dependencies of the tests are built too. It runs against the
  # stubs, so it can't rely on other source files, override it with
  # `swiftpmArtifactsArgs.checkPhase` if it does.
  #
  # The install check's inputs are kept, but not its phase (see below).
  artifactsExcludedArgs = [
    "src"
    "srcs"
    "resolved"
    "swiftpmDeps"
    "swiftpmDepsHash"
    "swiftpmArtifacts"
    "swiftpmArtifactsArgs"
    "patches"
    "preUnpack"
    "unpackPhase"
    "postUnpack"
    "prePatch"
    "patchPhase"
    "postPatch"
    "preConfigure"
    "postConfigure"
    "preBuild"
    "buildPhase"
    "postBuild"
    "preInstall"
    "installPhase"
    "postInstall"
    "preInstallCheck"
    "installCheckPhase"
    "postInstallCheck"
    "outputs"
    "separateDebugInfo"
    "preFixup"
    "fixupPhase"
    "postFixup"
    "passthru"
    "meta"
    "name"
    "pname"
    "version"
  ];

  stripHash =
    name:
    if builtins.match "[0-9a-z]{32}-.*" name != null then builtins.substring 33 (-1) name else name;

  # path of a file relative to the unpacked source, inside `src`
  srcPath =
    {
      src,
      sourceRoot ? null,
    }:
    file:
    lib.concatStringsSep "/" (
      [ "${src}" ]
      ++ lib.optionals (sourceRoot != null) (lib.drop 1 (lib.splitString "/" sourceRoot))
      ++ [ file ]
    );

  mkSwiftPackage = lib.extendMkDerivation {
    constructDrv = swiftPackages.stdenv.mkDerivation;

    excludeDrvArgNames = [
      "resolved"
      "swiftpmArtifactsArgs"
      "swiftpmDepsHash"
    ];

    extendDrvArgs =
      _finalAttrs:
      {
        src,
        sourceRoot ? null,
        # path to Package.resolved, to read it from somewhere other than the source.
        # It's copied over the source's
        resolved ? srcPath { inherit src sourceRoot; } "Package.resolved",
        # hash of fetchSwiftPMDeps, to fetch the dependencies without reading
        # Package.resolved during evaluation. "" to get it from the hash mismatch.
        swiftpmDepsHash ? null,
        # extra arguments for the artifacts derivation
        swiftpmArtifactsArgs ? { },
        doCheck ? true,
        nativeBuildInputs ? [ ],
        meta ? { },
        ...
      }@args:

      assert lib.assertMsg (
        swiftpmDepsHash == null || !(args ? resolved)
      ) "mkSwiftPackage: resolved isn't used with swiftpmDepsHash";

      let
        pname = args.pname or (lib.getName args.name);

        hasResolved = args ? resolved || builtins.pathExists resolved;

        swiftpmDeps =
          args.swiftpmDeps or (
            if swiftpmDepsHash != null then
              fetchSwiftPMDeps (
                {
                  # with the version, a stale hash fails when the version changes
                  # rather than reusing the old dependencies
                  name = lib.concatStringsSep "-" (
                    [ pname ] ++ lib.optional (args ? version) args.version ++ [ "swiftpm-deps" ]
                  );
                  inherit src;
                  hash = swiftpmDepsHash;
                }
                # attributes that can change Package.resolved's location or contents
                // lib.intersectAttrs {
                  sourceRoot = null;
                  prePatch = null;
                  patches = null;
                  postPatch = null;
                } args
              )
            else if hasResolved then
              mkSwiftpmDeps { inherit pname resolved; }
            else
              null
          );

        swiftpmArtifacts = mkSwiftPackage (
          removeAttrs args artifactsExcludedArgs
          // {
            # without the version, which would change the output path
            name = "${pname}-swiftpm-artifacts";

            src = mkStubSrc {
              inherit src;
              name = stripHash (baseNameOf (builtins.unsafeDiscardStringContext "${src}"));
            };

            inherit swiftpmDeps;
            swiftpmArtifacts = null;

            # Package.resolved is added by its contents, so it doesn't depend on
            # the source
            postPatch = ''
              source ${./stubs.sh}
              swiftpmStubTargets "$PWD"
            ''
            + lib.optionalString hasResolved ''
              cp --no-preserve=mode ${builtins.toFile "Package.resolved" (builtins.unsafeDiscardStringContext (builtins.readFile resolved))} Package.resolved
            '';

            installPhase = ''
              runHook preInstall

              mkdir -p $out
              tar --create --format=posix --sort=name --owner=0 --group=0 --numeric-owner \
                .build $(if [ -d .build-test ]; then echo .build-test; fi) \
                | zstd -T$NIX_BUILD_CORES -o $out/build.tar.zst

              runHook postInstall
            '';

            dontFixup = true;
          }
          # stdenv adds the install check's inputs to the build's with
          # `doInstallCheck`, and the SwiftPM hook passes the include
          # directories of every input to the C targets. Without them, the
          # dependencies' C targets would be compiled with different flags,
          # and the package would compile them again. `doInstallCheck` is kept
          # so they're added in the same way, and the phase does nothing
          // lib.optionalAttrs (args.doInstallCheck or false) {
            installCheckPhase = "true";
          }
          // swiftpmArtifactsArgs
        );
      in
      {
        inherit swiftpmDeps;

        swiftpmArtifacts =
          args.swiftpmArtifacts
            or (if stdenv.buildPlatform.isLinux && swiftpmDepsHash == null then swiftpmArtifacts else null);

        preBuild = ''
          if [ -n "''${swiftpmArtifacts-}" ]; then
            echo "Restoring SwiftPM artifacts from $swiftpmArtifacts"
            zstd -d "$swiftpmArtifacts/build.tar.zst" --stdout | tar --extract

            # the stubs were compiled after the real sources' timestamps (1970 in
            # the store), and can have the same names (main.swift), so the real
            # sources are made newer for SwiftPM to compile them
            find . \( -path ./.build -o -path ./.build-test -o -path ./Packages \) -prune \
              -o -type f -exec touch {} +
          fi
        ''
        + args.preBuild or "";

        inherit doCheck;

        # swiftpmCheckPhase, in its own scratch path: `swift test` enables testing
        # for every module, which rebuilds them, and the build phase's modules
        # (and the restored artifacts) would be replaced. It fails without test
        # targets, so it only runs with them
        checkPhase =
          args.checkPhase or ''
            runHook preCheck

            if swift package --disable-sandbox dump-package | jq --exit-status 'any(.targets[]; .type == "test")' > /dev/null; then
              mkdir -p .build-test
              if [ -e .build/workspace-state.json ]; then
                cp .build/workspace-state.json .build-test/
              fi

              local buildCores=1
              if [ "''${enableParallelBuilding-1}" ]; then
                buildCores="$NIX_BUILD_CORES"
              fi

              local flagsArray=(
                -j "$buildCores"
                -c "''${swiftpmBuildConfig-release}"
                --scratch-path .build-test
              )
              concatTo flagsArray swiftpmFlags swiftpmFlagsArray
              ${lib.optionalString stdenv.hostPlatform.isDarwin ''
                # XCTest needs Xcode on Darwin
                flagsArray+=(--disable-xctest)
              ''}
              echoCmd 'check flags' "''${flagsArray[@]}"
              TERM=dumb swift test --disable-sandbox "''${flagsArray[@]}"
            else
              echo "no test targets, skipping swift test"
            fi

            runHook postCheck
          '';

        postPatch =
          lib.optionalString (args ? resolved) ''
            cp --no-preserve=mode ${resolved} Package.resolved
          ''
          + args.postPatch or "";

        nativeBuildInputs = nativeBuildInputs ++ [
          jq
          swiftPackages.swift
          swiftPackages.swiftpm
          zstd
        ];

        meta = {
          inherit (swiftPackages.swift.meta) platforms;
        }
        // meta;
      };
  };
in
mkSwiftPackage
