{
  lib,
  fetchFromGitHub,
  flutter350,
  libayatana-appindicator,
  buildGoModule,
  go,
  rustPlatform,
  makeDesktopItem,
  copyDesktopItems,
  autoPatchelfHook,
  imagemagick,
  sqlite,
  mesa,
  pkg-config,
  gtk3,
  cmake,
  ninja,
  perl,
  gitMinimal,
  cacert,
  stdenv,
}:

let
  pname = "flclash";
  version = "0.9.6";

  src = fetchFromGitHub {
    owner = "chen08209";
    repo = "FlClash";
    tag = "v${version}";
    preFetch = ''
      export GIT_CONFIG_COUNT=1
      export GIT_CONFIG_KEY_0=url.https://github.com/.insteadOf
      export GIT_CONFIG_VALUE_0=git@github.com:
    '';
    hash = "sha256-B7ysVdmzs66Tk16/8LoN5KtKIaG+mVHuAS6Y/hTXQhA=";
    fetchSubmodules = true;
  };

  meta = {
    description = "Proxy client based on Concord, simple and easy to use";
    homepage = "https://github.com/chen08209/FlClash";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ VZstless ];
  };

  rustTarget = stdenv.hostPlatform.rust.rustcTarget;

  # The Concord core's Go tailnet library is built by its Cargo build script
  # rather than by `go build` directly; expose a module proxy for it so the
  # Cargo build stays offline in the sandbox.
  tsnetGo = buildGoModule {
    pname = "concord-tsnet-go";
    inherit version src;
    modRoot = "concord/crates/tsnet/go";
    proxyVendor = true;
    vendorHash = "sha256-SySLluvWbjzAybolUmPajVyBl/F9pY9f4w5VORhJxjo=";

    # concord-tsnet's build script requires the Go toolchain to match the
    # `toolchain` directive in go.mod exactly. Pin it to the Go Nixpkgs
    # provides so package updates do not break the build.
    postPatch = ''
      sed --in-place --regexp-extended "s/^toolchain go[0-9].*/toolchain go${go.version}/" concord/crates/tsnet/go/go.mod
    '';
  };

  core = rustPlatform.buildRustPackage {
    pname = "flclash-core";
    inherit version src meta;

    sourceRoot = "${src.name}/concord";

    cargoHash = "sha256-3ZfAajPjzuE/MSh6f+NmDbclInLVYMdppEs8oF7A1B8=";

    nativeBuildInputs = [
      cmake
      ninja
      perl
      gitMinimal
      go
      pkg-config
      rustPlatform.bindgenHook
    ];

    doCheck = false;
    dontCargoUseSystemLibs = true;

    env = {
      CONCORD_PRODUCT_NAME = "FlClash";
      CARGO_NET_OFFLINE = "true";
      GOPROXY = "file://${tsnetGo.goModules}";
      GOSUMDB = "off";
    };

    postPatch = ''
      cp ${cacert}/etc/ssl/certs/ca-bundle.crt assets/ca-certificates.crt

      # The pinned Rust toolchain in nixpkgs is 1.99.1 while the workspace
      # declares its MSRV as 1.100. Drop the MSRV check so Cargo can try the
      # newer source with the available compiler.
      sed --in-place 's/^rust-version = "1\.100"/rust-version = "1.99"/' Cargo.toml

      # concord-tsnet's build script refuses to build unless the Go toolchain
      # matches go.mod's `toolchain` directive exactly, and Nixpkgs' Go version
      # moves independently of FlClash's pin. Point it at the provided Go.
      sed --in-place --regexp-extended "s/^toolchain go[0-9].*/toolchain go${go.version}/" crates/tsnet/go/go.mod
    '';

    buildPhase = ''
      runHook preBuild

      export CARGO_NET_OFFLINE=true
      export GOENV=off
      export GOPATH="$TMPDIR/go"
      export GOMODCACHE="$GOPATH/pkg/mod"
      export GOCACHE="$TMPDIR/go-cache"
      mkdir --parents "$GOMODCACHE" "$GOCACHE"

      cargo build --release --locked --offline --target ${rustTarget} -p xtask
      target/${rustTarget}/release/xtask dist \
        --target ${rustTarget} \
        --out dist \
        --remap "$PWD=."

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      mkdir --parents $out/lib
      install -m755 dist/concord $out/lib/FlClashCore
      install -m755 dist/libconcord_tsnet.so $out/lib/libconcord_tsnet.so

      runHook postInstall
    '';

    passthru = { inherit tsnetGo; };
  };

  rustApi = rustPlatform.buildRustPackage {
    pname = "rustApi";
    inherit version src meta;

    sourceRoot = "${src.name}/plugins/rust_api/rust";

    cargoHash = "sha256-iF5+azB7pNnuaK3ZvollWsU6PEfkEo0RUTn+eq1gH6c=";

    nativeBuildInputs = [ pkg-config ];
    buildInputs = [ gtk3 ];

    doCheck = false;
    dontCargoUseSystemLibs = true;

    installPhase = ''
      runHook preInstall

      mkdir --parents $out/lib
      install -m755 target/*/release/librust_api.so $out/lib/librust_api.so

      runHook postInstall
    '';
  };

  # The Helper verifies the digest of the Core binary it is allowed to launch
  # against the value embedded at compile time via `env!("CORE_SHA256")`, which
  # must match the manifest.json shipped next to it.
  helper = rustPlatform.buildRustPackage {
    pname = "helper";
    inherit version src meta;

    sourceRoot = "${src.name}/services/helper";

    cargoHash = "sha256-UVSdSOK8+Yfttp7OK1IXB8XuMyx3+HdhOXBdlz6nffs=";

    doCheck = false;
    dontCargoUseSystemLibs = true;

    postPatch = ''
      sed --in-place 's/^rust-version = "1\.100"/rust-version = "1.99"/' Cargo.toml
    '';

    preBuild = ''
      export CORE_SHA256="$(sha256sum ${core}/lib/FlClashCore | cut --delimiter=' ' --fields=1)"
      export CORE_NAME=FlClashCore
      export CORE_LIBRARY=libconcord_tsnet.so
    '';

    installPhase = ''
      runHook preInstall

      mkdir --parents $out/bin
      install -m755 target/*/release/helper $out/bin/FlClashHelperService

      runHook postInstall
    '';
  };
in
flutter350.buildFlutterApplication {
  inherit pname version src;

  pubspecLock = lib.importJSON ./pubspec.lock.json;

  gitHashes = lib.importJSON ./git-hashes.json;

  # Neutralize nixpkgs' stale built-in source builders for these packages:
  # the "+eol" stubs no longer ship the files they patch, and package:sqlite3
  # is pointed at the system library via the `source: system` user define
  # (see postPatch) instead of a patch of its hook sources.
  customSourceBuilders = {
    sqlite3 = { src, ... }: src;
    sqlite3_flutter_libs = { src, ... }: src;
    sqlcipher_flutter_libs = { src, ... }: src;
  };

  # sqlite3 is resolved with a system lookup (see postPatch), which is
  # performed with dlopen() at runtime and therefore needs to be on
  # LD_LIBRARY_PATH.
  runtimeDependencies = [ sqlite ];

  nativeBuildInputs = [
    copyDesktopItems
    autoPatchelfHook
    imagemagick
  ];

  buildInputs = [
    libayatana-appindicator
    gtk3
  ];

  flutterBuildFlags = [ "--dart-define=APP_ENV=stable" ];

  postPatch = ''
    # The repository ships an empty CA bundle placeholder; CI fills it with
    # curl.se's bundle. Use the Nixpkgs CA bundle instead.
    cp ${cacert}/etc/ssl/certs/ca-bundle.crt concord/assets/ca-certificates.crt

    # Flutter 3.50.1's Dart 3.14 AOT compiler aborts while precompiling
    # _SetupConfigApplier.apply (linearscan.cc: unreachable code) on the
    # pattern-matching constructs there. FlClash 0.9.6 is released against
    # Flutter 3.50.2; rewrite the equivalent branches with plain `is` checks
    # until Nixpkgs carries that patch release.
    patch --batch --forward -p1 < ${./dart-aot-workaround.patch}

    # Use the system SQLite instead of downloading a prebuilt library.
    sed --in-place '/^  user_defines:$/a\    sqlite3:\n      source: system' pubspec.yaml

    # The Core, the Helper service, the Rust API library and the Concord
    # tailnet library are built as separate Rust derivations and staged into
    # the bundle below, so skip the Dart build hooks.
    substituteInPlace pubspec.yaml \
      --replace-fail "build_assets: true" "build_assets: false"

    # The `final` modifier on named parameters is not understood with the
    # language version this package declares (sdk: '>=3.10.0'). It only marks
    # the parameter as non-reassignable inside the body, so drop it.
    sed --in-place --regexp-extended \
      's/^(\s*)final (VoidCallback\? onPressed,)$/\1\2/' \
      lib/views/profiles/custom/groups.dart \
      lib/views/profiles/custom/rules.dart
  '';

  # RustLib.init() loads librust_api.so with dlopen(), which ignores
  # RUNPATH and only consults LD_LIBRARY_PATH.
  #
  # Nixpkgs' libepoxy hardcodes the Nix libglvnd store path for its
  # dlopen("libEGL.so.1"), so EGL dispatch does not fall back to host
  # libraries. Mesa must be on LD_LIBRARY_PATH as well, so libglvnd can
  # resolve the `libEGL_mesa.so.0` named by its vendor manifest.
  extraWrapProgramArgs = "--prefix LD_LIBRARY_PATH : $out/app/flclash/lib --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ mesa ]}";

  desktopItems = [
    (makeDesktopItem {
      name = "flclash";
      exec = "FlClash %U";
      icon = "flclash";
      genericName = "FlClash";
      desktopName = "FlClash";
      categories = [ "Network" ];
      startupWMClass = "com.follow.clash";
      keywords = [
        "FlClash"
        "Clash"
        "ClashMeta"
        "Proxy"
      ];
    })
  ];

  preBuild = ''
    # The setup build hook normally publishes these under libclash/linux-x64
    # and names the current set in `current`; stage the prebuilt Rust outputs
    # in the same layout because build_assets is disabled.
    rm --recursive --force libclash
    mkdir --parents libclash/linux-x64/nix
    core_set_dir="$PWD/libclash/linux-x64/nix"

    install -m755 ${core}/lib/FlClashCore "$core_set_dir/FlClashCore"
    install -m755 ${core}/lib/libconcord_tsnet.so "$core_set_dir/libconcord_tsnet.so"
    install -m755 ${helper}/bin/FlClashHelperService "$core_set_dir/FlClashHelperService"

    core_sha256="$(sha256sum "$core_set_dir/FlClashCore" | cut --delimiter=' ' --fields=1)"
    printf '{"coreSha256":"%s","files":["FlClashCore","FlClashHelperService","libconcord_tsnet.so","manifest.json"]}\n' \
      "$core_sha256" > "$core_set_dir/manifest.json"
    printf 'nix\n' > libclash/linux-x64/current

    mkdir --parents build/native_assets/linux
  '';

  postInstall = ''
    cp ${rustApi}/lib/librust_api.so $out/app/$pname/lib/

    # The install phase symlinks every top-level bundle file into $out/bin,
    # but manifest.json and libconcord_tsnet.so are data, not programs to wrap.
    rm $out/bin/manifest.json $out/bin/libconcord_tsnet.so

    mkdir --parents $out/share/icons/hicolor/512x512/apps
    magick assets/images/icon.png -resize 512x512 $out/share/icons/hicolor/512x512/apps/flclash.png

    # auto-patchelf mangles the CMAKE_INSTALL_RPATH "$ORIGIN/lib" entry into a
    # literal /lib in the final RUNPATH (the $ORIGIN part gets lost). On hosts
    # with libraries in /lib (e.g. Arch Linux) the loader would then pick up
    # the host's GTK instead of the Nix one, breaking startup. Drop it before
    # auto-patchelf runs.
    newRpath=$(patchelf --print-rpath $out/app/$pname/FlClash \
      | sed -E 's#^\$ORIGIN/lib:?##; s#:\$ORIGIN/lib:?#:#g; s#:\$ORIGIN/lib$##')
    patchelf --set-rpath "$newRpath" $out/app/$pname/FlClash
  '';

  passthru = {
    inherit core rustApi helper tsnetGo;
    updateScript = ./update.sh;
    flutter = flutter350;
  };

  meta = meta // {
    mainProgram = "FlClash";
    platforms = lib.platforms.linux;
  };
}
