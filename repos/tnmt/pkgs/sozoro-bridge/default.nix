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
  version = "1.157.0";

  src = fetchFromGitHub {
    owner = "K9i-0";
    repo = "sozoro";
    rev = "bridge/v${finalAttrs.version}";
    hash = "sha256-Y/LnA/h9svCUtgdi4+J5BqM1l9GOf45lQXYzz8knZHk=";
  };

  # Let the wrapper pin the Claude Code binary; upstream offers no option for
  # pathToClaudeCodeExecutable. Anchored on a single line instead of a diff so
  # the frequent upstream edits around it don't break the update job.
  postPatch = ''
    substituteInPlace packages/bridge/src/sdk-process.ts \
      --replace-fail \
        'permissionMode: this._permissionMode ?? "default",' \
        'permissionMode: this._permissionMode ?? "default", ...(process.env.CLAUDE_CODE_EXECUTABLE ? { pathToClaudeCodeExecutable: process.env.CLAUDE_CODE_EXECUTABLE } : {}),'
  '';

  npmWorkspace = "packages/bridge";
  npmDepsHash = "sha256-RjPOynPFV9vixmcqSJJUzmIIMzzDKsRxY5vy2xDhqRU=";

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
    # The bridge itself is MIT, but the wrapper pins the unfree claude-code;
    # listing unfree keeps ci.nix from evaluating it without allowUnfree.
    license = with lib.licenses; [
      mit
      unfree
    ];
    mainProgram = "sozoro-bridge";
    platforms = lib.platforms.linux;
  };
})
