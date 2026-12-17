{
  pkgs,
}:

let
  inherit (pkgs) lib;

  # named like fetched sources, the dependency derivation uses the directory name
  src = builtins.path {
    name = "source";
    path = ./fixture;
  };

  bumpedSrc = builtins.path {
    name = "source";
    path = ./fixture-bumped;
  };

  patchedSrc = builtins.path {
    name = "source";
    path = ./fixture-patched;
  };

  mkFixture =
    args:
    pkgs.mkRustPackage (
      {
        pname = "fixture";
        version = "1.0.0";
        inherit src;

        # runs after the artifacts are restored, cargo rewrites the files of the
        # crates it compiles
        preBuild = ''
          touch "$NIX_BUILD_TOP/restored"
        '';

        # after both the build and check phases, the -tmp directories are copies
        # made by cargoInstallPostBuildHook
        preInstall = ''
          changed() {
            find target -path '*-tmp' -prune -o -newer "$NIX_BUILD_TOP/restored" -name "$1" -print
          }
          if ! changed '*fixture*' | grep --quiet .; then
            echo "the package wasn't built" >&2
            exit 1
          fi
          if changed '*cfg*if*' | grep .; then
            echo "the dependency was rebuilt" >&2
            exit 1
          fi
        '';
      }
      // args
    );

  fixture = mkFixture { };

  bumped = mkFixture {
    version = "1.1.0";
    src = bumpedSrc;
  };

  withCargoDeps = mkFixture {
    cargoDeps = null;
  };

  # paths and sources from lib.sources or lib.fileset are read through their
  # path, which works in read-only evaluation. The result has to be the same as
  # when reading their store path, including the filter, which also applies to
  # the files in excluded directories
  withPath = mkFixture { src = ./fixture; };
  withStorePath = mkFixture { src = builtins.path { path = ./fixture; }; };

  withFileset = mkFixture {
    src = lib.fileset.toSource {
      root = ./fixture;
      fileset = lib.fileset.unions [
        ./fixture/Cargo.toml
        ./fixture/Cargo.lock
        ./fixture/src
      ];
    };
  };

  withoutSrcDir = path: _: baseNameOf path != "src";
  withFilter = mkFixture {
    src = lib.cleanSourceWith {
      name = "source";
      src = ./fixture;
      filter = withoutSrcDir;
    };
  };
  withFilteredStorePath = mkFixture {
    src = builtins.path {
      name = "source";
      path = ./fixture;
      filter = withoutSrcDir;
    };
  };

  # crates that replace registry crates keep their sources, as registry crates
  # (crc32fast) are built against them. They aren't rebuilt in the package
  patched = mkFixture { src = patchedSrc; };
  withoutPatchedMacros = mkFixture {
    src = lib.cleanSourceWith {
      name = "source";
      src = ./fixture-patched;
      filter = path: _: baseNameOf path != "macros.rs";
    };
  };

  # the dependencies are built with the same check phase, against the stubs
  clippyArgs = {
    nativeCheckInputs = [ pkgs.clippy ];
    checkPhase = ''
      runHook preCheck
      cargo clippy --offline --workspace --all-targets -- -D warnings
      runHook postCheck
    '';
  };
  withClippy = mkFixture clippyArgs;

  # clippy records the workspace's Cargo.toml as an input of the kept crate it
  # lints, which isn't checked again, nor are the registry crates built against
  # it. Only on Linux, where the build directory doesn't change between builds
  patchedWithClippy = mkFixture (clippyArgs // { src = patchedSrc; });

  # a check built from the package keeps the check's inputs where the package
  # runs its check
  checkInputsOf =
    package: (pkgs.mkCheck "mkRustPackage-check-inputs" { src = package; }).nativeBuildInputs;
in
assert builtins.elem pkgs.clippy (checkInputsOf withClippy);
assert !builtins.elem pkgs.clippy (checkInputsOf (mkFixture (clippyArgs // { doCheck = false; })));
# the dependencies don't change with the version or the workspace's sources
assert fixture.cargoArtifacts.outPath == bumped.cargoArtifacts.outPath;
assert fixture.outPath != bumped.outPath;
assert !(builtins.tryEval withCargoDeps.drvPath).success;
assert withPath.cargoArtifacts.outPath == withStorePath.cargoArtifacts.outPath;
assert withFileset.cargoArtifacts.outPath == fixture.cargoArtifacts.outPath;
assert withFilter.cargoArtifacts.outPath == withFilteredStorePath.cargoArtifacts.outPath;
assert withFilter.cargoArtifacts.outPath != fixture.cargoArtifacts.outPath;
assert patched.cargoArtifacts.outPath != withoutPatchedMacros.cargoArtifacts.outPath;
{
  build = pkgs.runCommand "mkRustPackage-build" { } ''
    test "$(${fixture}/bin/fixture)" = "hello from unix"
    test "$(${bumped}/bin/fixture)" = "hello from bumped unix"
    test "$(${withClippy}/bin/fixture)" = "hello from unix"
    test "$(${patched}/bin/fixture)" = "hello from unix 5a6ab6ee"
    ${lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      test "$(${patchedWithClippy}/bin/fixture)" = "hello from unix 5a6ab6ee"
    ''}

    # the vendor directory is remapped in the dependencies' panic locations
    panic=$(${fixture}/bin/fixture panic 2>&1 || true)
    if [[ $panic != *"panicked at /cargo-vendor/smallvec-"* ]]; then
      echo "$panic" >&2
      exit 1
    fi

    touch $out
  '';
}
