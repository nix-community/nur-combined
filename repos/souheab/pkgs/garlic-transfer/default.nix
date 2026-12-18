{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,
  curl,
  electron,
  python3,
}:

let
  python = python3.withPackages (ps: [
    ps.cryptography
    ps.psutil
  ]);
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "garlic-transfer";
  version = "0.4.30";

  src = fetchFromGitHub {
    owner = "earthonion";
    repo = "GarlicTransfer";
    tag = "v${finalAttrs.version}";
    hash = "sha256-CYP/KekUDYLPEFTH8txzzOR6V3rnU+0XPq3eiAyLnjs=";
  };

  nativeBuildInputs = [
    copyDesktopItems
    makeWrapper
  ];

  # Run with nixpkgs' Electron and keep upstream's packaged-app behaviour:
  # settings, pairing data and the Python working directory live under the
  # user's config directory, while the read-only resources stay in the store.
  # The Python backend is also launched through `pkexec /usr/bin/env`, which
  # resets PATH, so it must be referenced by absolute path.
  postPatch = ''
    substituteInPlace electron/paths.cjs \
      --replace-fail "const packaged = app.isPackaged;" "const packaged = true;" \
      --replace-fail "? process.resourcesPath" "? '$out/share/garlic-transfer'" \
      --replace-fail \
        "selectedMacPython : 'python3';" \
        "selectedMacPython : '${python.interpreter}';"

    substituteInPlace electron/config.cjs \
      --replace-fail "const configPath = app.isPackaged" "const configPath = true"

    # Upstream keeps external skins beside the executable, which is read-only.
    substituteInPlace electron/main.cjs \
      --replace-fail \
        "externalSkinsFolder(app.isPackaged, app.getPath('exe'), app.getAppPath())" \
        "path.join(app.getPath('userData'), 'Skins')"
  '';

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    resources="$out/share/garlic-transfer"

    # Mirror electron-builder's `files` and `extraResources` selection.
    mkdir -p "$resources/app" "$resources/poc/templates" "$resources/poc/local_worker"
    cp -r package.json electron "$resources/app/"
    cp poc/dt_*.py "$resources/poc/"
    cp poc/templates/single-save.db "$resources/poc/templates/"
    cp poc/local_worker/{garlic-local-worker.elf,BUILD-METADATA.json,LICENSE,UPSTREAM.md,README.md} \
      "$resources/poc/local_worker/"
    cp -r data "$resources/"
    gzip -9n "$resources"/data/PS{4,5}_Titles.tsv
    install -Dm644 requirements.txt -t "$resources"
    install -Dm644 build/linux/com.earthonion.garlictransfer.policy \
      -t "$resources/build/linux"
    install -Dm644 build/linux/com.earthonion.garlictransfer.policy \
      -t "$out/share/polkit-1/actions"

    for icon in build/icons/*.png; do
      size="$(basename "$icon" .png)"
      install -Dm644 "$icon" "$out/share/icons/hicolor/$size/apps/garlic-transfer.png"
    done

    makeWrapper ${lib.getExe electron} "$out/bin/garlic-transfer" \
      --add-flags "$resources/app" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --suffix PATH : ${lib.makeBinPath [ curl ]} \
      --inherit-argv0

    runHook postInstall
  '';

  # Keep the bundled PS5 payload byte-for-byte identical.
  dontPatchELF = true;
  dontStrip = true;

  desktopItems = [
    (makeDesktopItem {
      name = "garlic-transfer";
      desktopName = "GarlicTransfer";
      comment = "PS5 save download and upload tool";
      exec = "garlic-transfer %U";
      icon = "garlic-transfer";
      startupWMClass = "garlic-transfer";
      categories = [ "Utility" ];
    })
  ];

  meta = {
    description = "PS5 save download and upload tool using Sony's Data Transfer protocol";
    homepage = "https://github.com/earthonion/GarlicTransfer";
    changelog = "https://github.com/earthonion/GarlicTransfer/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    mainProgram = "garlic-transfer";
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # Prebuilt local oracle payload sent to a jailbroken PS5
    ];
    maintainers = [
      {
        name = "Souheab";
        github = "Souheab";
        githubId = 85948717;
      }
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
