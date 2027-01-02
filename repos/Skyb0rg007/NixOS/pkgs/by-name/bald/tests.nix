{
  lib,
  stdenv,
  gccStdenv,
  clangStdenv,
  runCommand,
  buildPackages,
  bald,
  useBaldLinker,
  makeRustPlatform,
  rustc,
  cargo,
  expat,
  fd,
  hello,
}:
let
  emulator = stdenv.hostPlatform.emulator buildPackages;

  # bald leaves no mark in its output (no `.comment` entry like mold, wild or
  # LLD), so check which linker the compiler driver runs, then that a real
  # package built the same way works.
  linkerTest =
    name:
    {
      stdenv,
      package,
      env ? { },
      nativeBuildInputs ? [ ],
    }:
    stdenv.mkDerivation {
      name = "bald-${name}-test";
      inherit env nativeBuildInputs;
      dontUnpack = true;
      buildPhase = ''
        runHook preBuild

        echo 'int main(void) { return 0; }' > main.c
        $CC main.c -o main -Wl,--version | tee version
        if ! grep -Fw bald version; then
          echo "the compiler driver did not run bald" >&2
          exit 1
        fi

        ${emulator} ${lib.getExe package}

        runHook postBuild
      '';
      installPhase = "touch $out";
      passthru = { inherit package; };
    };

  withAdapter =
    name: stdenv':
    linkerTest name {
      stdenv = stdenv';
      package = hello.override { stdenv = stdenv'; };
    };

  # bald on PATH without the adapter, selected the way upstream documents.
  wrapped =
    name: stdenv': flags:
    let
      env.NIX_CFLAGS_LINK = flags;
      nativeBuildInputs = [ bald ];
      package = (hello.override { stdenv = stdenv'; }).overrideAttrs (prevAttrs: {
        nativeBuildInputs = (prevAttrs.nativeBuildInputs or [ ]) ++ nativeBuildInputs;
        env = (prevAttrs.env or { }) // env;
      });
    in
    linkerTest name {
      stdenv = stdenv';
      inherit package env nativeBuildInputs;
    };
in
lib.optionalAttrs stdenv.hostPlatform.isLinux {
  adapter-gcc = withAdapter "adapter-gcc" (useBaldLinker gccStdenv);
  adapter-llvm = withAdapter "adapter-llvm" (useBaldLinker clangStdenv);

  adapter-rust = linkerTest "adapter-rust" {
    stdenv = useBaldLinker stdenv;
    package = fd.override {
      rustPlatform = makeRustPlatform {
        inherit rustc cargo;
        stdenv = useBaldLinker stdenv;
      };
    };
  };

  # libtool probes the linker, and quietly builds only static libraries when it
  # doesn't recognise it.
  adapter-libtool =
    let
      package = expat.override { stdenv = useBaldLinker stdenv; };
    in
    runCommand "bald-adapter-libtool-test" { passthru = { inherit package; }; } ''
      test -e ${lib.getLib package}/lib/libexpat.so
      touch $out
    '';

  wrapped-gcc = wrapped "wrapped-gcc" gccStdenv "-B${bald}/bin";
  wrapped-llvm = wrapped "wrapped-llvm" clangStdenv "-fuse-ld=bald";
}
