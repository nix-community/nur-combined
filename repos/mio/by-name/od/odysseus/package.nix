{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchPypi,
  python314,
  makeWrapper,
  agent-browser,
  chromium,
  ffmpeg-headless,
  ffmpeg_8-headless,
  git,
  openssh,
  tmux,
  nix-update,
  writeShellApplication,
}:

let
  overrides = import ./python-overrides.nix {
    inherit fetchFromGitHub fetchPypi ffmpeg_8-headless;
  };

  pythonEnv = python314.withPackages (
    ps:
    let
      packages = ps // overrides packages ps;
    in
    with packages;
    [
      aiohttp
      bcrypt
      beautifulsoup4
      caldav
      certifi
      charset-normalizer
      croniter
      cryptography
      ddgs
      fastapi
      fastembed
      faster-whisper
      grpcio
      httpcore
      httpx
      icalendar
      markdown
      markitdown
      matplotlib
      mcp
      nh3
      numpy
      onnxruntime
      pdfplumber
      pillow
      psd-tools
      psycopg2
      pydantic
      pydantic-settings
      pyotp
      pypdf
      pypdfium2
      python-dateutil
      python-docx
      python-dotenv
      python-magic
      python-multipart
      qrcode
      rapidocr
      soupsieve
      sqlalchemy
      uvicorn
      youtube-transcript-api
      yt-dlp
    ]
    ++ markitdown.optional-dependencies.docx
    ++ markitdown.optional-dependencies.pptx
    ++ markitdown.optional-dependencies.xlsx
    ++ markitdown.optional-dependencies.xls
  );
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "odysseus";
  version = "1.0.8";

  src = fetchFromGitHub {
    name = "odysseus-${finalAttrs.version}-source";
    owner = "odysseus-dev";
    repo = "odysseus";
    tag = "v${finalAttrs.version}";
    hash = "sha256-EARpYBclgjc/rmwC52h57ikAz5YtZjAu3jt5aaDzros=";
  };

  nativeBuildInputs = [
    git
    makeWrapper
    python314
  ];

  postPatch = ''
    substituteInPlace app.py \
      --replace-fail 'load_dotenv(encoding=' 'load_dotenv(os.getenv("ODYSSEUS_ENV_FILE"), encoding='
    substituteInPlace src/runtime_paths.py \
      --replace-fail 'return os.path.join(get_app_root(), "data")' \
        'return os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "odysseus")'
  '';

  buildPhase = ''
    runHook preBuild
    python scripts/build_frontend.py
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    appDir="$out/share/odysseus"
    mkdir -p "$appDir"
    cp -r app.py backend companion core integrations mcp_servers resources routes scripts services src static \
      .env.example HARNESS_VERSION LICENSE ACKNOWLEDGMENTS.md THIRD_PARTY_PROVENANCE.json licenses "$appDir/"

    makeWrapper ${pythonEnv}/bin/python "$out/bin/odysseus" \
      --add-flags "$appDir/app.py" \
      --prefix PATH : ${
        lib.makeBinPath [
          ffmpeg-headless
          git
          openssh
          tmux
        ]
      } \
      --set-default AGENT_BROWSER_BIN ${lib.getExe agent-browser} \
      --set-default AGENT_BROWSER_EXECUTABLE_PATH ${lib.getExe chromium} \
      --set-default ODYSSEUS_BROWSER_EXECUTABLE ${lib.getExe chromium} \
      --set-default ODYSSEUS_BROWSER_MCP_REQUIRE_CACHE 1 \
      --run 'export ODYSSEUS_ENV_FILE="''${ODYSSEUS_ENV_FILE:-''${XDG_CONFIG_HOME:-$HOME/.config}/odysseus/.env}"'

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    ${pythonEnv}/bin/python scripts/check_no_orjson.py --installed
    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-odysseus";
    runtimeInputs = [ nix-update ];
    text = ''
      exec nix-update --flake --version-regex 'v([0-9]+\.[0-9]+\.[0-9]+)' odysseus "$@"
    '';
  };

  meta = {
    description = "Self-hosted AI workspace for local and API models";
    homepage = "https://github.com/odysseus-dev/odysseus";
    changelog = "https://github.com/odysseus-dev/odysseus/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.agpl3Plus;
    mainProgram = "odysseus";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
