{
  buildNpmPackage,
  fetchFromGitHub,
  lib,
  nix-update-script,
}:

buildNpmPackage {
  pname = "nanogpt-mcp";
  version = "1.5.0";

  src = fetchFromGitHub {
    owner = "Nano-GPT-com";
    repo = "nanogpt-mcp";
    # XXX(2026-12-23): upstream does not publish git tags nor github releases.
    rev = "4e53e6070bd9f157b85c60dbdc98b89a3be55ce0";
    hash = "sha256-4ZWP/x7L6Emc+5fofSubhXiLeSXlSQ6zHPKKAlf6IiU=";
  };

  npmDepsHash = "sha256-fqh+UcBjuhofCM18hh8Ti7nlNgxtrvqoxEhe/B2T9os=";

  # upstream does not check in a lockfile: generate one with:
  # `npm install --package-lock-only @nanogpt/mcp`
  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--generate-lockfile"
    ];
  };

  meta = {
    description = "NanoGPT MCP server for Crush";
    documentation = "https://docs.nano-gpt.com/api-reference/miscellaneous/mcp-server#nanogpt-mcp-server";
    homepage = "https://github.com/Nano-GPT-com/nanogpt-mcp";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
}
