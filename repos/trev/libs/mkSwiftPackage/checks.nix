{
  pkgs,
}:

let
  inherit (pkgs) lib;

  # depends on swift-argument-parser from git, and on greeting/ by path
  src = builtins.path {
    name = "source";
    path = ./fixture;
  };

  # without Package.resolved, which is passed as `resolved`
  bumpedSrc = pkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    rm $out/Package.resolved
    substituteInPlace $out/Sources/Fixture/Fixture.swift --replace-fail 'var name = "swift"' 'var name = "bumped swift"'
  '';

  mkFixture =
    args:
    pkgs.mkSwiftPackage (
      {
        pname = "fixture";
        version = "1.0.0";
        inherit src;
        meta.mainProgram = "fixture";
      }
      // args
    );

  fixture = mkFixture {
    # the tests were built and ran
    postCheck = ''
      test -e .build/release/FixtureTests.swiftmodule
    '';
  };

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
    swiftpmDepsHash = "sha256-Dy5m0Nrb0qML8ITbgyhO7ea8/kuAnh31lzfTWlsv7QM=";
    doCheck = false;
  };

  # the source isn't read during evaluation, so it's never built
  hashedUnbuildable = mkFixture {
    src = pkgs.runCommand "source" { } "exit 1";
    swiftpmDepsHash = "sha256-Dy5m0Nrb0qML8ITbgyhO7ea8/kuAnh31lzfTWlsv7QM=";
  };

  hashedWithResolved = mkFixture {
    swiftpmDepsHash = "sha256-Dy5m0Nrb0qML8ITbgyhO7ea8/kuAnh31lzfTWlsv7QM=";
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
in
# the dependencies don't change with the version or the sources
assert fixture.swiftpmDeps.outPath == bumped.swiftpmDeps.outPath;
assert fixture.outPath != bumped.outPath;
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
}
