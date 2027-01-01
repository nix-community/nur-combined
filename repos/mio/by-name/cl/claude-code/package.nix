{
  lib,
  stdenv,
  fetchurl,
  bun,
  prettier,
  prepack-revived,
  ripgrep,
  alsa-lib,
  patchelf,
  makeWrapper,
  writeShellApplication,
  python3,
  nix,
}:

# Claude Code is closed source and upstream publishes no source tree or build
# script, only the npm package. Up to 2.1.112 that package shipped the JavaScript
# bundle (cli.js) that Anthropic builds into the CLI, so it can be unminified here
# and then rebuilt with Bun's own compiler. 2.1.113 and later ship only precompiled
# Bun AOT binaries (machine code, no JavaScript or bytecode), which cannot be
# compiled from source; the update script therefore stays on the newest npm
# release that still contains cli.js.
let
  version = "2.1.112";
  src = fetchurl {
    url = "https://registry.npmjs.org/@anthropic-ai/claude-code/-/claude-code-${version}.tgz";
    hash = "sha256-hDeZaepToOX9IxqPd96+THyxfdlx9ICdENM/muyl3gk=";
  };

  nodeArch = if stdenv.hostPlatform.isAarch64 then "arm64" else "x64";
  nodePlatform = if stdenv.hostPlatform.isLinux then "linux" else "darwin";

  # Automatically unminify the bundled cli.js into readable JavaScript.
  # Mangled identifiers stay as they are (they cannot be reversed
  # automatically), but whitespace and layout are expanded.
  deobfuscated = stdenv.mkDerivation {
    pname = "claude-code-deobfuscated";
    inherit version src;
    nativeBuildInputs = [ prettier ];

    buildPhase = ''
      runHook preBuild
      prettier --no-config --log-level warn cli.js > cli.js.unminified
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 cli.js.unminified $out/cli.js
      runHook postInstall
    '';
  };

  # Run Prepack over the bundle as an analysis/deobfuscation pass.
  # Prepack evaluates top-level code, folds constants, and formats the
  # remaining residual functions. Module-only syntax (import.meta, dynamic
  # import, private-in checks) is kept as readable placeholder calls.
  prepacked = stdenv.mkDerivation {
    pname = "claude-code-prepacked";
    inherit version src;
    nativeBuildInputs = [ prepack-revived ];

    buildPhase = ''
      runHook preBuild
      prepack cli.js --out prepacked.js
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 prepacked.js $out/cli.js
      runHook postInstall
    '';
  };

  updateScript = writeShellApplication {
    name = "update-claude-code";
    runtimeInputs = [
      nix
      python3
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="claude-code"
      exec ${python3}/bin/python3 ${./update.py} "$@"
    '';
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "claude-code";
  inherit version src;

  nativeBuildInputs = [
    bun
    patchelf
    makeWrapper
  ];

  buildPhase = ''
    runHook preBuild
    cp ${deobfuscated}/cli.js cli.js
    export BUN_INSTALL_CACHE_DIR=$(mktemp -d)
    bun build cli.js --compile --outfile claude
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 claude $out/libexec/claude-code/claude
    mkdir -p $out/libexec/claude-code/vendor/audio-capture
    cp vendor/audio-capture/${nodeArch}-${nodePlatform}/audio-capture.node \
      $out/libexec/claude-code/vendor/audio-capture/audio-capture.node
    cp -r vendor/seccomp $out/libexec/claude-code/vendor/seccomp

    # The compiled executable falls back to a bundled ripgrep path that does
    # not exist in a Bun single-file binary. Use the packaged system ripgrep
    # and point the optional audio module at its patched store path.
    makeWrapper $out/libexec/claude-code/claude $out/bin/claude \
      --set USE_BUILTIN_RIPGREP 1 \
      --prefix PATH : ${lib.makeBinPath [ ripgrep ]} \
      --set AUDIO_CAPTURE_NODE_PATH "$out/libexec/claude-code/vendor/audio-capture/audio-capture.node"
    runHook postInstall
  '';

  # Nix's default ELF fixup rewrites the Bun executable and breaks the
  # appended compiled payload. The Bun runtime is already Nix-patched, so
  # leave ELF files alone and only set the rpath on the optional native
  # audio module (for ALSA and the C library).
  dontPatchELF = true;
  dontStrip = true;
  postFixup = ''
    patchelf --set-rpath ${
      lib.makeLibraryPath [
        alsa-lib
        stdenv.cc.libc
      ]
    } \
      $out/libexec/claude-code/vendor/audio-capture/audio-capture.node
  '';

  doCheck = false;

  passthru = {
    inherit deobfuscated prepacked;
    inherit updateScript;
  };

  meta = {
    description = "Agentic coding tool that lives in your terminal";
    homepage = "https://github.com/anthropics/claude-code";
    license = lib.licenses.unfree;
    mainProgram = "claude";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
})
