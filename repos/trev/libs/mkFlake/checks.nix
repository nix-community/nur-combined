{
  pkgs,
  self,
}:

let
  fixture = self.libs.mkFlake (
    _system: fixturePkgs:
    let
      canExecute = fixturePkgs.stdenv.buildPlatform.canExecute fixturePkgs.stdenv.hostPlatform;
      pureGoAttrs = old: {
        env = (old.env or { }) // {
          CGO_ENABLED = 0;
        };
        doCheck = canExecute;
      };
      goPure = fixturePkgs.protoc-gen-connect-openapi.overrideAttrs pureGoAttrs;
      goVersionParts = fixturePkgs.lib.splitVersion fixturePkgs.go.version;
      versionedGoBuilder = "buildGo${builtins.elemAt goVersionParts 0}${builtins.elemAt goVersionParts 1}Module";
      goVersioned =
        (fixturePkgs.protoc-gen-connect-openapi.override {
          buildGoModule = fixturePkgs.${versionedGoBuilder};
        }).overrideAttrs
          pureGoAttrs;
      goCgo = fixturePkgs.flake-release.overrideAttrs (old: {
        env = (old.env or { }) // {
          CGO_ENABLED = 1;
        };
        doCheck = canExecute;
        # keep bin/flake-release as the Mach-O binary rather than a makeWrapper script
        postInstall = "";
      });
      # programs can fail to link libprotoc even if protobuf builds
      libprotocProgram = fixturePkgs.stdenv.mkDerivation {
        name = "libprotoc-program";
        dontUnpack = true;
        strictDeps = true;
        nativeBuildInputs = [ fixturePkgs.buildPackages.pkg-config ];
        buildInputs = [ fixturePkgs.protobuf ];
        buildPhase = ''
          cat > main.cc <<'EOF'
          #include <google/protobuf/compiler/java/generator.h>
          #include <iostream>
          int main() {
            google::protobuf::compiler::java::JavaGenerator generator;
            std::cout << (generator.GetSupportedFeatures() != 0) << std::endl;
          }
          EOF
          $CXX -std=c++20 main.cc -o main.exe $($PKG_CONFIG --cflags protobuf) \
            -lprotoc $($PKG_CONFIG --libs protobuf) -lpthread
        '';
        installPhase = ''
          install -Dm755 main.exe -t $out/bin
        '';
      };
      # links libiconv like the libc crate does, which mkFlake adds to buildInputs
      rustIconv = fixturePkgs.stdenv.mkDerivation {
        name = "rust-iconv";
        dontUnpack = true;
        strictDeps = true;
        nativeBuildInputs = [ fixturePkgs.buildPackages.rustc ];
        buildPhase = ''
          cat > main.rs <<'EOF'
          use std::ffi::{c_char, c_int, c_void};
          #[link(name = "iconv")]
          unsafe extern "C" {
              fn iconv_open(to: *const c_char, from: *const c_char) -> *mut c_void;
              fn iconv_close(descriptor: *mut c_void) -> c_int;
          }
          fn main() {
              let descriptor = unsafe { iconv_open(c"UTF-8".as_ptr(), c"UTF-16".as_ptr()) };
              assert_ne!(descriptor as isize, -1);
              assert_eq!(unsafe { iconv_close(descriptor) }, 0);
          }
          EOF
          rustc --edition 2024 --target ${fixturePkgs.stdenv.hostPlatform.rust.rustcTargetSpec} \
            -C linker=$CC main.rs -o rust-iconv
        '';
        installPhase = ''
          install -Dm755 rust-iconv -t $out/bin
        '';
      };
      # a dependency compiles C code that includes iconv.h, like libgit2-sys does
      rustIconvDep = fixturePkgs.mkRustPackage {
        pname = "rust-iconv-dep";
        version = "1.0.0";
        src = ./fixture-rust-iconv;
      };
    in
    {
      packages = {
        inherit (fixturePkgs)
          fmt
          hello
          libiconv
          fix-hash
          abseil-cpp
          protobuf
          zlib
          ;
        libprotoc-program = libprotocProgram;
        go-cgo = goCgo;
        go-pure = goPure;
        go-versioned = goVersioned;
        rust-iconv = rustIconv;
        rust-iconv-dep = rustIconvDep;
      };
    }
  );
  packages = fixture.packages.x86_64-linux;

  checksFixture = self.libs.mkFlake (
    _system: fixturePkgs: {
      checks = {
        forced = throw "check was forced while listing check names";
        unavailable = fixturePkgs.runCommand "unavailable" {
          meta.platforms = fixturePkgs.lib.platforms.darwin;
        } "touch $out";
      };
    }
  );
  checks = checksFixture.checks.x86_64-linux;

  packageChecksFixture = self.libs.mkFlake (
    _system: fixturePkgs: {
      packages = {
        inherit (fixturePkgs) hello;
        forced = throw "package was forced while listing check names";
        overridden = fixturePkgs.hello;
        skipped = fixturePkgs.hello.overrideAttrs (old: {
          passthru = (old.passthru or { }) // {
            packageCheck = false;
          };
        });
      };
      checks.package_overridden = fixturePkgs.emptyFile;
    }
  );
  packageChecks = packageChecksFixture.checks.x86_64-linux;

  packageChecksDisabledFixture = self.libs.mkFlake.override { packageChecks = false; } (
    _system: fixturePkgs: {
      packages = { inherit (fixturePkgs) hello; };
    }
  );

  # `library` is replaced in the checks, which `app` depends on and `unrelated` doesn't
  checkPackagesFixture = self.libs.mkFlake (
    _system: fixturePkgs:
    let
      mkPackage =
        name: args: fixturePkgs.runCommand name ({ version = "1.0.0"; } // args) "echo ${name} > $out";
    in
    {
      packages = final: {
        library = mkPackage "library" { meta.platforms = fixturePkgs.lib.platforms.all; };
        # reads the meta of another package, which listing the package names evaluates
        app = mkPackage "app" {
          inherit (final) library;
          meta = { inherit (final.library.meta) platforms; };
        };
        cross-app = mkPackage "cross-app" { library = final.library.aarch64-unknown-linux-gnu; };
        unrelated = mkPackage "unrelated" { };
        # reads the version of a package that isn't available, and so isn't listed
        reader = mkPackage "reader" { inherit (final.unavailable) version; };
        unavailable = mkPackage "unavailable" {
          version = "2.0.0";
          meta.platforms = fixturePkgs.lib.platforms.windows;
        };
      };
      checkPackages = final: prev: {
        library = prev.library.overrideAttrs { checked = true; };
        # only the checks have it, made from the packages as they build them
        extra = mkPackage "extra" { inherit (final) app; };
        # stays the output it is, instead of the derivation's default one
        output =
          (fixturePkgs.runCommand "outputs" {
            outputs = [
              "out"
              "other"
            ];
          } "touch $out $other").other;
      };
    }
  );

  releasesFixture = self.libs.mkFlake (
    _system: _fixturePkgs: {
      releases.server.server = throw "a released package was evaluated";
    }
  );

  crossLazyFixture = self.libs.mkFlake (
    _system: fixturePkgs: {
      packages = {
        # abort can't be caught by tryEval, so evaluating a cross variant fails the check
        native-only =
          if
            fixturePkgs.lib.systems.equals fixturePkgs.stdenv.buildPlatform fixturePkgs.stdenv.hostPlatform
          then
            fixturePkgs.hello
          else
            abort "cross package was evaluated";
        linux-only = fixturePkgs.hello.overrideAttrs (old: {
          meta = (old.meta or { }) // {
            platforms = fixturePkgs.lib.platforms.linux;
          };
        });
      };
    }
  );
  crossLazy = crossLazyFixture.packages.x86_64-linux;

  devShellsFixture = self.libs.mkFlake (
    _system: fixturePkgs: {
      devShells = {
        available = fixturePkgs.mkShell { };
        unavailable = fixturePkgs.mkShell {
          meta.platforms = fixturePkgs.lib.platforms.darwin;
        };
      };
    }
  );
  devShells = devShellsFixture.devShells.x86_64-linux;

  # mkFlake warns about outputs that fail to evaluate, which would fail this flake's own
  # checks with abort-on-warn, and tryEval drops error messages, so evaluate the broken
  # outputs with nix-instantiate
  brokenOutputsExpr = pkgs.writeText "mkflake-broken-outputs.nix" ''
    let
      nixpkgs = {
        outPath = "${self.inputs.nixpkgs}";
        lib = import "${self.inputs.nixpkgs}/lib";
      };
      noOverlay = _: _: { };
      outputs = {
        broken = throw "mkflake-broken-output";
        broken-meta.meta.platforms = throw "mkflake-broken-platforms";
        unavailable.meta.platforms = [ ];
        working.meta.platforms = [ "x86_64-linux" ];
      };
      flake = import ${./.} {
        inherit nixpkgs;
        systems = [ "x86_64-linux" ];
        schemas = { };
        overlays = {
          packages = noOverlay;
          images = noOverlay;
          libs = noOverlay;
          trev = noOverlay;
          static-pie = noOverlay;
          mingw = noOverlay;
        };
      } (_system: _pkgs: {
        packages = outputs;
        devShells = outputs;
      });
      schemas = import ${../../schemas} { inherit nixpkgs; };
      inventory = key: (schemas.''${key}.inventory { x86_64-linux = outputs; }).children.x86_64-linux.children;
    in
    {
      names = map (key: builtins.attrNames flake.''${key}.x86_64-linux) [ "packages" "devShells" ];
      package = flake.packages.x86_64-linux.broken.name;
      devShell = flake.devShells.x86_64-linux.broken;
      devShell-meta = flake.devShells.x86_64-linux.broken-meta.meta.platforms;
      schema-packages = (inventory "packages").broken;
      schema-images = (inventory "images").broken;
      schema-appimages = (inventory "appimages").broken;
    }
  '';

  globalAttrsFixture = self.libs.mkFlake (
    _system: _fixturePkgs: {
      darwinConfigurations.mac = { };
      darwinModules.darwin = { };
      homeConfigurations.home = { };
      homeModules.module = { };
      lib.hello = name: "Hello, ${name}!";
      nixosConfigurations.laptop = { };
    }
  );

  nativeDarwinPackages = fixture.packages.aarch64-darwin;
  target = "arm64-apple-darwin";

  checkMachO =
    name: file:
    pkgs.runCommand name
      {
        nativeBuildInputs = [ pkgs.file ];
      }
      ''
        description=$(file -L ${file})
        case "$description" in
          *"Mach-O 64-bit arm64"*) ;;
          *)
            echo "unexpected file type: $description" >&2
            exit 1
            ;;
        esac
        touch $out
      '';

  # Checks that a Mach-O file loads the given library from the system and no libraries
  # from the store besides the given file names, so it runs on Macs without Nix
  checkDylibs =
    name: file: systemLibrary: allowedStoreLibraries:
    pkgs.runCommand name
      {
        nativeBuildInputs = [ pkgs.llvmPackages_21.llvm ];
      }
      ''
        dylibs=$(llvm-objdump --macho --dylibs-used ${file} | tail -n +2 | awk '{ print $1 }')
        echo "$dylibs"

        if ! grep -qxF /usr/lib/${systemLibrary} <<< "$dylibs"; then
          echo "expected /usr/lib/${systemLibrary} to be loaded" >&2
          exit 1
        fi

        allowed=(${pkgs.lib.escapeShellArgs allowedStoreLibraries})
        unexpected=0
        while read -r dylib; do
          if [[ $dylib == /nix/store/* && " ''${allowed[*]} " != *" $(basename "$dylib") "* ]]; then
            echo "unexpected store library: $dylib" >&2
            unexpected=1
          fi
        done <<< "$dylibs"
        if [ "$unexpected" != 0 ]; then
          exit 1
        fi

        touch $out
      '';
in
# only checked on x86_64-linux
pkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
  checks-lazy =
    assert
      builtins.attrNames checks == [
        "forced"
        "unavailable"
      ];
    pkgs.runCommand "mkFlake-checks-lazy" { } ''
      touch $out
    '';

  checks-unavailable =
    let
      inventory = (self.schemas.checks.inventory checksFixture.checks).children.x86_64-linux.children;
    in
    assert checks.unavailable.name == "unavailable-skipped";
    assert !inventory.unavailable.isFlakeCheck;
    pkgs.runCommand "mkFlake-checks-unavailable" { } ''
      test -e ${checks.unavailable}
      touch $out
    '';

  package-checks =
    let
      inventory =
        (self.schemas.checks.inventory packageChecksFixture.checks).children.x86_64-linux.children;
    in
    assert
      builtins.attrNames packageChecks == [
        "package_forced"
        "package_hello"
        "package_overridden"
        "package_skipped"
      ];
    assert
      packageChecks.package_hello.drvPath == packageChecksFixture.nixpkgs.x86_64-linux.hello.drvPath;
    assert packageChecks.package_overridden.drvPath == pkgs.emptyFile.drvPath;
    assert packageChecks.package_skipped.name == "package_skipped-skipped";
    assert !inventory.package_skipped.isFlakeCheck;
    assert !packageChecksDisabledFixture ? checks;
    pkgs.runCommand "mkFlake-package-checks" { } ''
      touch $out
    '';

  check-packages =
    let
      packages = checkPackagesFixture.packages.x86_64-linux;
      checkPackages = checkPackagesFixture.checkPackages.x86_64-linux;
      checks = checkPackagesFixture.checks.x86_64-linux;
      inventory =
        (self.schemas.checkPackages.inventory checkPackagesFixture.checkPackages)
        .children.x86_64-linux.children;
      names = [
        "app"
        "cross-app"
        "library"
        "reader"
        "unrelated"
      ];
    in
    assert builtins.attrNames packages == names;
    assert packages.app.library.drvPath == packages.library.drvPath;
    assert packages.reader.version == "2.0.0";
    # the native package set, with its cross-compiled variants
    assert packages.cross-app.library.drvPath == packages.library.aarch64-unknown-linux-gnu.drvPath;
    assert packages.app.aarch64-unknown-linux-gnu.library.drvPath == packages.library.drvPath;
    # a replacement reaches the packages that depend on it, and no others
    assert checkPackages.library.checked;
    assert checkPackages.app.library.drvPath == checkPackages.library.drvPath;
    assert checkPackages.extra.app.drvPath == checkPackages.app.drvPath;
    assert checkPackages.app.drvPath != packages.app.drvPath;
    assert checkPackages.unrelated.drvPath == packages.unrelated.drvPath;
    assert !checkPackages ? unavailable;
    # it also reaches the cross-compiled variants, and what depends on them
    assert checkPackages.library.aarch64-unknown-linux-gnu.checked;
    assert checkPackages.library.x86_64-unknown-linux-gnu.drvPath == checkPackages.library.drvPath;
    assert
      checkPackages.cross-app.library.drvPath == checkPackages.library.aarch64-unknown-linux-gnu.drvPath;
    assert checkPackages.app.aarch64-unknown-linux-gnu.library.drvPath == checkPackages.library.drvPath;
    assert
      checkPackages.unrelated.aarch64-unknown-linux-gnu.drvPath
      == packages.unrelated.aarch64-unknown-linux-gnu.drvPath;
    assert checkPackages.output.outputName == "other";
    assert pkgs.lib.all (name: checks."package_${name}".drvPath == checkPackages.${name}.drvPath) (
      names
      ++ [
        "extra"
        "output"
      ]
    );
    assert checks.package_unavailable.name == "package_unavailable-skipped";
    # the checks build them already
    assert !inventory.app.isFlakeCheck;
    pkgs.runCommand "mkFlake-check-packages" { } ''
      touch $out
    '';

  # Listing the outputs doesn't evaluate the packages in releases, which may be missing on
  # the systems that a flake isn't released from
  releases =
    let
      inventory = self.schemas.releases.inventory releasesFixture.releases;
    in
    assert builtins.attrNames releasesFixture.releases.x86_64-linux == [ "server" ];
    assert !(builtins.deepSeq inventory inventory).children.x86_64-linux.isFlakeCheck;
    pkgs.runCommand "mkFlake-releases" { } ''
      touch $out
    '';

  global-attrs =
    assert builtins.attrNames globalAttrsFixture.darwinConfigurations == [ "mac" ];
    assert builtins.attrNames globalAttrsFixture.darwinModules == [ "darwin" ];
    assert builtins.attrNames globalAttrsFixture.homeConfigurations == [ "home" ];
    assert builtins.attrNames globalAttrsFixture.homeModules == [ "module" ];
    assert builtins.attrNames globalAttrsFixture.lib == [ "hello" ];
    assert globalAttrsFixture.lib.hello "world" == "Hello, world!";
    assert builtins.attrNames globalAttrsFixture.nixosConfigurations == [ "laptop" ];
    pkgs.runCommand "mkFlake-global-attrs" { } ''
      touch $out
    '';

  # Reading a package must not evaluate its cross variants
  cross-lazy =
    assert crossLazy.native-only.drvPath == crossLazyFixture.nixpkgs.x86_64-linux.hello.drvPath;
    assert crossLazy.native-only ? x86_64-unknown-linux-musl;
    assert crossLazy.native-only ? arm64-apple-darwin;
    pkgs.runCommand "mkFlake-cross-lazy" { } ''
      touch $out
    '';

  cross-unavailable =
    let
      inventory =
        (self.schemas.packages.inventory crossLazyFixture.packages).children.x86_64-linux.children;
    in
    assert crossLazy.linux-only.x86_64-w64-mingw32 == null;
    assert crossLazy.linux-only.aarch64-unknown-linux-gnu != null;
    assert !inventory.linux-only.children ? x86_64-w64-mingw32;
    assert inventory.linux-only.children ? aarch64-unknown-linux-gnu;
    pkgs.runCommand "mkFlake-cross-unavailable" { } ''
      touch $out
    '';

  devShells-unavailable =
    assert builtins.attrNames devShells == [ "available" ];
    pkgs.runCommand "mkFlake-devShells-unavailable" { } ''
      touch $out
    '';

  # Outputs that fail to evaluate are kept, so using them throws their own error
  broken-outputs =
    pkgs.runCommand "mkFlake-broken-outputs"
      {
        nativeBuildInputs = [ pkgs.nix ];
      }
      ''
        # a private store, so nix-instantiate doesn't need the daemon or /nix/var
        export HOME="$TMPDIR"
        export NIX_STORE_DIR="$TMPDIR/store"
        export NIX_STATE_DIR="$TMPDIR/state"
        export NIX_LOG_DIR="$TMPDIR/log"
        export NIX_CONF_DIR="$TMPDIR/etc"

        names=$(nix-instantiate --eval --strict --json ${brokenOutputsExpr} -A names)
        test "$names" = '[["broken","broken-meta","working"],["broken","broken-meta","working"]]'

        expect_error() {
          if nix-instantiate --eval --strict ${brokenOutputsExpr} -A "$1" 2>error.log; then
            echo "expected $1 to fail" >&2
            exit 1
          fi
          cat error.log >&2
          grep -F "error: $2" error.log
        }

        expect_error package mkflake-broken-output
        expect_error devShell mkflake-broken-output
        expect_error devShell-meta mkflake-broken-platforms
        expect_error schema-packages mkflake-broken-output
        expect_error schema-images mkflake-broken-output
        expect_error schema-appimages mkflake-broken-output

        touch $out
      '';

  static-pie =
    let
      hello = packages.hello.x86_64-unknown-linux-musl;
      hasStaticPieSpecs =
        pkg: pkgs.lib.any (pkgs.lib.hasPrefix "--with-specs=") pkg.stdenv.cc.cc.configureFlags;
      # a thread-local variable used by another file and exported, like jemalloc in duckdb's unittest
      exportedTls = hello.stdenv.mkDerivation {
        name = "exported-tls";
        dontUnpack = true;
        buildPhase = ''
          echo '__thread long counter;' > counter.c
          cat > main.c <<'EOF'
          #include <pthread.h>
          #include <stdio.h>
          extern __thread long counter;
          static void *run(void *arg) { return arg; }
          int main(void) {
            pthread_t thread;
            counter = 1000;
            if (pthread_create(&thread, 0, run, 0)) return 1;
            pthread_join(thread, 0);
            printf("%ld\n", counter);
            return 0;
          }
          EOF
          $CC -c counter.c main.c
          $CC -static -Wl,--export-dynamic counter.o main.o -o exported-tls
        '';
        installPhase = ''
          install -Dm755 exported-tls -t $out/bin
        '';
      };
    in
    assert hasStaticPieSpecs hello;
    # gcc's link spec for 32-bit ARM has no static-pie case, -static-pie would link dynamically
    assert !hasStaticPieSpecs packages.hello.armv7l-unknown-linux-musleabihf;
    assert !hasStaticPieSpecs packages.hello.armv6l-unknown-linux-musleabihf;
    pkgs.runCommand "mkFlake-static-pie" { nativeBuildInputs = [ pkgs.binutils ]; } ''
      test "$(${hello}/bin/hello)" = "Hello, world!"
      test "$(${exportedTls}/bin/exported-tls)" = 1000

      for bin in ${hello}/bin/hello ${exportedTls}/bin/exported-tls; do
        # the ELF type, 3 for position-independent executables
        test "$(od -An -tu1 -j16 -N1 "$bin" | tr -d ' ')" = 3

        # static PIE binaries don't have an interpreter
        headers=$(readelf -lW "$bin")
        [[ $headers != *INTERP* ]]

        # musl's static PIE startup doesn't apply TPOFF relocations
        relocations=$(readelf -rW "$bin")
        [[ $relocations != *TPOFF* ]]
      done
      touch $out
    '';

  mingw-protobuf =
    let
      protobuf = packages.protobuf.x86_64-w64-mingw32;
      program = packages.libprotoc-program.x86_64-w64-mingw32;
    in
    # the native packages aren't changed
    assert packages.abseil-cpp.drvPath == pkgs.abseil-cpp.drvPath;
    assert packages.protobuf.drvPath == pkgs.protobuf.drvPath;
    pkgs.runCommand "mkFlake-mingw-protobuf" { nativeBuildInputs = [ pkgs.wineWow64Packages.minimal ]; }
      ''
        export HOME="$TMPDIR" WINEDEBUG=-all

        echo 'syntax = "proto3"; message Fixture { int32 id = 1; }' > fixture.proto
        wine ${protobuf}/bin/protoc.exe --cpp_out=. fixture.proto
        grep -F "class Fixture" fixture.pb.h

        test "$(wine ${program}/bin/main.exe | tr -d '\r')" = 1

        touch $out
      '';

  darwin-structure =
    assert builtins.hasAttr target packages.hello;
    pkgs.runCommand "mkFlake-darwin-structure" { } ''
      touch $out
    '';

  darwin-native-structure =
    assert nativeDarwinPackages.hello.${target}.drvPath == fixture.nixpkgs.aarch64-darwin.hello.drvPath;
    pkgs.runCommand "mkFlake-darwin-native-structure" { } ''
      touch $out
    '';

  darwin-c = checkMachO "mkFlake-darwin-c" "${packages.hello.${target}}/bin/hello";

  darwin-install-name-tool =
    let
      libiconv = packages.libiconv.${target};
      bintools = packages.hello.${target}.stdenv.cc.bintools.bintools;
    in
    pkgs.runCommand "mkFlake-darwin-install-name-tool"
      {
        nativeBuildInputs = [ pkgs.llvmPackages_21.llvm ];
      }
      ''
        cp ${libiconv}/lib/libiconv.2.dylib libiconv.dylib
        chmod u+w libiconv.dylib
        ln -s libiconv.dylib libiconv-link.dylib

        ${bintools}/bin/${target}-install_name_tool libiconv-link.dylib \
          -add_rpath /build/source/build

        original_commands=$(llvm-otool -l libiconv.dylib)
        grep -F "path /build/source/build" <<< "$original_commands"
        grep -A 3 -F "cmd LC_REEXPORT_DYLIB" <<< "$original_commands" \
          | grep -F "name ${libiconv}/lib/libcharset.1.dylib"

        cp libiconv.dylib duplicate-rpath.dylib
        cp libiconv.dylib overlapping-rpaths.dylib

        ${bintools}/bin/${target}-install_name_tool libiconv-link.dylib \
          -delete_rpath /build/source/build \
          -id /tmp/libiconv.dylib \
          -change ${libiconv}/lib/libcharset.1.dylib /tmp/libcharset.dylib

        test -L libiconv-link.dylib
        commands=$(llvm-otool -l libiconv.dylib)
        grep -F "name /tmp/libiconv.dylib" <<< "$commands"
        grep -F "name /tmp/libcharset.dylib" <<< "$commands"
        if grep -F "/build/source/build" <<< "$commands"; then
          exit 1
        fi

        cp ${libiconv}/lib/libiconv.2.dylib missing-rpath.dylib
        chmod u+w missing-rpath.dylib
        if ${bintools}/bin/${target}-install_name_tool missing-rpath.dylib \
          -delete_rpath /missing \
          -change ${libiconv}/lib/libcharset.1.dylib /tmp/libcharset.dylib \
          2>missing-rpath.err
        then
          echo "deleting a missing rpath unexpectedly succeeded" >&2
          exit 1
        fi
        grep -F "no LC_RPATH load command with path: /missing" missing-rpath.err

        chmod u+w duplicate-rpath.dylib
        if ${bintools}/bin/${target}-install_name_tool duplicate-rpath.dylib \
          -add_rpath /build/source/build \
          -change ${libiconv}/lib/libcharset.1.dylib /tmp/libcharset.dylib \
          2>duplicate-rpath.err
        then
          echo "adding a duplicate rpath unexpectedly succeeded" >&2
          exit 1
        fi
        grep -F "LC_RPATH load command already exists: /build/source/build" duplicate-rpath.err

        chmod u+w overlapping-rpaths.dylib
        if ${bintools}/bin/${target}-install_name_tool overlapping-rpaths.dylib \
          -rpath /build/source/build /middle \
          -rpath /middle /final \
          -change ${libiconv}/lib/libcharset.1.dylib /tmp/libcharset.dylib \
          2>overlapping-rpaths.err
        then
          echo "overlapping rpath changes unexpectedly succeeded" >&2
          exit 1
        fi
        grep -F "overlapping -rpath operations" overlapping-rpaths.err

        touch $out
      '';

  darwin-cxx = checkMachO "mkFlake-darwin-cxx" "${packages.fmt.${target}}/lib/libfmt.dylib";

  darwin-go-cgo = checkMachO "mkFlake-darwin-go-cgo" "${packages.go-cgo.${target}}/bin/flake-release";

  darwin-go-pure = checkMachO "mkFlake-darwin-go-pure" "${packages.go-pure.${target}}/bin/protoc-gen-connect-openapi";

  darwin-go-versioned = checkMachO "mkFlake-darwin-go-versioned" "${
    packages.go-versioned.${target}
  }/bin/protoc-gen-connect-openapi";

  darwin-go-cgo-dylibs =
    checkDylibs "mkFlake-darwin-go-cgo-dylibs" "${packages.go-cgo.${target}}/bin/flake-release"
      "libresolv.9.dylib"
      # flake-release links xz through cgo
      [ "liblzma.5.dylib" ];

  darwin-go-pure-dylibs =
    checkDylibs "mkFlake-darwin-go-pure-dylibs"
      "${packages.go-pure.${target}}/bin/protoc-gen-connect-openapi"
      "libresolv.9.dylib"
      [ ];

  # go's internal linker records every library with version 0.0.0, while lld
  # copies the versions from the SDK stubs
  darwin-go-pure-internal =
    pkgs.runCommand "mkFlake-darwin-go-pure-internal"
      {
        nativeBuildInputs = [ pkgs.llvmPackages_21.llvm ];
      }
      ''
        dylibs=$(llvm-objdump --macho --dylibs-used \
          ${packages.go-pure.${target}}/bin/protoc-gen-connect-openapi | tail -n +2)
        echo "$dylibs"

        if grep -vF "(compatibility version 0.0.0, current version 0.0.0)" <<< "$dylibs"; then
          echo "expected the binary to be linked by go's internal linker" >&2
          exit 1
        fi

        touch $out
      '';

  darwin-rust = checkMachO "mkFlake-darwin-rust" "${packages.fix-hash.${target}}/bin/fix-hash";

  darwin-rust-dylibs =
    checkDylibs "mkFlake-darwin-rust-dylibs" "${packages.rust-iconv.${target}}/bin/rust-iconv"
      "libiconv.2.dylib"
      [ ];

  # mkRustPackage compiles the dependency in a separate derivation
  darwin-rust-dependency-dylibs = checkDylibs "mkFlake-darwin-rust-dependency-dylibs" "${
    packages.rust-iconv-dep.${target}
  }/bin/rust-iconv-dep" "libiconv.2.dylib" [ ];

  darwin-zlib = checkMachO "mkFlake-darwin-zlib" "${packages.zlib.${target}}/lib/libz.dylib";

  darwin-protobuf = checkMachO "mkFlake-darwin-protobuf" "${packages.protobuf.${target}}/bin/protoc";
}
