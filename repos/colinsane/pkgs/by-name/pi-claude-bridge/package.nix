# CONFIGURATION:
# ~/.config/pi/claude-bridge.json:
# - optionally: populate `provider.pathToClaudeCodeExecutable` with a path to your `claude` binary.
#   by default the package links nixpkgs' claude-code binary, as the upstream-bundled one assumes a glibc under /lib64.
{
  buildPackages,
  claude-code,
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-claude-bridge";
  version = "0.13.4";

  src = fetchFromGitHub {
    owner = "elidickinson";
    repo = "pi-claude-bridge";
    rev = "v${finalAttrs.version}";
    hash = "sha256-YApZGZhyrk3KciaXIlUHOINyz0E+0XcSIUXqyQJTOoQ=";
  };

  postPatch = ''
    mkdir -p extensions/pi-claude-bridge
    echo 'export { default } from "../../src/index.ts";' > extensions/pi-claude-bridge/index.ts
    substituteInPlace package.json --replace-fail \
      '"./src/index.ts"' \
      '"./extensions/pi-claude-bridge"'
    ${lib.getExe buildPackages.jq} \
      '.files = .files + ["extensions/pi-claude-bridge"]' \
      package.json \
      | ${lib.getExe buildPackages.sponge} package.json
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-HVtH3/4Vf9C3cNN9f5bE7lu2wMcLm3OvavFp1mAhzvY=";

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
