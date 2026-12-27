# Wraps stdenv.mkDerivation with blood, building an executable with
# `blood build --release`. `bloodDeps` is built from package.lock (read from the
# source, or `lock`), so a hash isn't needed.
#
# Every dependency is fetched at the commit pinned in package.lock with
# builtins.fetchGit during evaluation (see ./deps.nix). The dependency
# derivation is named without the version, and only changes with the pins.
# Without package.lock (no dependencies), `bloodDeps` is null.
#
# With `bloodDepsHash`, `bloodDeps` is fetched with `blood pkg fetch` instead, so
# the source isn't read during evaluation (no import from derivation).
#
# The dependencies aren't compiled in a separate derivation: blood only compiles
# the functions that are reachable from the entry, so there's nothing to compile
# without the package's own source.
#
# blood runs on the build platform, and builds for the host platform with
# `--target` when it's another one. musl executables are always static.
{
  blood,
  buildPackages,
  cacert,
  callPackage,
  gitMinimal,
  lib,
  runCommandLocal,
  stdenv,
  stdenvNoCC,
}:

let
  inherit (stdenv) buildPlatform hostPlatform;

  defaultBlood = blood;

  mkBloodDeps = callPackage ./deps.nix { };

  isCross = hostPlatform.config != buildPlatform.config;

  # for the host platform, blood's clang is for the build platform
  inherit (buildPackages.llvmPackages_23) bintools clang;

  # only lld, as bintools would replace the stdenv's
  bloodLinker = runCommandLocal "blood-linker" { } ''
    mkdir -p $out/bin
    ln -s ${bintools}/bin/${bintools.targetPrefix}ld.lld $out/bin/
  '';

  # blood looks for musl in usr/lib/<arch>-linux-musl, and clang links libgcc_eh. A
  # gcc without shared libraries (pkgsStatic) has it in libgcc instead
  muslSysroot = runCommandLocal "blood-musl-sysroot" { } ''
    lib=$out/usr/lib/${hostPlatform.parsed.cpu.name}-linux-musl
    mkdir -p "$lib"
    ln -s ${lib.getLib stdenv.cc.libc}/lib/* "$lib"

    libgcc=$(echo ${stdenv.cc.cc}/lib/gcc/*/*/libgcc.a)
    if [ ! -e "''${libgcc%.a}_eh.a" ]; then
      ln -s "$libgcc" "$lib/libgcc_eh.a"
    fi
  '';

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

  fetchBloodDeps =
    {
      blood,
      hash,
      pname,
      ...
    }@args:
    stdenvNoCC.mkDerivation (
      removeAttrs args [
        "blood"
        "hash"
        "pname"
      ]
      // {
        # without the version, the output path doesn't change with it
        name = "${pname}-blood-deps";

        nativeBuildInputs = [
          blood
          cacert
          gitMinimal
        ];

        dontConfigure = true;
        dontBuild = true;

        installPhase = ''
          runHook preInstall

          export HOME=$(mktemp -d)
          export GIT_SSL_CAINFO=$NIX_SSL_CERT_FILE
          mkdir -p $out
          BLOOD_PKG_CACHE=$out blood pkg fetch

          # the git repositories aren't reproducible, and only used to fetch
          rm -rf $out/git $out/ffi-symbols

          runHook postInstall
        '';

        dontFixup = true;
        outputHashMode = "recursive";
        outputHash = hash;
        outputHashAlgo = if hash == "" then "sha256" else null;
      }
    );
in

lib.extendMkDerivation {
  constructDrv = stdenv.mkDerivation;

  excludeDrvArgNames = [
    "blood"
    "bloodDepsHash"
    "entry"
    "lock"
  ];

  extendDrvArgs =
    finalAttrs:
    {
      src,
      sourceRoot ? null,
      # the compiler, which has to run on the build platform
      blood ? defaultBlood,
      # what to build, e.g. "app.main". null builds the `entry` in package.blood,
      # which workspaces don't have
      entry ? null,
      # path to package.lock, to read it from somewhere other than the source.
      # It's copied over the source's
      lock ? srcPath { inherit src sourceRoot; } "package.lock",
      # hash of `blood pkg fetch`, to fetch the dependencies without reading
      # package.lock during evaluation. "" to get it from the hash mismatch.
      bloodDepsHash ? null,
      doCheck ? true,
      nativeBuildInputs ? [ ],
      meta ? { },
      ...
    }@args:

    assert lib.assertMsg (
      bloodDepsHash == null || !(args ? lock)
    ) "mkBloodPackage: lock isn't used with bloodDepsHash";

    let
      pname = args.pname or (lib.getName args.name);
    in
    {
      bloodDeps =
        args.bloodDeps or (
          if bloodDepsHash != null then
            fetchBloodDeps (
              {
                inherit blood pname src;
                hash = bloodDepsHash;
              }
              # attributes that can change package.lock's location or contents
              // lib.intersectAttrs {
                sourceRoot = null;
                prePatch = null;
                patches = null;
                postPatch = null;
              } args
            )
          else if args ? lock || builtins.pathExists lock then
            mkBloodDeps { inherit pname lock; }
          else
            null
        );

      # `blood test` only builds for the build platform
      doCheck = doCheck && !isCross;

      nativeBuildInputs = nativeBuildInputs ++ [ blood ];

      postPatch =
        lib.optionalString (args ? lock) ''
          cp --no-preserve=mode ${lock} package.lock
        ''
        + args.postPatch or "";

      # set here rather than as attributes, so they aren't set in development shells
      postConfigure = ''
        export HOME=$(mktemp -d)
        export BLOOD_JOBS="''${BLOOD_JOBS:-$NIX_BUILD_CORES}"
        if [ -n "''${bloodDeps-}" ]; then
          # blood only uses a cache owned by the user that runs it
          export BLOOD_PKG_CACHE="$HOME/blood-deps"
          cp -r "$bloodDeps" "$BLOOD_PKG_CACHE"
          chmod -R u+w "$BLOOD_PKG_CACHE"
        fi
      ''
      # the wrapped lld, blood's doesn't add the libraries in buildInputs to the
      # RPATH
      + lib.optionalString hostPlatform.isLinux ''
        export PATH=${bloodLinker}/bin:$PATH
      ''
      + lib.optionalString isCross ''
        export BLOOD_CC=${clang}/bin/${clang.targetPrefix}clang
      ''
      + lib.optionalString (isCross && hostPlatform.isMusl) ''
        export BLOOD_MUSL_SYSROOT=${muslSysroot}
      ''
      + args.postConfigure or "";

      buildPhase =
        args.buildPhase or ''
          runHook preBuild

          mkdir -p "$NIX_BUILD_TOP/blood-out"
          local flagsArray=(
            --release
            ${lib.optionalString isCross "--target ${hostPlatform.config}"}
            -o "$NIX_BUILD_TOP/blood-out/"${lib.escapeShellArg finalAttrs.meta.mainProgram}
          )
          concatTo flagsArray bloodBuildFlags bloodBuildFlagsArray
          echoCmd 'build flags' "''${flagsArray[@]}"
          blood build ${lib.optionalString (entry != null) (lib.escapeShellArg entry)} "''${flagsArray[@]}"

          runHook postBuild
        '';

      # `blood test` fails without tests, so it only runs with them
      checkPhase =
        args.checkPhase or ''
          runHook preCheck

          local tests
          if ! tests=$(blood test --list 2>&1) && [[ $tests == *"no matching tests"* ]]; then
            echo "no tests, skipping blood test"
          else
            local flagsArray=()
            concatTo flagsArray bloodTestFlags bloodTestFlagsArray
            echoCmd 'check flags' "''${flagsArray[@]}"
            blood test "''${flagsArray[@]}"
          fi

          runHook postCheck
        '';

      installPhase =
        args.installPhase or ''
          runHook preInstall

          install -Dm755 -t $out/bin "$NIX_BUILD_TOP"/blood-out/*

          runHook postInstall
        '';

      meta = {
        mainProgram = pname;
        # the linker for darwin is only available on darwin
        platforms = lib.filter (lib.hasSuffix "-${buildPlatform.parsed.kernel.name}") blood.meta.platforms;
      }
      // meta;
    };
}
