{ pkgs, lib }:

# Minimal x86_64-linux build of NEO Emacs (Neomacs) v0.0.23. Removes the
# webview/WPE engine (and the xwidgets Lisp surface it implies), video and
# GStreamer, and neo-term at compile time. Keeps the Cranelift JIT, jemalloc
# allocator, and SQLite. The wrapper also forces NEOMACS_DISABLE_WPE=1 as a
# runtime guard.
#
# Pinned to upstream tag v0.0.23 (rev 709b45fdb4988738c4af893d6edf165e3b793fc4).
# updated 2026-12-26
assert lib.assertMsg (
  pkgs.stdenv.hostPlatform.system == "x86_64-linux"
) "neomacs-custom-build supports x86_64-linux only";
let
  upstream = builtins.getFlake "github:eval-exec/neomacs/709b45fdb4988738c4af893d6edf165e3b793fc4";
  source = upstream.outPath;

  rustToolchain = pkgs.symlinkJoin {
    name = "rust-${pkgs.rustc.version}";
    paths = [
      pkgs.cargo
      pkgs.rustc
    ];
  };
  craneLib = (upstream.inputs.crane.mkLib pkgs).overrideToolchain rustToolchain;

  gnuEmacsVersion = (lib.importTOML "${source}/parity-reference.toml").emacs_version;
  cargoSrc = craneLib.cleanCargoSource source;
  dependencies = import "${source}/nix/dependencies.nix" {
    inherit lib pkgs;
    wpeWebkit = null;
  };
  runtimeLibs = dependencies.productionBuildInputs {
    cargoFeatures = [ ];
    videoBackend = "none";
  };
  cargoBuildArgs =
    "-p neomacs --no-default-features "
    + "--features neomacs/jit,neomacs/platform-allocator,neomacs/sqlite";
  commonArgs = {
    pname = "neomacs";
    version = "0.0.23";
    src = cargoSrc;
    strictDeps = true;
    cargoExtraArgs = cargoBuildArgs;
    env = {
      CARGO_PROFILE = "release";
      NEOMACS_BUILD_PROFILE = "release";
    };
    nativeBuildInputs = [
      rustToolchain
      pkgs.binutils
      pkgs.pkg-config
      pkgs.texinfo
      pkgs.llvmPackages.clang
      pkgs.makeWrapper
      pkgs.patchelf
    ];
    buildInputs = runtimeLibs;
    doCheck = false;
  };
  cargoArtifacts = craneLib.buildDepsOnly (
    commonArgs
    // {
      version = "0.0.0";
    }
  );
  wrapArgs = [
    "--set-default"
    "RUST_LOG"
    "info"
    "--set-default"
    "NEOMACS_RUNTIME_ROOT"
    "\"$out/share/neomacs\""
    # Webview is compiled out; keep the runtime loader disabled as defense.
    "--set-default"
    "NEOMACS_DISABLE_WPE"
    "1"
  ];
in
craneLib.buildPackage (
  commonArgs
  // {
    src = source;
    inherit cargoArtifacts;

    postPatch = ''
      substituteInPlace Cargo.toml \
        --replace-fail 'cargo-features = ["video", "webview"]' 'cargo-features = []' \
        --replace-fail 'video-backend = "linked-gstreamer"' 'video-backend = "none"'
      substituteInPlace crates/neomacs/Cargo.toml \
        --replace-fail 'default = ["jit", "platform-allocator", "neo-term", "sqlite", "webview"]' \
          'default = ["jit", "platform-allocator", "sqlite"]'
      substituteInPlace crates/xtask/src/fresh_build/production_capabilities.rs \
        --replace-fail 'if !valid_video_product {' 'if false && !valid_video_product {'
      substituteInPlace crates/xtask/src/fresh_build/mod.rs \
        --replace-fail 'let expected = "LinkedGstreamer";' 'let expected = "NoVideo";' \
        --replace-fail 'if !has_gstreamer {' 'if false && !has_gstreamer {'
    '';

    disallowedReferences = [
      rustToolchain
      cargoArtifacts
      cargoSrc
      pkgs.stdenv.cc
      pkgs.llvmPackages.clang
      pkgs.pkg-config
      pkgs.binutils
      pkgs.texinfo
      source
    ];

    postBuild = ''
      cargo xtask fresh-build --profile release --skip-build
    '';

    postInstall = ''
      mkdir -p "$out/share/neomacs"
      cp -r lisp "$out/share/neomacs/"
      cp -r etc "$out/share/neomacs/"
      cp -r info "$out/share/neomacs/"
      chmod -R u+w "$out/share/neomacs"
      ln -s neomacs/info "$out/share/info"

      mkdir -p "$out/share/emacs/site-lisp"
      printf '%s\n' \
        ';;; site-start.el --- Nix Emacs package compatibility  -*- lexical-binding: t; -*-' \
        ';;; Commentary:' \
        ';; Neomacs runtime paths are configured by its executable wrapper.' \
        ';;; Code:' \
        ';;; site-start.el ends here' \
        > "$out/share/emacs/site-lisp/site-start.el"
      printf '%s\n' \
        ';;; subdirs.el --- Nix Emacs package compatibility  -*- lexical-binding: t; -*-' \
        > "$out/share/emacs/site-lisp/subdirs.el"

      mkdir -p \
        "$out/share/applications" \
        "$out/share/icons" \
        "$out/share/man"
      bash scripts/install-linux-desktop-assets.sh "$out"

      final_pdump="target/release/neomacs.pdump"
      if [ ! -f "$final_pdump" ]; then
        echo "missing final pdump image: $final_pdump" >&2
        exit 1
      fi
      fingerprint="$($out/bin/neomacs --fingerprint | tr -d '[:space:]')"
      if ! [[ "$fingerprint" =~ ^[[:xdigit:]]{64}$ ]]; then
        echo "invalid final pdump fingerprint: $fingerprint" >&2
        exit 1
      fi
      install -m 0644 "$final_pdump" "$out/bin/neomacs.pdump"
      install -m 0644 "$final_pdump" "$out/bin/neomacs-$fingerprint.pdump"

      ln -s neomacs "$out/bin/emacs"
      ln -s neomacs "$out/bin/emacs-${gnuEmacsVersion}"
      ln -s neomacsclient "$out/bin/emacsclient"

      wrapProgram "$out/bin/neomacs" \
        ${lib.concatStringsSep " \\\n        " wrapArgs}
    '';

    postFixup = ''
      test -x "$out/bin/.neomacs-wrapped"
      patchelf --force-rpath --add-rpath "${pkgs.lib.makeLibraryPath runtimeLibs}" "$out/bin/.neomacs-wrapped"
    '';

    setupHook = "${source}/nix/setup-hook.sh";

    passthru = {
      inherit gnuEmacsVersion;
      withTreeSitter = true;
      productionCapabilities = {
        cargoFeatures = [ ];
        videoBackend = "none";
      };
    };

    meta = {
      description = "GPU-accelerated Emacs-compatible editor written in Rust (minimal build)";
      homepage = "https://github.com/eval-exec/neomacs";
      license = lib.licenses.gpl3Plus;
      mainProgram = "neomacs";
      platforms = [
        "x86_64-linux"
      ];
    };
  }
)
