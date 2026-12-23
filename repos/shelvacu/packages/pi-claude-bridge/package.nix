{
  lib,
  buildNpmPackage,
  fetchNpmDeps,
  jq,
  fetchFromGitHub,
  claude-code,
}:
buildNpmPackage (finalAttrs: {
  pname = "pi-claude-bridge";
  version = "0.13.4";

  src = fetchFromGitHub {
    owner = "elidickinson";
    repo = "pi-claude-bridge";
    tag = "v${finalAttrs.version}";
    hash = "sha256-YApZGZhyrk3KciaXIlUHOINyz0E+0XcSIUXqyQJTOoQ=";
  };

  # drop the SDK's bundled per-platform claude binaries; nixpkgs claude-code is used instead
  postPatch = ''
    jq '.packages |= with_entries(select(.key | startswith("node_modules/@anthropic-ai/claude-agent-sdk-") | not))
      | del(.packages["node_modules/@anthropic-ai/claude-agent-sdk"].optionalDependencies)' \
      package-lock.json > package-lock.json.new
    mv package-lock.json.new package-lock.json
    substituteInPlace src/index.ts \
      --replace-fail 'providerSettings = config.provider ?? {};' \
        'providerSettings = { pathToClaudeCodeExecutable: "${lib.getExe claude-code}", ...config.provider };'
  '';

  npmDeps = fetchNpmDeps {
    inherit (finalAttrs) src postPatch;
    nativeBuildInputs = [ jq ];
    name = "${finalAttrs.pname}-${finalAttrs.version}-npm-deps";
    hash = "sha256-9CAQJUtNqJrTcZx7JckMi9ck5Ljknq0MExa/AkFXePE=";
  };

  nativeBuildInputs = [ jq ];

  dontNpmBuild = true;
  npmInstallFlags = [ "--omit=dev" ];
  npmPruneFlags = [ "--omit=dev" ];
  meta = {
    description = "pi extension that uses Claude Code (via the Agent SDK) as a model provider";
    homepage = "https://github.com/elidickinson/pi-claude-bridge";
    license = lib.licenses.mit;
  };
})
