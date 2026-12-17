{
  pkgs,
}:

let
  inherit (pkgs) lib;

  # depends on swift-argument-parser and swift-numerics (with a C target) from
  # git, and on greeting/ by path
  src = builtins.path {
    name = "source";
    path = ./fixture;
  };

  # without Package.resolved, which is passed as `resolved`, and with a new
  # directory, which isn't a package
  bumpedSrc = pkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    rm $out/Package.resolved
    substituteInPlace $out/Sources/Fixture/Fixture.swift --replace-fail 'var name = "swift"' 'var name = "bumped swift"'
    mkdir $out/Sources/Fixture/Extra
    echo '// bumped' > $out/Sources/Fixture/Extra/Extra.swift
  '';

  # fails if the build (after the artifacts were restored) didn't compile the
  # package's own targets, or compiled a dependency again
  assertOnlyPackageBuilt = ''
    if [ -n "$swiftpmArtifacts" ]; then
      changed() {
        find .build $(if [ -d .build-test ]; then echo .build-test; fi) \
          -newer "$NIX_BUILD_TOP/restored" -ipath "$1" -print
      }
      if ! changed '*fixture*.o' | grep --quiet .; then
        echo "the package wasn't built" >&2
        exit 1
      fi
      if changed '*ArgumentParser*' | grep . || changed '*Numerics*' | grep . || changed '*RealModule*' | grep .; then
        echo "the dependency was rebuilt" >&2
        exit 1
      fi
    fi
  '';

  mkFixture =
    args:
    pkgs.mkSwiftPackage (
      {
        pname = "fixture";
        version = "1.0.0";
        inherit src;
        meta.mainProgram = "fixture";

        # an input with headers, which the SwiftPM hook passes to the C targets.
        # The artifacts need it too, or the package compiles numerics' C target
        # again
        doInstallCheck = true;
        nativeInstallCheckInputs = [ pkgs.zlib ];
        installCheckPhase = ''
          runHook preInstallCheck
          $out/bin/fixture > /dev/null
          runHook postInstallCheck
        '';

        # runs after the artifacts are restored
        preBuild = ''
          touch "$NIX_BUILD_TOP/restored"
        '';

        # after both the build and check phases, only the package's own targets
        # were compiled
        preInstall = assertOnlyPackageBuilt;
      }
      // args
    );

  fixture = mkFixture {
    # the tests were built. Not in postCheck, which would change the artifacts,
    # as the check phase runs there too
    postInstall = ''
      test -e .build-test/release/FixtureTests.swiftmodule
    '';
  };

  # a check built from the package restores the artifacts too, with the same
  # inputs, so it doesn't compile the dependencies again
  mkCheckFrom =
    name: package:
    pkgs.mkCheck name {
      src = package;
      script = ''
        flagsArray=(-c release)
        concatTo flagsArray swiftpmFlags swiftpmFlagsArray
        TERM=dumb swift build --disable-sandbox "''${flagsArray[@]}"

        ${assertOnlyPackageBuilt}
      '';
    };

  # with the install check's inputs
  fromPackage = mkCheckFrom "mkSwiftPackage-check-from-package" fixture;

  # without the check's inputs (with headers), which the package and its
  # artifacts don't have
  fromUnchecked = mkCheckFrom "mkSwiftPackage-check-from-unchecked" (mkFixture {
    doCheck = false;
    nativeCheckInputs = [ pkgs.bzip2 ];
  });

  # with the check's inputs, which only the artifacts have. The package itself
  # compiles the dependencies again
  fromCheckedArtifacts = mkCheckFrom "mkSwiftPackage-check-from-checked-artifacts" (mkFixture {
    doCheck = false;
    nativeCheckInputs = [ pkgs.bzip2 ];
    swiftpmArtifactsArgs.doCheck = true;
    preInstall = "";
  });

  bumped = mkFixture {
    version = "1.1.0";
    src = bumpedSrc;
    resolved = ./fixture/Package.resolved;
  };

  nodeps = mkFixture {
    src = builtins.path {
      name = "source";
      path = ./fixture-nodeps;
    };
  };

  # fetched with fetchSwiftPMDeps
  hashed = mkFixture {
    swiftpmDepsHash = "sha256-+KuaDfmSUHjT9zr0g1A5qcZgygf5OFbnPLSsksAXSBA=";
    doCheck = false;
  };

  # the source isn't read during evaluation, so it's never built
  hashedUnbuildable = mkFixture {
    src = pkgs.runCommand "source" { } "exit 1";
    swiftpmDepsHash = "sha256-+KuaDfmSUHjT9zr0g1A5qcZgygf5OFbnPLSsksAXSBA=";
  };

  hashedWithResolved = mkFixture {
    swiftpmDepsHash = "sha256-+KuaDfmSUHjT9zr0g1A5qcZgygf5OFbnPLSsksAXSBA=";
    resolved = ./fixture/Package.resolved;
  };

  resolvedJSON = lib.importJSON ./fixture/Package.resolved;
  withResolved =
    lock: mkFixture { resolved = builtins.toFile "Package.resolved" (builtins.toJSON lock); };

  # the schema of Package.resolved version 1
  resolvedV1 = withResolved {
    object.pins = map (pin: {
      package = pin.identity;
      repositoryURL = pin.location;
      inherit (pin) state;
    }) resolvedJSON.pins;
    version = 1;
  };

  registry = withResolved (
    resolvedJSON
    // {
      pins = [
        {
          identity = "apple.swift-argument-parser";
          kind = "registry";
          location = "";
          state.version = "1.8.2";
        }
      ];
    }
  );

  sameName = withResolved (
    resolvedJSON
    // {
      pins = resolvedJSON.pins ++ [
        (lib.head resolvedJSON.pins // { location = "https://example.com/fork/swift-argument-parser.git"; })
      ];
    }
  );

  inherit (pkgs.stdenv.buildPlatform) isLinux;
in
# the dependencies don't change with the version or the sources
assert fixture.swiftpmDeps.outPath == bumped.swiftpmDeps.outPath;
assert fixture.outPath != bumped.outPath;
# the artifacts neither, only on Linux and without a hash
assert
  if isLinux then
    fixture.swiftpmArtifacts.outPath == bumped.swiftpmArtifacts.outPath
  else
    fixture.swiftpmArtifacts == null;
assert hashed.swiftpmArtifacts == null;
assert fixture.swiftpmDeps.outPath == resolvedV1.swiftpmDeps.outPath;
assert nodeps.swiftpmDeps == null;
assert !(builtins.tryEval registry.drvPath).success;
assert !(builtins.tryEval sameName.drvPath).success;
assert (builtins.tryEval hashedUnbuildable.drvPath).success;
assert !(builtins.tryEval hashedWithResolved.drvPath).success;
{
  build = pkgs.runCommand "mkSwiftPackage-build" { } ''
    test "$(${lib.getExe fixture})" = "hello from swift"
    test "$(${lib.getExe fixture} --name nix)" = "hello from nix"
    test "$(${lib.getExe bumped})" = "hello from bumped swift"
    test "$(${lib.getExe nodeps})" = "hello from swift"
    test "$(${lib.getExe hashed})" = "hello from swift"
    touch $out
  '';

  check-from-package = fromPackage;
  check-from-unchecked = fromUnchecked;
  check-from-checked-artifacts = fromCheckedArtifacts;
}
