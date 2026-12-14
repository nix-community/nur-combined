{
  lib,
  fetchFromGitHub,
  buildNpmPackage,
  electron,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  nix-update-script,
}:

buildNpmPackage (finalAttrs: {
  pname = "sabaki";
  version = "0.60.3";

  src = fetchFromGitHub {
    owner = "SabakiHQ";
    repo = "Sabaki";
    tag = "v${finalAttrs.version}";
    hash = "sha256-/wcz1Az+28QIHcRQrMBBZLN3o2JYq4FOd9EC8IbBk5w=";
  };

  npmDepsHash = "sha256-Ja3IIEmgaI/K7MPwbASE2/ms+qS678SyyRIzn7U29B8=";

  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
  };

  nativeBuildInputs = [
    makeWrapper
    copyDesktopItems
  ];

  npmBuildScript = "bundle";

  preBuild = ''
    export NODE_ENV=production
  '';

  installPhase = ''
    runHook preInstall

    npm prune --omit=dev
    mkdir -p $out/lib/sabaki
    cp -r . $out/lib/sabaki/app
    install -Dm644 logo.png $out/share/icons/hicolor/512x512/apps/sabaki.png
    makeWrapper ${lib.getExe electron} $out/bin/sabaki \
      --set NODE_ENV production \
      --add-flags "--app=$out/lib/sabaki/app"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "sabaki";
      desktopName = "Sabaki";
      comment = "Cross-platform Go/Baduk board and SGF editor";
      exec = "sabaki %F";
      icon = "sabaki";
      categories = [
        "Game"
        "BoardGame"
      ];
      mimeTypes = [
        "application/x-go-sgf"
        "application/x-go-ngf"
      ];
    })
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Cross-platform Go/Baduk board and SGF editor";
    homepage = "https://sabaki.yichuanshen.de/";
    changelog = "https://github.com/SabakiHQ/Sabaki/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "sabaki";
    platforms = lib.platforms.linux;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
})
