{
  lib,
  stdenv,
  cmake,
  fetchFromGitHub,
  ninja,
  nix-update,
  writeShellApplication,
  pkg-config,
  python3,
  SDL2,
  libGL,
  openal,
  pname,
  withBuildTimeDiscs ? false,
  disc1 ?
    let
      path = builtins.getEnv "LAIN_DISC1";
    in
    if path == "" then
      null
    else
      builtins.path {
        inherit path;
        name = "lain-disc1.bin";
      },
  disc2 ?
    let
      path = builtins.getEnv "LAIN_DISC2";
    in
    if path == "" then
      null
    else
      builtins.path {
        inherit path;
        name = "lain-disc2.bin";
      },
}:

let
  haveBuildTimeDiscs = disc1 != null && disc2 != null;

  missingDiscs =
    if withBuildTimeDiscs && !haveBuildTimeDiscs then
      ''
        echo "lain-psx requires both Redump raw BIN files at build time." >&2
        echo "Set LAIN_DISC1 and LAIN_DISC2 and run nix build --impure .#lain-psx." >&2
        exit 1
      ''
    else
      "";

  importDiscs =
    if withBuildTimeDiscs && haveBuildTimeDiscs then
      ''
        mkdir -p "$TMPDIR/lain-data"
        LAIN_DATA_DIR="$TMPDIR/lain-data" build/lain --import ${lib.escapeShellArg (toString disc1)} ${lib.escapeShellArg (toString disc2)}
        test -s "$TMPDIR/lain-data/disc1.bin"
        test -s "$TMPDIR/lain-data/disc2.bin"
      ''
    else
      "";

  installBuildTimeFiles =
    if !withBuildTimeDiscs then
      ''
        install -Dm755 build/lain "$out/bin/lain"
      ''
    else
      ''
        mkdir -p "$out/bin"
        install -Dm755 build/lain "$out/libexec/lain"
        install -Dm644 "$TMPDIR/lain-data/disc1.bin" "$out/share/lain-psx/disc1.bin"
        install -Dm644 "$TMPDIR/lain-data/disc2.bin" "$out/share/lain-psx/disc2.bin"
        substitute ${./launcher.sh.in} "$out/bin/lain-psx" \
          --replace-fail @SHELL@ ${stdenv.shell} \
          --replace-fail @APP@ "$out"
        chmod +x "$out/bin/lain-psx"
      '';
in
stdenv.mkDerivation (finalAttrs: {
  inherit pname;
  version = "0.2.0";

  src = fetchFromGitHub {
    owner = "Y0oshi";
    repo = "lain-psx-decompiled";
    tag = "v${finalAttrs.version}";
    hash = "sha256-SLcpsrRZC/5Z2oMbBWsfr0N61+DxxpNXeuO8nTNtZgs=";
  };

  # port/ is the native client. The top-level Makefile instead builds the
  # byte-identical PlayStation executable with the PsyQ toolchain.
  dontConfigure = true;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
  ];

  buildInputs = [
    SDL2
    openal
  ]
  ++ lib.optional stdenv.hostPlatform.isLinux libGL;

  buildPhase = ''
    runHook preBuild

    ${missingDiscs}

    # Release builds link SDL2 and openal-soft statically from FetchContent;
    # use nixpkgs libraries instead. clang 21 rejects two non-literal format
    # strings in PsyCross under -Werror, so keep the diagnostic but demote it.
    cmake -S port -B build -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DLAIN_STATIC_DEPS=OFF \
      -DCMAKE_CXX_FLAGS=-Wno-error=format-security \
      -DPython3_EXECUTABLE=${python3}/bin/python3

    cmake --build build --target lain -j''${NIX_BUILD_CORES:-1}

    ${importDiscs}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    ${installBuildTimeFiles}
    runHook postInstall
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-${pname}";
    runtimeInputs = [ nix-update ];
    text = ''
      exec nix-update --override-filename by-name/la/lain-psx-launcher/common.nix \
        lain-psx-launcher "$@"
    '';
  };

  meta = {
    description =
      if withBuildTimeDiscs then
        "Native client for Serial Experiments Lain with build-time disc import"
      else
        "Native launcher for the Serial Experiments Lain decompilation";
    longDescription =
      if withBuildTimeDiscs then
        ''
          Native client built from the Serial Experiments Lain PlayStation decompilation.
          Set LAIN_DISC1 and LAIN_DISC2 to absolute paths to your own Redump raw BIN
          files and build with --impure. The build imports and verifies both discs
          through the upstream CLI. Disc data lives in this local Nix output; the
          launcher seeds it into a writable user data directory on first run.
        ''
      else
        ''
          Native client built from the Serial Experiments Lain PlayStation decompilation.
          The launcher imports your own Redump dumps of disc 1 (SLPS-01603) and disc 2
          (SLPS-01604) on first start and stores them with settings and saves in the
          platform's application data directory. No game data is included.
        '';
    homepage = "https://github.com/Y0oshi/lain-psx-decompiled";
    changelog = "https://github.com/Y0oshi/lain-psx-decompiled/releases/tag/v${finalAttrs.version}";
    license = if withBuildTimeDiscs then lib.licenses.unfree else lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    mainProgram = if withBuildTimeDiscs then "lain-psx" else "lain";
  };
})
