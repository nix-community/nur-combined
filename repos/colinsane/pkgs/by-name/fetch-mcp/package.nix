{
  lib,
  stdenv,
  stdenvNoCC,
  bun,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
  nix-update-script,
  writableTmpDirAsHomeHook,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "fetch-mcp";
  version = "2.0.1";

  src = fetchFromGitHub {
    owner = "zcaceres";
    repo = "fetch-mcp";
    rev = "v${finalAttrs.version}";
    hash = "sha256-WzhYMiuHBEKfzS2WWeIc+N5aSHCIfjqrfSG/rdbsits=";
  };

  # Upstream is a bun project and ships only `bun.lock`; nixpkgs has no
  # bun lockfile fetcher, so resolve the lockfile into a node_modules FOD.
  node_modules = stdenvNoCC.mkDerivation {
    pname = "${finalAttrs.pname}-node_modules";
    inherit (finalAttrs) version src;

    nativeBuildInputs = [
      bun
      writableTmpDirAsHomeHook
    ];

    dontConfigure = true;

    buildPhase = ''
      runHook preBuild
      export BUN_INSTALL_CACHE_DIR=$(mktemp -d)
      bun install \
        --cpu="*" \
        --os="*" \
        --libc="*" \
        --frozen-lockfile \
        --ignore-scripts \
        --no-progress \
        --production
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -R node_modules $out/
      runHook postInstall
    '';

    strictDeps = true;

    outputHash = "sha256-+f8SD8Fll/cUm8OYvWiSC4TMj7ZBOP37875+sYr7Adc=";
    outputHashAlgo = "sha256";
    outputHashMode = "recursive";
  };

  nativeBuildInputs = [
    bun
    makeWrapper
  ];

  buildInputs = [
    nodejs
  ];

  postPatch = ''
    cp -R ${finalAttrs.node_modules}/node_modules .
  '';

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    bun run build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/node_modules/mcp-fetch-server $out/bin
    cp -r dist package.json node_modules \
      $out/lib/node_modules/mcp-fetch-server/
    ln -s $out/lib/node_modules/mcp-fetch-server/dist/cli.js $out/bin/mcp-fetch
    ln -s $out/lib/node_modules/mcp-fetch-server/dist/index.js $out/bin/mcp-fetch-server
    runHook postInstall
  '';

  strictDeps = true;

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--subpackage"
      "node_modules"
    ];
  };

  meta = {
    description = "MCP server and CLI for fetching web content as HTML, Markdown, plain text, JSON, or YouTube transcripts";
    homepage = "https://github.com/zcaceres/fetch-mcp";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
    # bun is not available on musl in nixpkgs.
    # official upstream support arrives with bun 1.4.5.
    broken = stdenv.hostPlatform.isMusl;
  };
})
