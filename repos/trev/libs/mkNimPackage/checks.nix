{
  pkgs,
  self,
}:

let
  # cross builds need the libs in pkgsCross
  testPkgs = pkgs.extend self.overlays.libs;
  inherit (testPkgs) lib;

  # depends on jsony, which has a srcDir, and on unittest2 in its tests, which
  # doesn't
  src = builtins.path {
    name = "source";
    path = ./fixture;
  };

  # without nimble.lock, which is passed as `lock`
  bumpedSrc = testPkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    rm $out/nimble.lock
    substituteInPlace $out/src/fixture.nim --replace-fail '"name": "nim"' '"name": "bumped nim"'
  '';

  mkFixture =
    pkgs': args:
    pkgs'.mkNimPackage (
      {
        pname = "fixture";
        version = "1.0.0";
        inherit src;
        meta.mainProgram = "fixture";
      }
      // args
    );

  # fails if the tests didn't run
  fixture = mkFixture testPkgs {
    postCheck = ''
      touch "$NIX_BUILD_TOP/checked"
    '';
    preInstall = ''
      test -e "$NIX_BUILD_TOP/checked"
    '';
  };

  bumped = mkFixture testPkgs {
    version = "1.1.0";
    src = bumpedSrc;
    lock = ./fixture/nimble.lock;
  };

  nodeps = mkFixture testPkgs {
    src = builtins.path {
      name = "source";
      path = ./fixture-nodeps;
    };
  };

  # a library has no `bin`, and installs its source
  library = mkFixture testPkgs {
    src = builtins.path {
      name = "source";
      path = ./fixture-library;
    };
    nimCopySources = true;
    meta = { };
  };

  aarch64 = mkFixture testPkgs.pkgsCross.aarch64-multiplatform { };

  # a check built from the package finds the dependencies in config.nims
  checkFromPackage = testPkgs.mkCheck "mkNimPackage-check-from-package" {
    src = fixture;
    script = ''
      nim check --hints:off src/fixture.nim
      nim check --hints:off tests/test_fixture.nim
    '';
  };

  lockJSON = lib.importJSON ./fixture/nimble.lock;
  withLock =
    lock: mkFixture testPkgs { lock = builtins.toFile "nimble.lock" (builtins.toJSON lock); };

  mercurial = withLock (
    lockJSON
    // {
      packages.jsony = lockJSON.packages.jsony // {
        downloadMethod = "hg";
      };
    }
  );

  # nimOverrides add the C libraries of the locked packages they name, here
  # without fetching them
  overridden = mkFixture testPkgs {
    nimbleDeps = testPkgs.emptyDirectory // {
      packages.sdl2 = lockJSON.packages.jsony;
    };
  };
in
# the dependencies don't change with the version or the sources
assert fixture.nimbleDeps.outPath == bumped.nimbleDeps.outPath;
assert fixture.outPath != bumped.outPath;
assert nodeps.nimbleDeps == null;
assert
  lib.attrNames fixture.nimbleDeps.packages == [
    "jsony"
    "unittest2"
  ];
assert lib.elem "-d:NimblePkgVersion=1.0.0" fixture.nimFlags;
# stdenv keeps the dev outputs of the inputs
assert lib.elem (lib.getName testPkgs.SDL2) (map lib.getName overridden.buildInputs);
assert !(builtins.tryEval mercurial.drvPath).success;
{
  build = testPkgs.runCommand "mkNimPackage-build" { nativeBuildInputs = [ testPkgs.file ]; } ''
    test "$(${lib.getExe fixture})" = "hello from nim"
    test "$(${lib.getExe fixture} --version)" = "1.0.0"
    test "$(${lib.getExe bumped})" = "hello from bumped nim"
    test "$(${lib.getExe bumped} --version)" = "1.1.0"
    test "$(${lib.getExe nodeps})" = "hello from nim"
    test -f ${library}/src/fixture.nim
    test -f ${library}/fixture.nimble
    file -L ${lib.getExe aarch64} | grep -q 'ARM aarch64'
    touch $out
  '';

  check-from-package = checkFromPackage;
}
