{
  pkgs,
  self,
}:

let
  testPkgs = pkgs.extend self.overlays.libs;

  # named like fetched sources, the dependency derivation uses the directory name
  src = builtins.path {
    name = "source";
    path = ./fixture;
  };

  bumpedSrc = testPkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    substituteInPlace $out/main.go --replace-fail '"fmt"' '"fmt" // bumped'
  '';

  # a comment in the locally replaced module, which keeps the binary's output
  depBumpedSrc = testPkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    echo '// bumped' >> $out/dep/dep.go
  '';

  depModBumpedSrc = testPkgs.runCommand "source" { } ''
    cp -r ${src} $out
    chmod -R u+w $out
    echo '// bumped' >> $out/dep/go.mod
  '';

  # checks that the packages in `cached` are restored from the dependency
  # derivation, and that the ones in `built` are compiled in the package
  checkCompiled =
    {
      cached,
      built ? [ ],
    }:
    let
      pattern = packages: testPkgs.lib.concatMapStringsSep "|" testPkgs.lib.escapeRegex packages;
    in
    ''
      for package in main ${testPkgs.lib.escapeShellArgs built}; do
        if ! grep --quiet -F -- " -p $package " "$NIX_BUILD_TOP/build.log"; then
          echo "$package wasn't compiled" >&2
          exit 1
        fi
      done
      if grep -E -- ${testPkgs.lib.escapeShellArg " -p (${pattern cached}) "} "$NIX_BUILD_TOP/build.log"; then
        echo "the dependencies were rebuilt" >&2
        exit 1
      fi

      grep --quiet -- ' -p main ' "$NIX_BUILD_TOP/check.log"
      # cache entries for tests depend on the build directory
      if [ "$(cat "$goCache/dir")" = "$PWD" ]; then
        if grep -E -- ${testPkgs.lib.escapeShellArg " -p (${pattern (cached ++ [ "testing" ])}) "} "$NIX_BUILD_TOP/check.log"; then
          echo "the dependencies of tests were rebuilt" >&2
          exit 1
        fi
      fi
    '';

  fixtureArgs = {
    pname = "fixture";
    version = "1.0.0";
    inherit src;
    vendorHash = "sha256-QMeGa7qA7zvyX7ZB7cgl0BGIyDuEU19vqFlewKubAz0=";
    # dep/ is a separate module, replaced in go.mod
    subPackages = [ "." ];

    # logs the commands go runs, to check which packages are compiled
    preBuild = ''
      export GOFLAGS="$GOFLAGS -x"
      goLog="$NIX_BUILD_TOP/build.log"
      go() {
        local status=0
        command go "$@" 2> "$NIX_BUILD_TOP/go.stderr" || status=$?
        tee -a "$goLog" < "$NIX_BUILD_TOP/go.stderr" >&2
        return "$status"
      }
    '';

    preCheck = ''
      goLog="$NIX_BUILD_TOP/check.log"
    '';

    # `go mod vendor` copies the packages of local replacements
    preInstall = checkCompiled {
      cached = [
        "example.com/dep"
        "github.com/google/uuid"
      ];
    };
  };

  mkFixture = args: testPkgs.mkGoModule (fixtureArgs // args);

  # the dependencies are fetched from gomod2nix.toml, without vendorHash
  mkModulesFixture =
    args:
    testPkgs.mkGoModule (
      removeAttrs fixtureArgs [ "vendorHash" ]
      // {
        modules = ./fixture/gomod2nix.toml;
        # local replacements are stubs in the dependency derivation
        preInstall = checkCompiled {
          cached = [ "github.com/google/uuid" ];
          built = [ "example.com/dep" ];
        };
      }
      // args
    );

  fixture = mkFixture { };

  bumped = mkFixture {
    version = "1.1.0";
    src = bumpedSrc;
  };

  # go names the binary after the module path
  renamed = mkFixture {
    meta.mainProgram = "renamed";
  };

  withoutChecks = mkFixture {
    doCheck = false;
  };

  proxyVendor = mkFixture {
    proxyVendor = true;
  };

  # go's own linker can't build static PIE binaries
  withoutCgo = mkFixture {
    env.CGO_ENABLED = 0;
  };

  withoutPie = mkFixture {
    pie = false;
  };

  # static PIE binaries, linked by the external linker
  static = testPkgs.pkgsStatic.mkGoModule fixtureArgs;

  staticAarch64 = testPkgs.pkgsCross.aarch64-multiplatform-musl.pkgsStatic.mkGoModule {
    inherit (fixtureArgs)
      pname
      version
      src
      vendorHash
      subPackages
      ;
  };

  # gcc can't link static PIE binaries for 32-bit ARM
  staticArmv7 = testPkgs.pkgsCross.armv7l-hf-multiplatform.pkgsStatic.mkGoModule {
    inherit (fixtureArgs)
      pname
      version
      src
      vendorHash
      subPackages
      ;
  };

  # buildGoModule defaults to go's platforms, which don't include windows
  windows = testPkgs.pkgsCross.mingw-msvcrt-x86_64.mkGoModule {
    pname = "fixture";
    version = "1.0.0";
    inherit src;
    vendorHash = "sha256-QMeGa7qA7zvyX7ZB7cgl0BGIyDuEU19vqFlewKubAz0=";
    meta.platforms = testPkgs.lib.platforms.all;
  };

  modules = mkModulesFixture { };

  modulesBumped = mkModulesFixture {
    version = "1.1.0";
    src = bumpedSrc;
  };

  modulesDepBumped = mkModulesFixture { src = depBumpedSrc; };

  modulesDepModBumped = mkModulesFixture { src = depModBumpedSrc; };

  withoutHash = testPkgs.mkGoModule {
    pname = "fixture";
    version = "1.0.0";
    inherit src;
  };

  # readelf, to check for an interpreter
  elfTools = testPkgs.lib.optional testPkgs.stdenv.hostPlatform.isLinux testPkgs.binutils;

  # without dependencies there's no vendor directory to build a cache from
  nodepsSrc = builtins.path {
    name = "source";
    path = ./fixture-nodeps;
  };

  nodeps = testPkgs.mkGoModule {
    pname = "nodeps";
    version = "1.0.0";
    src = nodepsSrc;
    vendorHash = null;
  };

  # nixpkgs' go rather than go-latest, which is the same when nixpkgs has caught up
  withGo = mkFixture {
    pname = "with-go";
    inherit (testPkgs) go;
  };

  # go picks the builder, before the fixed point
  goFromFinalAttrs = testPkgs.mkGoModule (
    finalAttrs:
    fixtureArgs
    // {
      go = finalAttrs.passthru.goOverride;
      passthru.goOverride = testPkgs.go;
    }
  );

  # an empty gomod2nix.toml still builds a cache, which is empty without checks
  nodepsModules = testPkgs.mkGoModule {
    pname = "nodeps";
    version = "1.0.0";
    src = nodepsSrc;
    modules = ./fixture-nodeps/gomod2nix.toml;
    doCheck = false;
  };

  # a check built from the package keeps the check's inputs where the package
  # runs its check
  checkInput = testPkgs.writeShellScriptBin "mkgomodule-check-input" "true";
  checkInputsOf =
    args:
    (testPkgs.mkCheck "mkGoModule-check-inputs" {
      src = mkFixture ({ nativeCheckInputs = [ checkInput ]; } // args);
    }).nativeBuildInputs;
in
assert builtins.elem checkInput (checkInputsOf { });
assert
  !builtins.elem checkInput (checkInputsOf {
    doCheck = false;
  });
# the dependencies don't change with the version or the main module's sources
assert fixture.goCache.outPath == bumped.goCache.outPath;
assert fixture.goModules.outPath == bumped.goModules.outPath;
assert fixture.outPath != bumped.outPath;
assert fixture.goCache.outPath == renamed.goCache.outPath;
assert fixture.goCache.buildTestDeps;
assert !withoutChecks.goCache.buildTestDeps;
assert !(builtins.tryEval proxyVendor.drvPath).success;
assert (builtins.tryEval windows.goCache.drvPath).success;
assert nodeps.goCache == null;
assert nodeps.passthru.goCache == null;
assert modules.goModules.outPath == modulesBumped.goModules.outPath;
assert modules.goCache.outPath == modulesBumped.goCache.outPath;
assert modules.outPath != modulesBumped.outPath;
# the dependencies only change with the go.mod of local replacements
assert modules.goModules.outPath != modulesDepBumped.goModules.outPath;
assert modules.goCache.outPath == modulesDepBumped.goCache.outPath;
assert modules.goCache.outPath != modulesDepModBumped.goCache.outPath;
# without local replacements the vendor directory is shared
assert nodepsModules.goCache.goModules.outPath == nodepsModules.goModules.outPath;
assert !(builtins.tryEval withoutHash.drvPath).success;
assert fixture.pie == testPkgs.stdenv.hostPlatform.isLinux;
assert fixture.goCache.pie == fixture.pie;
assert !withoutPie.goCache.pie;
assert !(fixture.overrideAttrs { pie = false; }).goCache.pie;
assert static.pie == testPkgs.stdenv.hostPlatform.isLinux;
assert !windows.pie;
assert !staticArmv7.pie;
assert !staticArmv7.goCache.pie;
assert withGo.go.outPath == testPkgs.go.outPath;
assert withGo.goCache.go.outPath == testPkgs.go.outPath;
assert !(withGo.drvAttrs ? go);
assert !(builtins.tryEval goFromFinalAttrs.drvPath).success;
{
  build = testPkgs.runCommand "mkGoModule-build" { nativeBuildInputs = elfTools; } ''
    test "$(${fixture}/bin/fixture)" = "hello from dep"
    test "$(${bumped}/bin/fixture)" = "hello from dep"
    test "$(${renamed}/bin/renamed)" = "hello from dep"
    test ! -e ${renamed}/bin/fixture
    test "$(${nodeps}/bin/nodeps)" = "hello without deps"
    test "$(${nodepsModules}/bin/nodeps)" = "hello without deps"
    test "$(${modules}/bin/fixture)" = "hello from dep"
    test "$(${modulesBumped}/bin/fixture)" = "hello from dep"
    test "$(${modulesDepBumped}/bin/fixture)" = "hello from dep"
    # local replacements only keep their go.mod
    test -f ${modules.goCache.goModules}/example.com/dep/go.mod
    test ! -e ${modules.goCache.goModules}/example.com/dep/dep.go
    # with the same modules, replacements and go versions, but not their packages
    diff <(grep '^#' ${modules.goModules}/modules.txt) <(grep '^#' ${modules.goCache.goModules}/modules.txt)
    if grep -Fx example.com/dep ${modules.goCache.goModules}/modules.txt; then
      echo "the packages of local replacements were listed" >&2
      exit 1
    fi
    test "$(${withGo}/bin/fixture)" = "hello from dep"
    ${testPkgs.go}/bin/go version ${withGo}/bin/fixture | grep --quiet -F ': go${testPkgs.go.version}'
    # the same as `go mod vendor`
    diff ${fixture.goModules}/modules.txt ${modules.goModules}/modules.txt
    ${testPkgs.lib.optionalString testPkgs.stdenv.hostPlatform.isLinux ''
      # the ELF type, 3 for position-independent executables and 2 for others
      elfType() { od -An -tu1 -j16 -N1 "$1" | tr -d ' '; }
      test "$(elfType ${fixture}/bin/fixture)" = 3
      test "$(elfType ${withoutCgo}/bin/fixture)" = 2
      test "$(elfType ${withoutPie}/bin/fixture)" = 2

      # static PIE binaries don't have an interpreter
      isStaticPie() {
        test "$(elfType "$1")" = 3 || return 1
        local headers
        # exits even when called as a condition
        headers=$(readelf -lW "$1") || exit 1
        [[ $headers != *INTERP* ]]
      }
      test "$(${static}/bin/fixture)" = "hello from dep"
      isStaticPie ${static}/bin/fixture
      isStaticPie ${staticAarch64}/bin/fixture
      if isStaticPie ${fixture}/bin/fixture; then
        echo "dynamically linked binaries were detected as static PIE" >&2
        exit 1
      fi
    ''}
    touch $out
  '';
}
