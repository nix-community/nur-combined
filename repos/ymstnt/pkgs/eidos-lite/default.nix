{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  autoPatchelfHook,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_12,
  nodejs_22,
  electron,
  rustPlatform,
  llvmPackages_21,
  cargo,
  rustc,
  pkg-config,
  dbus,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "eidos-lite";
  version = "0.42.0";

  src = fetchFromGitHub {
    owner = "mayneyao";
    repo = "eidos";
    tag = "lite-v${finalAttrs.version}";
    hash = "sha256-hogTjOL11/AAY60mJ0ZI+yXKNaBx7pulU/+KkjdJz6Q="; # keep your current value
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      ;
    pnpm = pnpm_12;
    fetcherVersion = 5;
    hash = "sha256-+TyT0lCXrcMV+JW5rqnaCauzvX0wCMKdbQDBHdchiiA=";
  };

  cargoDeps = rustPlatform.importCargoLock {
    # Keep in sync with the source; NUR's restricted eval cannot read fetched files.
    lockFile = ./Cargo.lock;
    outputHashes = {
      "fjall-3.1.6" = "sha256-m8oS0sduhyvr0JQaB9dCvlcFG1BtZrO9m+0+kUstzeA=";
      "opendal-0.55.0" = "sha256-rMwbc1zv4vgpBeJL4dgpYJW3o4rSiCKxr7BWWd5P90U=";
      "sqlite3ext-sys-0.0.1" = "sha256-jNsS0DwMSjC5kJRJoSv8mzaqj2YUy47wlR//1NDHth8=";
    };
  };

  nativeBuildInputs = [
    nodejs_22
    pnpm_12
    pnpmConfigHook
    makeWrapper
    cargo
    rustc
    rustPlatform.cargoSetupHook
    # sqlite3ext-sys (vendored by xmeta) pins bindgen 0.60.1, which emits opaque
    # structs (e.g. `sqlite3_api_routines { _address: u8 }`) with libclang >= 22.
    (rustPlatform.bindgenHook.override { clang = llvmPackages_21.clang; })
    pkg-config
    autoPatchelfHook
    copyDesktopItems
  ];

  buildInputs = [
    dbus
    stdenv.cc.cc.lib
  ];

  env.SQLITE_FS_META_PATH = fetchurl {
    url = "https://github.com/mayneyao/sqlite-fs-meta/releases/download/v0.3.0/libfs_meta-${stdenv.hostPlatform.rust.rustcTarget}.so";
    hash =
      {
        x86_64-linux = "sha256-pJK4nfYRSXb4b7UF3/e6lbvMx1FA55sR10cUBUkAgaE=";
        aarch64-linux = "sha256-VHesMRkjWigMYJ6txaPVNSKpYwh0dWfAul35HpWBnq0=";
      }
      .${stdenv.hostPlatform.system};
  };

  env.ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
  env.CARGO_NET_OFFLINE = "true";

  buildPhase = ''
    runHook preBuild

    export EIDOS_LITE_SPARK_PUBLIC_KEY_PRODUCTION=$(node -p \
      'JSON.parse(require("fs").readFileSync("apps/eidos-lite-desktop/spark-public-keys.json", "utf8")).production')

    pnpm --filter @eidos.space/eidos-file build
    pnpm --filter @eidos.space/eidos-file-ui build
    pnpm --filter @eidos.space/markdown build
    pnpm --filter @eidos.space/eidos-lite-desktop build:production
    pnpm --filter @eidos.space/eidos-lite-desktop prepare:publish-engine
    pnpm --filter @eidos.space/eidos-lite-desktop prepare:vtab
    pnpm --filter @eidos.space/eidos-lite-desktop exec electron-builder --dir --publish never \
      --config electron-builder.json \
      -c.electronDist=${electron}/libexec/electron \
      -c.electronVersion=${electron.version}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/eidos-lite $out/bin
    cp -r apps/eidos-lite-desktop/dist-app/*-unpacked/resources/* $out/share/eidos-lite/

    # koffi ships a musl build that can never load on glibc; drop it so
    # autoPatchelfHook doesn't fail on libc.musl-*.so.1
    find $out/share/eidos-lite -type d -name 'musl_*' -prune -exec rm -rf {} +

    install -Dm644 apps/eidos-lite-desktop/assets/icons/512x512.png \
          $out/share/icons/hicolor/512x512/apps/eidos-lite.png

    makeWrapper ${electron}/bin/electron $out/bin/eidos-lite \
      --add-flags "$out/share/eidos-lite/app.asar"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "eidos-lite";
      desktopName = "Eidos Lite";
      comment = finalAttrs.meta.description;
      exec = "eidos-lite %U";
      icon = "eidos-lite";
      categories = [
        "Office"
        "Utility"
      ];
      startupWMClass = "Eidos Lite";
    })
  ];

  passthru.updateScript = ./update.sh;

  meta = {
    description = "A single-file relational spreadsheet for you and your agent";
    homepage = "https://eidos.space";
    license = lib.licenses.agpl3Only;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
