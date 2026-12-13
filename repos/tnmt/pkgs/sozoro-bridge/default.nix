{
  lib,
  fetchFromGitHub,
  buildNpmPackage,
  nodejs_22,
  claude-code,
  makeWrapper,
  nix-update-script,
}:

buildNpmPackage (finalAttrs: {
  pname = "sozoro-bridge";
  version = "1.139.1";

  src = fetchFromGitHub {
    owner = "K9i-0";
    repo = "sozoro";
    rev = "bridge/v${finalAttrs.version}";
    hash = "sha256-pAkHcg17J3vdlOB1VYz+yM7V9bs/GL4akK+i/1Z+9Sc=";
  };

  patches = [ ./sdk-process-claude-path.patch ];

  npmWorkspace = "packages/bridge";
  npmDepsHash = "sha256-is/YGD/weiioYuFCS/pWUJIe3gFA5CofL9qCPrpufZg=";

  nodejs = nodejs_22;

  nativeBuildInputs = [ makeWrapper ];

  dontNpmPrune = true;

  installPhase = ''
    runHook preInstall

    bridgeOut=$out/lib/node_modules/sozoro-bridge
    mkdir -p "$bridgeOut"
    cp -r packages/bridge/dist packages/bridge/relay "$bridgeOut/"
    cp packages/bridge/package.json "$bridgeOut/"

    # Hoisted deps live at the monorepo root; move the tree under the bridge
    # workspace so the installed package is self-contained.
    mv node_modules "$bridgeOut/node_modules"

    # Workspace-local deps (e.g. @anthropic-ai/claude-agent-sdk, which can't
    # hoist because it collides with @anthropic-ai/sdk at the root) live under
    # packages/bridge/node_modules. Merge them into the hoisted tree.
    if [ -d packages/bridge/node_modules ]; then
      cp -rn packages/bridge/node_modules/. "$bridgeOut/node_modules/"
    fi

    # Self-referential workspace symlink dangles once node_modules is moved.
    rm -f "$bridgeOut/node_modules/sozoro-bridge"

    # claude-agent-sdk 0.3.x ProcessTransport spawns child processes but never
    # attaches an error listener to the child's stdin Writable. When sozoro
    # races two codex app-server children (history canonicaliser + main
    # session) the loser's stdin closes, the next async write emits EPIPE on
    # the Socket, and the unhandled error crashes the bridge. Silence those
    # async stdin errors so the synchronous try/catch in write() keeps owning
    # the error path.
    sed -i "s|processStdin=this.process.stdin|&,this.processStdin.on('error',()=>{})|" \
      "$bridgeOut/node_modules/@anthropic-ai/claude-agent-sdk/sdk.mjs"

    mkdir -p $out/bin
    ln -s "$bridgeOut/dist/cli.js" $out/bin/sozoro-bridge
    chmod +x "$bridgeOut/dist/cli.js"

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/sozoro-bridge \
      --set CLAUDE_CODE_EXECUTABLE ${claude-code}/bin/claude \
      --prefix PATH : ${lib.makeBinPath [ claude-code ]}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "bridge/v(.+)"
      "--use-github-releases"
    ];
  };

  meta = {
    description = "Bridge server connecting Claude Agent SDK and Codex CLI to mobile devices";
    homepage = "https://github.com/K9i-0/sozoro";
    license = lib.licenses.mit;
    mainProgram = "sozoro-bridge";
    platforms = lib.platforms.linux;
  };
})
