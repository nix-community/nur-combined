{
  pkgs,
  self,
}:

let
  # cross builds need the libs in pkgsCross and pkgsStatic
  testPkgs = pkgs.extend self.overlays.libs;
  inherit (testPkgs) lib;
  inherit (testPkgs.stdenv.hostPlatform) isLinux;

  # depends on materials from git, which depends on noise from the same workspace,
  # and on semver in its tests
  src = builtins.path {
    name = "source";
    path = ./fixture;
  };

  # without package.lock, which is passed as `lock`
  bumpedSrc = testPkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    rm $out/package.lock
    substituteInPlace $out/main.blood $out/main_tests.blood --replace-fail 'hello from blood' 'hello from bumped blood'
  '';

  mkFixture =
    args:
    testPkgs.mkBloodPackage (
      {
        pname = "fixture";
        version = "1.0.0";
        inherit src;
      }
      // args
    );

  # fails if the tests didn't run
  fixture = mkFixture {
    preCheck = ''
      blood() {
        command blood "$@" | tee -a "$NIX_BUILD_TOP/check.log"
      }
    '';
    postCheck = ''
      grep --quiet -F 'passed=2' "$NIX_BUILD_TOP/check.log"
    '';
  };

  bumped = mkFixture {
    version = "1.1.0";
    src = bumpedSrc;
    lock = ./fixture/package.lock;
  };

  # without tests either
  nodeps = mkFixture {
    pname = "nodeps";
    src = builtins.path {
      name = "source";
      path = ./fixture-nodeps;
    };
  };

  # app/ depends on checksum/, which links zlib
  mkWorkspace =
    targetPkgs:
    targetPkgs.mkBloodPackage {
      pname = "workspace";
      version = "1.0.0";
      src = builtins.path {
        name = "source";
        path = ./fixture-workspace;
      };
      entry = "app.main";
      buildInputs = [ targetPkgs.zlib ];
      meta.mainProgram = "adler32";
    };

  workspace = mkWorkspace testPkgs;
  static = mkWorkspace testPkgs.pkgsStatic;
  aarch64 = mkWorkspace testPkgs.pkgsCross.aarch64-multiplatform;
  staticAarch64 = mkWorkspace testPkgs.pkgsCross.aarch64-multiplatform-musl.pkgsStatic;
  windows = mkWorkspace testPkgs.pkgsCross.mingw-msvcrt-x86_64;

  bloodDepsHash = "sha256-h8aNesY+vrP3WYwPIdu9umHFnGxka+SU7odHOCf8v6A=";

  # fetched with `blood pkg fetch`
  hashed = mkFixture { inherit bloodDepsHash; };

  # the source isn't read during evaluation, so it's never built
  hashedUnbuildable = mkFixture {
    src = testPkgs.runCommand "source" { } "exit 1";
    inherit bloodDepsHash;
  };

  hashedWithLock = mkFixture {
    inherit bloodDepsHash;
    lock = ./fixture/package.lock;
  };

  # package.lock with a replacement
  withLock =
    from: to:
    mkFixture {
      lock = builtins.toFile "package.lock" (
        lib.replaceStrings [ from ] [ to ] (builtins.readFile ./fixture/package.lock)
      );
    };

  local = withLock "https://github.com" "file:///github.com";
  withoutCommit = withLock "commit: " "unknown: ";
in
# the dependencies don't change with the version or the sources
assert fixture.bloodDeps.outPath == bumped.bloodDeps.outPath;
assert fixture.outPath != bumped.outPath;
assert nodeps.bloodDeps == null;
assert workspace.bloodDeps == null;
assert (builtins.tryEval hashedUnbuildable.drvPath).success;
assert !(builtins.tryEval hashedWithLock.drvPath).success;
assert !(builtins.tryEval local.drvPath).success;
assert !(builtins.tryEval withoutCommit.drvPath).success;
assert !(lib.meta.availableOn testPkgs.pkgsCross.mingw-msvcrt-x86_64.stdenv.hostPlatform windows);
{
  build = testPkgs.runCommand "mkBloodPackage-build" { } ''
    test "$(${lib.getExe fixture})" = "hello from blood"
    test "$(${lib.getExe bumped})" = "hello from bumped blood"
    test "$(${lib.getExe nodeps})" = "hello without deps"
    test "$(${lib.getExe hashed})" = "hello from blood"
    # the Adler-32 checksum of "Wikipedia"
    test "$(${workspace}/bin/adler32)" = 300286872

    # the same as `blood pkg fetch`
    diff -r ${hashed.bloodDeps} ${fixture.bloodDeps}

    ${lib.optionalString isLinux ''
      # the ELF machine, 62 for x86_64 and 183 for aarch64
      elfMachine() { od -An -tu1 -j18 -N1 "$1" | tr -d ' '; }
      test "$(${static}/bin/adler32)" = 300286872
      test "$(elfMachine ${aarch64}/bin/adler32)" = 183
      test "$(elfMachine ${staticAarch64}/bin/adler32)" = 183
      for package in ${static} ${staticAarch64}; do
        # static binaries don't have an interpreter
        if grep --quiet -F -e /ld-linux -e /ld-musl "$package/bin/adler32"; then
          echo "$package isn't static" >&2
          exit 1
        fi
      done
    ''}
    touch $out
  '';

  # a check built from the package has its dependencies too
  check-from-package = testPkgs.mkCheck "mkBloodPackage-check-from-package" {
    src = bumped;
    script = "blood check";
  };
}
