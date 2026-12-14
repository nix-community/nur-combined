{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpmBuildHook,
  pnpmConfigHook,
  pnpm_12,
  nodejs,
  electron,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  desktopToDarwinBundle,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "artmatic";
  version = "beta-unstable-2026-12-08";

  src = fetchFromGitHub {
    owner = "OxygenNine";
    repo = "artmatic";
    rev = "3c9d7a6dfaa258eda4ef83da460746eed0fedf22";
    hash = "sha256-ru6F15xdC5dD+N1uCdT3RwbKeCJYbIwoW5P814/jUDM=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_12;
    fetcherVersion = 5;
    hash = "sha256-mybrhkym4XlULhPKYMahY8NYDRvxN1bEamT9K8Ozh+c=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    nodejs
    pnpmBuildHook
    pnpmConfigHook
    pnpm_12
    makeWrapper
    copyDesktopItems
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ desktopToDarwinBundle ];

  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
  };

  postPatch = ''
    substituteInPlace desktop/main.mjs \
      --replace-fail "path.join(__dirname, '..', '.tmp-electron')" \
                     "path.join(app.getPath('appData'), 'artmatic')"
    substituteInPlace desktop/main.mjs \
      --replace-fail "async function main() {" "async function main() {
      if (process.platform !== 'darwin') require('electron').Menu.setApplicationMenu(null)"
  '';

  installPhase = ''
    runHook preInstall

    appDir=$out/share/artmatic
    install -d "$appDir/dist" "$appDir/scripts"
    cp -R dist/. "$appDir/dist/"
    install -m644 \
      desktop/main.mjs \
      desktop/host.mjs \
      desktop/preload.cjs \
      desktop/permit.mjs \
      desktop/icon.ico \
      "$appDir/"
    install -m644 scripts/capacity.mjs scripts/llm-proxy.mjs "$appDir/scripts/"
    install -m644 server/llm-routes.json LICENSE CREDITS.md "$appDir/"

    appVersion=$(node -p "require('./package.json').version")
    cat > "$appDir/package.json" <<EOF
    {
      "name": "artmatic",
      "productName": "Artmatic",
      "version": "$appVersion",
      "type": "module",
      "main": "main.mjs"
    }
    EOF

    makeWrapper ${lib.getExe electron} $out/bin/artmatic \
      ${lib.optionalString stdenv.hostPlatform.isLinux ''--add-flags "--class=artmatic"''} \
      --add-flags "$appDir" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"

    install -Dm644 src/assets/brand/artmatic-small-light.svg \
      $out/share/icons/hicolor/scalable/apps/artmatic.svg

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "artmatic";
      desktopName = "Artmatic";
      comment = "Open-source editor for algorithmic art and glitch art";
      exec = "artmatic %U";
      icon = "artmatic";
      terminal = false;
      categories = [
        "AudioVideo"
        "Graphics"
      ];
      startupWMClass = "artmatic";
    })
  ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Web-native open-source editing software for algorithmic art and glitch art";
    longDescription = ''
      Artmatic is a web-native video editor aimed at algorithmic and glitch art.
      It ships a timeline, keyframe curves, cellular-automaton and fractal
      generators, glitch effects, gl-transitions, typography compositing, audio
      with BPM detection, and MP4/PNG/GIF export. This package wraps the bundled
      web app in an Electron shell so it runs as a desktop application with
      local file access.
    '';
    homepage = "https://github.com/OxygenNine/artmatic";
    license = lib.licenses.asl20;
    mainProgram = "artmatic";
    platforms = electron.meta.platforms;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
})
