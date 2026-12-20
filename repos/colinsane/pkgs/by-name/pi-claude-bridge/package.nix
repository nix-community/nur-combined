# CONFIGURATION:
# ~/.config/pi/claude-bridge.json:
# - optionally: populate `provider.pathToClaudeCodeExecutable` with a path to your `claude` binary.
#   by default the package links nixpkgs' claude-code binary, as the upstream-bundled one assumes a glibc under /lib64.
{
  claude-code,
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-claude-bridge";
  version = "0.13.3";

  src = fetchFromGitHub {
    owner = "elidickinson";
    repo = "pi-claude-bridge";
    rev = "v${finalAttrs.version}";
    hash = "sha256-PtyAv+KSbL4ruNv0q1mEo0FkwCpPeutc+ocAudcduRY=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-OVR0IV3RJNHpZt41Wnf8HPkrLs5BW5zG3hxacJsH9hg=";

  dontNpmBuild = true; # package.json defines no build script

  # use nixpkgs' (patchelf'd) claude-code instead of the SDK's bundled, unpatched binary.
  # done post-install rather than post-patch, else claude-code leaks into the npmDeps FOD.
  postInstall = ''
    rm -r $out/node_modules/@anthropic-ai/claude-agent-sdk-*
    substituteInPlace $out/src/cc-child.ts \
      --replace-fail \
        'export function bundledClaudeExecutable(): string | undefined {' \
        'export function bundledClaudeExecutable(): string | undefined { return "${lib.getExe claude-code}";'
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pi extension that uses Claude Code (via Agent SDK) as a model provider and adds an AskClaude tool";
    homepage = "https://github.com/elidickinson/pi-claude-bridge";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
