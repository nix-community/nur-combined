{
  pname,
  meta,

  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchPnpmDeps,
  makeDesktopItem,
  rustPlatform,
  stdenvNoCC,
  sing-box-beta,
  sing-box-dashboard-beta,

  # nativeBuildInputs
  buf,
  copyDesktopItems,
  makeBinaryWrapper,
  pnpm_12,
  pnpmConfigHook,

  # buildInputs
  electron_43,
}:
let
  pnpm = pnpm_12;
  sing-box = sing-box-beta;
  electron = electron_43;

  boxdd = sing-box.overrideAttrs (previousAttrs: {
    subPackages = [ "experimental/boxdd" ];
    meta = previousAttrs.meta // {
      mainProgram = "boxdd";
    };
  });
  dashboard = sing-box-dashboard-beta.overrideAttrs {
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r . $out
      runHook postInstall
    '';
  };
in
buildNpmPackage (finalAttrs: {
  inherit pname;
  inherit (sing-box) version;

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "SagerNet";
    repo = "sing-box-for-desktop";
    rev = "ba4cebb340de1f9cb56ee79d7e7078e128eb3571";
    hash = "sha256-/P4+F8aCnRaw6lB7nr+1JSqsu1HSpxnksqw+RVwhkoc=";
  };

  postPatch = ''
    rmdir dashboard
    ln -s ${dashboard} dashboard

    substituteInPlace build/sing-box-daemon.service \
      --replace-fail /opt/sing-box $out/opt/sing-box-app

    substituteInPlace scripts/generate.ts \
      --replace-fail \
        'const bufExecutable = ' \
        'const bufExecutable = "${lib.getExe buf}";'

    substituteInPlace scripts/sing-box.ts \
      --replace-fail \
        'findBoxDirectory(): string {' \
        'findBoxDirectory(): string { return "${sing-box.src}";'

    # https://github.com/electron/electron/issues/31121
    substituteInPlace src/main/{repair,resources,trayMenu}.ts \
      --replace-fail process.resourcesPath "\"$out/opt/sing-box-app/resources\""
  '';

  npmDeps = null;
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-R4J6Zix65nQQqOyXHMALCZAqkNXRQCoJdvML+Xgk0oc=";
  };

  nativeBuildInputs = [
    copyDesktopItems
    makeBinaryWrapper
    pnpm
  ];
  npmConfigHook = pnpmConfigHook;

  preBuild = ''
    npm run generate
  '';

  buildPhase = ''
    runHook preBuild

    npm exec electron-vite build

    mkdir -p bin
    ln -s ${lib.getExe boxdd} bin/sing-box-daemon
    install -Dm755 ${finalAttrs.passthru.waylandMenu}/lib/libwayland_menu.so \
      bin/linux/${stdenvNoCC.hostPlatform.node.arch}/wayland_menu.node

    cp -r ${electron.dist} electron-dist
    chmod -R u+w electron-dist

    npm exec electron-builder -- \
      --dir \
      -c.electronDist=electron-dist \
      -c.extraMetadata.version=${finalAttrs.version}

    runHook postBuild
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "sing-box";
      desktopName = "sing-box";
      comment = "Client for sing-box, the universal proxy platform.";
      icon = "sing-box";
      exec = "sing-box-app %U";
      terminal = false;
      mimeTypes = [
        "application/x-sing-box-profile"
        "x-scheme-handler/sing-box"
      ];
      categories = [ "Network" ];
      startupWMClass = "sing-box";
    })
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/sing-box-app
    cp -r release/*-unpacked/{locales,resources{,.pak}} $out/opt/sing-box-app

    mkdir -p $out/bin
    makeWrapper ${lib.getExe electron} $out/bin/sing-box-app \
      --inherit-argv0 \
      --set-default ELECTRON_FORCE_IS_PACKAGED 1 \
      --add-flag $out/opt/sing-box-app/resources/app.asar

    for i in 512x512 1024x1024; do
      install -Dm644 resources/icons/$i.png $out/share/icons/hicolor/$i/sing-box.png
    done
    install -Dm644 build/io.nekohasekai.sfl.metainfo.xml $out/share/metainfo/io.nekohasekai.sfl.metainfo.xml
    install -Dm644 ${./mime-info.xml} $out/share/mime/packages/sing-box.xml
    install -Dm644 build/io.nekohasekai.sfl.policy $out/share/polkit-1/actions/io.nekohasekai.sfl.policy
    install -Dm644 build/sing-box-daemon.service $out/lib/systemd/system/sing-box-daemon.service

    runHook postInstall
  '';

  passthru.waylandMenu = rustPlatform.buildRustPackage {
    pname = "${finalAttrs.pname}-wayland-menu";
    inherit (finalAttrs) version src;
    __structuredAttrs = true;
    sourceRoot = "${finalAttrs.src.name}/native/wayland-menu";
    cargoHash = "sha256-qMH3FoK0jEAR/1ZP7nv3BIt9wcFoCwbISRMg1FJ+3wQ=";
  };

  meta = meta // {
    branch = "dev";
    homepage = "https://github.com/SagerNet/sing-box-for-desktop";
    platforms = lib.platforms.linux;
  };
})
