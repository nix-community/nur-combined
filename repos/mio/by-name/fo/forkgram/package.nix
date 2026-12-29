{
  lib,
  stdenv,
  nixpkgs_pkgs,
  telegram-desktop,
  fetchFromGitHub,
  fetchgit,
  fetchurl,
  zbar,
  pango,
  tlottie,
  wallet-engine,
  swift,
  rustPlatform,
  cargo,
  rustc,
  writeShellScript,
  writeShellScriptBin,
  writeShellApplication,
  coreutils,
  findutils,
  git,
  python3,
  nix,
  nix-update,
  nix-prefetch-git,
  nixfmt-rfc-style,
  cacert,
}:

let
  # Forkgram builds the widget helper (Telegram/ThirdParty/twidget) with Cargo. The
  # lock file is vendored from that submodule: cargo runs from the build tree with
  # a CARGO_HOME the cmake script controls, so wrap it to use the vendored crates
  # and stay offline.
  widgetHelperCargoDeps = rustPlatform.fetchCargoVendor {
    name = "forkgram-widget-helper-cargo-vendor";
    src = ./widget-cargo;
    hash = "sha256-LTUfEx0W4Zse7n8Yuvo6M8xz1qaw138JEifl5MsBbfI=";
  };

  # Clang 23 promotes these diagnostics to errors and nixpkgs' GSL tests build
  # with -Werror. Downgrade only the new warnings so the tests still run.
  microsoftGsl = nixpkgs_pkgs.microsoft-gsl.overrideAttrs (old: {
    env =
      (old.env or { })
      // lib.optionalAttrs stdenv.cc.isClang {
        NIX_CFLAGS_COMPILE =
          (old.env.NIX_CFLAGS_COMPILE or "")
          + " -Wno-error=lifetime-safety-intra-tu-suggestions -Wno-error=lifetime-safety-intra-tu-constructor-suggestions";
      };
  });

  # Forkgram's Qt patches live in its ThirdParty/patches submodule
  # (desktop-app/patches). 0027 keeps NSWindowStyleMaskFullSizeContentView when
  # Qt rebuilds the window style mask from the flags. Nixpkgs' qtbase lacks it,
  # so macOS draws the native title bar and Forkgram's custom title bar as two
  # rows. ./update.py moves these pins with the app source.
  qtPatchesRev = "cd9c2782daac50d674a02c696dae4d257a1ea4b2";
  qtPatchesQt = "6.12.1";
  qtbaseTitlePatch = fetchurl {
    url = "https://raw.githubusercontent.com/desktop-app/patches/${qtPatchesRev}/qtbase_${qtPatchesQt}/0027-preserve-fullsizecontentview-style-mask.patch";
    hash = "sha256-FVtzW3zLO8EhySAtYLfvSVbbP9gN5c9wpXGtOfF+LFM=";
  };
  forkgramQtbase =
    if stdenv.hostPlatform.isDarwin then
      nixpkgs_pkgs.qt6Packages.qtbase.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ qtbaseTitlePatch ];
      })
    else
      nixpkgs_pkgs.qt6Packages.qtbase;
  forkgramQtsvg = nixpkgs_pkgs.qt6Packages.qtsvg.override { qtbase = forkgramQtbase; };
  forkgramQtshadertools = nixpkgs_pkgs.qt6Packages.qtshadertools.override {
    qtbase = forkgramQtbase;
  };
  forkgramQtimageformats = nixpkgs_pkgs.qt6Packages.qtimageformats.override {
    qtbase = forkgramQtbase;
  };

  # Revisions Forkgram's Telegram/build/prepare/prepare.py checks out. ./update.py
  # regenerates the block below whenever it bumps the app source.
  # BEGIN pinned-deps
  pins = {
    tgOwt = {
      version = "0-unstable-2026-12-09";
      rev = "b0f60203a4348eb4062346a18276170a499f9234";
      hash = "sha256-5Br3actWZQGU/CRjB41oi7piGkJpUqspjk3Rrw73FjY=";
    };
    tinyasr = {
      version = "0.1.0-unstable-2026-12-11";
      rev = "bd8e59900de75a18ce1dc0041d6afb703a53c117";
      hash = "sha256-LvX03ssQWJW4chY10gZCXBX+9XTiqAW1NRaUNPkc16M=";
    };
    tinylid = {
      version = "0.1.0-unstable-2026-11-23";
      rev = "dc720ee2289ff0cbf5959a888294be1b928ac072";
      hash = "sha256-TkcjSxOD2fCSXPLwhI7aHKNgEakmUAm6DGlMpLxSuRQ=";
    };
    tmath = {
      version = "0.1.0-unstable-2026-12-04";
      rev = "07d318749f99f6fb876d94191fb816595eb32eb3";
      hash = "sha256-2SdGY+d9x0+Z1JSoKMdHYuon9VYYFLiDgJl4H7ztvPA=";
    };
    tmarkdown = {
      version = "0.1.0-unstable-2026-12-04";
      rev = "dd7cf4866be733acc1e22becc257143f4720c198";
      hash = "sha256-jdwjsccuO8SBZ+2A8j6Ua1btZwo6TWPYmLGEHRV9P4k=";
    };
  };
  # END pinned-deps

  mkSpeechCrate =
    {
      pname,
      version,
      rev,
      hash,
      lockFile,
      buildCdylib ? false,
    }:
    stdenv.mkDerivation {
      inherit pname version;
      src = fetchgit {
        url = "https://github.com/dkaraush/${pname}.git";
        inherit rev hash;
      };
      nativeBuildInputs = [
        cargo
        rustc
      ];
      postPatch = ''
        cp ${lockFile} Cargo.lock
      '';
      buildPhase = ''
        runHook preBuild
        export CARGO_HOME="$TMPDIR/cargo-home"
        export CARGO_NET_OFFLINE=true
        export CARGO_PROFILE_RELEASE_LTO=off
        ${cargo}/bin/cargo rustc \
          --offline --locked --release --features c-api --lib \
          ${lib.optionalString buildCdylib "-- --crate-type cdylib"}
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/lib" "$out/include/${pname}"
        extension="${stdenv.hostPlatform.extensions.sharedLibrary}"
        library=$(find target/release -type f -name "lib${pname}*''${extension}" -print -quit)
        test -n "$library"
        cp "$library" "$out/lib/lib${pname}''${extension}"
        cp "include/${pname}.h" "$out/include/${pname}/"
        ${lib.optionalString stdenv.hostPlatform.isDarwin ''
          # The cargo-built dylib records its build-directory path as its
          # install name, so dependents would link against a path that no
          # longer exists.
          install_name_tool -id "$out/lib/lib${pname}''${extension}" "$out/lib/lib${pname}''${extension}"
        ''}
        runHook postInstall
      '';
      dontStrip = true;
      meta = {
        license = lib.licenses.gpl3Plus;
        platforms = lib.platforms.unix;
      };
    };

  tinyasr = mkSpeechCrate {
    pname = "tinyasr";
    inherit (pins.tinyasr) version rev hash;
    lockFile = ./tinyasr/Cargo.lock;
    buildCdylib = true;
  };
  tinylid = mkSpeechCrate {
    pname = "tinylid";
    inherit (pins.tinylid) version rev hash;
    lockFile = ./tinylid/Cargo.lock;
    buildCdylib = true;
  };

  tgOwt =
    (builtins.head (lib.filter (p: lib.getName p == "tg_owt") telegram-desktop.unwrapped.buildInputs))
    .overrideAttrs
      (old: {
        inherit (pins.tgOwt) version;
        src = fetchFromGitHub {
          owner = "desktop-app";
          repo = "tg_owt";
          inherit (pins.tgOwt) rev hash;
          fetchSubmodules = true;
        };
      });

  tmath = stdenv.mkDerivation {
    pname = "tmath-c";
    inherit (pins.tmath) version;
    src = fetchgit {
      url = "https://github.com/desktop-app/tmath.git";
      inherit (pins.tmath) rev hash;
    };
    nativeBuildInputs = [
      cargo
      rustc
    ];
    buildPhase = ''
      runHook preBuild
      export CARGO_HOME="$TMPDIR/cargo-home"
      export CARGO_NET_OFFLINE=true
      export CARGO_PROFILE_RELEASE_LTO=off
      ${cargo}/bin/cargo rustc --offline --locked --release \
        --manifest-path ffi/Cargo.toml -- \
        --crate-type cdylib
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      extension="${stdenv.hostPlatform.extensions.sharedLibrary}"
      library=$(find target/release -type f -name "libtmath_c*''${extension}" -print -quit)
      test -n "$library"
      mkdir -p "$out/lib" "$out/include/tmath"
      cp "$library" "$out/lib/libtmath_c''${extension}"
      cp include/tmath.h "$out/include/tmath/"
      cp -R replay/. "$out/include/tmath/"
      ${lib.optionalString stdenv.hostPlatform.isDarwin ''
        install_name_tool -id "$out/lib/libtmath_c''${extension}" "$out/lib/libtmath_c''${extension}"
      ''}
      runHook postInstall
    '';
    dontStrip = true;
    meta = {
      description = "Rust math layout C API and Qt replay resources for Forkgram";
      homepage = "https://github.com/desktop-app/tmath";
      license = lib.licenses.gpl3Plus;
      platforms = lib.platforms.unix;
    };
  };

  tmarkdown = stdenv.mkDerivation {
    pname = "tmarkdown-c";
    inherit (pins.tmarkdown) version;
    src = fetchgit {
      url = "https://github.com/desktop-app/tmarkdown.git";
      inherit (pins.tmarkdown) rev hash;
    };
    nativeBuildInputs = [
      cargo
      rustc
    ];
    buildPhase = ''
      runHook preBuild
      export CARGO_HOME="$TMPDIR/cargo-home"
      export CARGO_NET_OFFLINE=true
      export CARGO_PROFILE_RELEASE_LTO=off
      ${cargo}/bin/cargo rustc --offline --locked --release \
        --manifest-path ffi/Cargo.toml -- \
        --crate-type cdylib
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      extension="${stdenv.hostPlatform.extensions.sharedLibrary}"
      library=$(find target/release -type f -name "libtmarkdown_c*''${extension}" -print -quit)
      test -n "$library"
      mkdir -p "$out/lib" "$out/include/tmarkdown"
      cp "$library" "$out/lib/libtmarkdown_c''${extension}"
      cp include/tmarkdown.h "$out/include/tmarkdown/"
      ${lib.optionalString stdenv.hostPlatform.isDarwin ''
        install_name_tool -id "$out/lib/libtmarkdown_c''${extension}" "$out/lib/libtmarkdown_c''${extension}"
      ''}
      runHook postInstall
    '';
    dontStrip = true;
    meta = {
      description = "Rust Markdown parser C API used by Forkgram";
      homepage = "https://github.com/desktop-app/tmarkdown";
      license = lib.licenses.mit;
      platforms = lib.platforms.unix;
    };
  };

  hostCodesign = writeShellScriptBin "codesign" ''
    exec /usr/bin/codesign "$@"
  '';
  widgetHelperCargo = writeShellScript "forkgram-widget-helper-cargo" ''
    cargo_home="''${TMPDIR:-/tmp}/forkgram-widget-helper-cargo"
    mkdir -p "$cargo_home"
    sed "s|@vendor@|${widgetHelperCargoDeps}|g" \
      "${widgetHelperCargoDeps}/.cargo/config.toml" > "$cargo_home/config.toml"
    export CARGO_HOME="$cargo_home"
    export CARGO_NET_OFFLINE=true
    export PATH="${cargo}/bin:${rustc}/bin:$PATH"
    exec ${cargo}/bin/cargo "$@"
  '';
  forkgramUnwrappedBase = telegram-desktop.unwrapped.override {
    qtbase = forkgramQtbase;
    qtsvg = forkgramQtsvg;
    qtshadertools = forkgramQtshadertools;
  };
  unwrapped = forkgramUnwrappedBase.overrideAttrs (
    finalAttrs: previousAttrs: {
      pname = "forkgram-unwrapped";
      version = "7.5.4";

      src = fetchFromGitHub {
        name = "forkgram-source";
        owner = "forkgram";
        repo = "tdesktop";
        tag = "v${finalAttrs.version}";
        fetchSubmodules = true;
        hash = "sha256-vJrtwbWuTzwXmB5KTUvptlmfU0jh3awJCxLXW//8gCw=";
      };

      # nixpkgs pins the twidget cargo vendor hash for its own release; reuse
      # ours so the update script keeps it in step with the source revision.
      cargoDeps = widgetHelperCargoDeps;

      # nixpkgs' telegram-desktop already pulls its own tlottie, wallet-engine,
      # tg_owt and speech/math crates. Forkgram needs the versions packaged here
      # (the C API and the signData cell decoding), so replace them rather than
      # keeping both versions in the link path. pango is only in nixpkgs' Linux
      # inputs.
      buildInputs =
        lib.filter (
          p:
          p != nixpkgs_pkgs.tlottie
          && p != nixpkgs_pkgs.wallet-engine
          && !builtins.elem (lib.getName p) [
            "tg_owt"
            "microsoft-gsl"
            "tinyasr"
            "tinylid"
            "tmath"
            "tmarkdown"
          ]
        ) previousAttrs.buildInputs
        ++ [
          microsoftGsl
          zbar
          tlottie
          wallet-engine
          tgOwt
          tinyasr
          tinylid
          tmarkdown
          tmath
        ]
        ++ lib.optionals (!stdenv.hostPlatform.isLinux) [ pango ];

      # nixpkgs' swift 6.4.0 chain does not build on aarch64-darwin at this
      # pin: swift-collections 1.7.6 fails in its own postInstall because its
      # dylibs were linked without header padding. Build the macOS app without
      # the Swift 6 on-device translation provider instead of pulling in a
      # toolchain that cannot be built; it is the only Swift code tdesktop
      # compiles on macOS (Telegram/lib_translate).
      cmakeFlags =
        previousAttrs.cmakeFlags
        ++ [ (lib.cmakeFeature "TDESKTOP_CARGO" "${widgetHelperCargo}") ]
        ++ lib.optionals stdenv.hostPlatform.isDarwin [
          (lib.cmakeBool "DESKTOP_APP_DISABLE_SWIFT6" true)
          (lib.cmakeFeature "CMAKE_OSX_ARCHITECTURES" stdenv.hostPlatform.darwinArch)
        ];
      # The widget helper invokes Apple's host codesign tool during the build.
      # The Darwin sandbox hides /usr/bin/codesign, so allow host tools here.
      __noChroot = stdenv.hostPlatform.isDarwin;
      preBuild =
        (previousAttrs.preBuild or "")
        + lib.optionalString stdenv.hostPlatform.isDarwin ''
          export PATH="${findutils}/bin:${coreutils}/bin:$PATH"
        '';

      nativeBuildInputs =
        (
          if stdenv.hostPlatform.isDarwin then
            lib.remove swift previousAttrs.nativeBuildInputs
          else
            previousAttrs.nativeBuildInputs
        )
        ++ [
          cargo
          rustc
        ]
        ++ lib.optionals stdenv.hostPlatform.isDarwin [ hostCodesign ];

      postPatch = (previousAttrs.postPatch or "") + ''
        (
          cd cmake
          patch -p1 < ../patches/cmake_zbar.patch
        )
      '';

      passthru = (previousAttrs.passthru or { }) // {
        updateScript = writeShellApplication {
          name = "update-forkgram";
          runtimeInputs = [
            git
            python3
            nix
            nix-update
            nix-prefetch-git
            cargo
            rustc
            nixfmt-rfc-style
          ];
          text = ''
            export UPDATE_NIX_ATTR_PATH="forkgram.unwrapped"
            export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
            exec python3 ${./update.py} "$@"
          '';
        };

        # update.py reads fixed-output hashes from Nix itself, so it can
        # refresh the pinned sources without building the whole desktop app.
        fixedOutputs = {
          tgOwtSrc = tgOwt.src;
          tinyasrSrc = tinyasr.src;
          tinylidSrc = tinylid.src;
          tmathSrc = tmath.src;
          tmarkdownSrc = tmarkdown.src;
          inherit widgetHelperCargoDeps;
        };
      };

      meta = previousAttrs.meta // {
        description = "Forkgram Desktop messaging app";
        homepage = "https://github.com/forkgram/tdesktop";
        changelog = "https://github.com/forkgram/tdesktop/releases/tag/v${finalAttrs.version}";
        mainProgram = "Forkgram";
      };
    }
  );
in
telegram-desktop.override (
  {
    pname = "forkgram";
    inherit unwrapped;
    qtbase = forkgramQtbase;
    qtsvg = forkgramQtsvg;
    qtimageformats = forkgramQtimageformats;
  }
  // lib.optionalAttrs stdenv.hostPlatform.isLinux {
    qtwayland = nixpkgs_pkgs.qt6Packages.qtwayland.override { qtbase = forkgramQtbase; };
  }
)
