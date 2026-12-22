{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
}:
buildNpmPackage (finalAttrs: {
  pname = "hindsight-coding-agents";
  version = "0.10.1";

  # npm's `gitHead` for @vectorize-io/hindsight-coding-agents.
  # GitHub serves this partial clone with blob:none; only the package subtree
  # is checked out instead of the 212 MB monorepo.
  src = fetchFromGitHub {
    owner = "hindsightai";
    repo = "hindsight";
    rev = "2d0bbd5099bc9e232d76b88bd86351c4b228d0c1";
    sparseCheckout = [ "hindsight-integrations/coding-agents" ];
    hash = "sha256-XJLra4aBBmkePGvTxwoCRd9+tCZAOJSJmoWLIC7iXZ0=";
  };

  sourceRoot = "${finalAttrs.src.name}/hindsight-integrations/coding-agents";

  npmDepsHash = "sha256-qpV2JyWmIiIAKa9eXuPCwJCGXCrGQJMNkTQPajQXvFQ=";
  npmInstallFlags = [ "--ignore-scripts" ];
  # package.json's prepublishOnly is clean + skill:build + tsup.
  npmBuildScript = "prepublishOnly";

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/hindsight-coding-agents
    cp -r dist skill index.js package.json cordis.patch.yml plugin.json hooks \
      $out/lib/hindsight-coding-agents/
    mkdir -p $out/bin
    makeWrapper ${nodejs}/bin/node $out/bin/hindsight-coding-agents \
      --add-flags $out/lib/hindsight-coding-agents/dist/installer.js \
      --prefix PATH : ${lib.makeBinPath [ nodejs ]}
    runHook postInstall
  '';

  meta = {
    description = "Long-term project memory for coding agents, backed by Hindsight.";
    homepage = "https://github.com/hindsightai/hindsight";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    mainProgram = "hindsight-coding-agents";
  };
})
