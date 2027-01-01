{
  lib,
  fetchFromGitHub,
  stdenv,
  gmp,
  libffi,
  sdl3,
  mlton,
  tzdata,
  coreutils,
  gitMinimal,
  iana-etc,
  util-linux,
  pkg-config,
  versionCheckHook,
  writeShellScript,
  nix-update-script,
  # The checked-in SDL bindings are generated for Linux/x86-64 only.
  withSdl ? stdenv.hostPlatform.isx86_64,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "rune";
  version = "0.3-unstable-2026-12-31";

  src = fetchFromGitHub {
    owner = "ruudkoot";
    repo = "rune";
    rev = "2ceaa7bfd9a05d5d598e9c6d9038b55d1d2908a2";
    hash = "sha256-K0dAoaepTl61+zGs64/KBH9vgX0vafSmVVcPwE66LMU=";
  };

  postPatch = ''
    substituteInPlace lib/calendar/time_zone.sml \
      --replace-fail '"/usr/share/zoneinfo"' '"${tzdata}/share/zoneinfo"'
  '';

  preBuild = ''
    mkdir -p build
    printf 'structure Config =\nstruct\n  val version = "%s"\n  val identity = ""\nend\n' \
      ${finalAttrs.version} > build/config.sml
    printf '#define RUNE_VERSION "%s"\n' ${finalAttrs.version} > runtime/version.h
  '';

  buildFlags = [
    "all"
    "repl"
    "kernel"
    "dap"
    "lsp"
    "heapsim"
    # What `rune --native` links executables with
    (if stdenv.hostPlatform.isAarch64 then "native-runtime-aarch64" else "native-runtime")
  ];

  makeFlags = [
    # MLton sizes its heap by the machine's memory, and can exceed the limit of
    # the build's cgroup
    "MLTON=${writeShellScript "mlton" ''
      exec ${lib.getExe' mlton "mlton"} @MLton max-heap 5g -- "$@"
    ''}"
    "GMP=yes"
    "FFI=yes"
    "DOCTOR=no"
    "JOBS=$(NIX_BUILD_CORES)"
  ];

  nativeBuildInputs = [
    mlton
    pkg-config
  ];

  buildInputs = [
    gmp
    libffi
  ];

  # SDL is opened at run time from paths the program is given, together with
  # an adapter library compiled from the generated set's shims.c.
  postBuild = lib.optionalString withSdl ''
    for set in lib/ffi/sdl/generated/native/sets/*; do
      $CC -shared -fPIC -DSDL_MAIN_HANDLED=1 -Iffi/sdl/upstream \
        -o $set/shims.so $set/shims.c
    done
  '';

  installPhase = ''
    runHook preInstall

    sh scripts/install.sh --prefix $out
    install -Dm755 -t $out/bin bin/heapsim bin/heapsim-gen bin/gcsim

    # install.sh leaves out the language server. It starts its analysis
    # workers with the runevm beside its own bytecode.
    install -Dm644 -t $out/lib/rune bin/runelsp.rbc
    ln -s ../../bin/runevm $out/lib/rune/runevm
    cat > $out/bin/runelsp <<EOF
    #!/bin/sh
    exec $out/bin/runevm $out/lib/rune/runelsp.rbc --lib $out/lib/rune "\$@"
    EOF
    chmod 755 $out/bin/runelsp

    # The wrappers find runevm and lib/rune beside themselves with dirname,
    # which is not on PATH at run time.
    for w in rune rune-repl rune-dap rune-kernel runedoc runeffi; do
      substituteInPlace $out/bin/$w --replace-fail 'd=$(dirname "$0")' "d=$out/bin"
    done

    # `rune --native` writes executables itself, from this table and without
    # a run path: give it the loader and the libraries by their store paths.
    find $out/lib/rune/runtime -name native-link.txt -exec sed -i \
      -e 's|^interp .*|interp ${stdenv.cc.bintools.dynamicLinker}|' \
      -e 's|\<libgmp\.so\.[0-9]*|${lib.getLib gmp}/lib/&|' \
      -e 's|\<libffi\.so\.[0-9]*|${lib.getLib libffi}/lib/&|' {} +
  ''
  + lib.optionalString withSdl ''
    for set in lib/ffi/sdl/generated/native/sets/*; do
      install -Dm755 -t $out/lib/rune/''${set#lib/} $set/shims.so
    done
    ln -s ${lib.getLib sdl3}/lib/libSDL3.so.0 $out/lib/rune/ffi/sdl/libSDL3.so.0
  ''
  + ''

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  postInstallCheck = ''
    echo 'val () = print "native ok\n"' > hello.sml
    $out/bin/rune --native hello.sml -o hello
    [ "$(./hello)" = "native ok" ]
  '';

  passthru = {
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
    # Upstream's smoke test
    tests.quick = finalAttrs.finalPackage.overrideAttrs (prevAttrs: {
      pname = "rune-quick";
      postPatch = prevAttrs.postPatch + ''
        substituteInPlace tests/runner/matrixexecutionfaults.sml \
          --replace-fail /bin/false ${coreutils}/bin/false
        substituteInPlace tests/lib/calendar/civil_time.sml \
          --replace-fail '"/usr/share/zoneinfo/' '"${tzdata}/share/zoneinfo/'
      '';
      nativeCheckInputs = [
        gitMinimal
        iana-etc
        util-linux # setsid
      ];
      # A test lists the tracked files. Without a commit, the version stays as
      # written in preBuild.
      preCheck = ''
        git init --quiet
        git add --all
      '';
      doCheck = true;
      checkTarget = "quick";
    });
  };

  meta = {
    homepage = "https://github.com/ruudkoot/rune";
    description = "Compiler and runtime for Standard ML '97";
    license = lib.licenses.cc0;
    mainProgram = "rune";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
