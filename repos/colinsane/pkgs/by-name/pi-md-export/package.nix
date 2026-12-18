{
  fetchFromGitHub,
  gitUpdater,
  lib,
  nodejs,
  stdenv,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "pi-md-export";
  version = "0.5.16";

  src = fetchFromGitHub {
    owner = "w-winter";
    repo = "dot314";
    rev = "v${finalAttrs.version}";
    hash = "sha256-/B5a8kPhjJGTNALge5O5wpCAwlRQ/gywcCAMjTKoztg=";
  };

  nativeBuildInputs = [
    nodejs
  ];

  # the "copy-to-clipboard" feature hangs pi if this is inpatched...
  # postPatch = ''
  #   substituteInPlace extensions/md.ts \
  #     --replace-fail 'pbcopy' 'wl-copy'
  # '';

  buildPhase = ''
    runHook preBuild

    cd packages/pi-md-export
    npm run prepack

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cp -R . $out
    runHook postInstall
  '';

  passthru.updateScript = gitUpdater {
    rev-prefix = "v";
  };

  meta = {
    description = "Export Pi sessions (last N turns, full branch, or full session) to readable Markdown on clipboard or local file, with opt-in tool call and thinking block inclusion";
    homepage = "https://github.com/w-winter/dot314/tree/main/packages/pi-md-export";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
