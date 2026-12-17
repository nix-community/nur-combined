# Wraps swiftPackages.stdenv.mkDerivation with swift and swiftpm, whose hook
# builds with `swift build`, checks with `swift test` (only with test targets)
# and installs the executables. `swiftpmDeps` is built from Package.resolved
# (read from the source, or `resolved`), so a hash isn't needed.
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
{
  callPackage,
  fetchSwiftPMDeps,
  jq,
  lib,
  swiftPackages,
}:

let
  mkSwiftpmDeps = callPackage ./deps.nix { };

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
in

lib.extendMkDerivation {
  constructDrv = swiftPackages.stdenv.mkDerivation;

  excludeDrvArgNames = [
    "resolved"
    "swiftpmDepsHash"
  ];

  extendDrvArgs =
    finalAttrs:
    {
      src,
      sourceRoot ? null,
      # path to Package.resolved, to read it from somewhere other than the source.
      # It's copied over the source's
      resolved ? srcPath { inherit src sourceRoot; } "Package.resolved",
      # hash of fetchSwiftPMDeps, to fetch the dependencies without reading
      # Package.resolved during evaluation. "" to get it from the hash mismatch.
      swiftpmDepsHash ? null,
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
    in
    {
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
          else if args ? resolved || builtins.pathExists resolved then
            mkSwiftpmDeps { inherit pname resolved; }
          else
            null
        );

      inherit doCheck;

      # swift test fails without test targets
      checkPhase =
        args.checkPhase or ''
          if swift package --disable-sandbox dump-package | jq --exit-status 'any(.targets[]; .type == "test")' > /dev/null; then
            swiftpmCheckPhase
          else
            runHook preCheck
            echo "no test targets, skipping swift test"
            runHook postCheck
          fi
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
      ];

      meta = {
        inherit (swiftPackages.swift.meta) platforms;
      }
      // meta;
    };
}
