{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
}:
buildNpmPackage (finalAttrs: {
  pname = "hindsight-coding-agents";
  version = "0.9.1";

  # npm's `gitHead` for @vectorize-io/hindsight-coding-agents.
  # GitHub serves this partial clone with blob:none; only the package subtree
  # is checked out instead of the 212 MB monorepo.
  src = fetchFromGitHub {
    owner = "hindsightai";
    repo = "hindsight";
    rev = "a606a74a36e58540d42246f77a61768d12ddac93";
    sparseCheckout = [ "hindsight-integrations/coding-agents" ];
    hash = "sha256-Ai5pYAU7tHGt/6qFWDLO4d5ezAk/8Oy09DuLhl6IfjU=";
  };

  sourceRoot = "${finalAttrs.src.name}/hindsight-integrations/coding-agents";

  npmDepsHash = "sha256-Al8TtaTsI4rBtj4MxlZmxmNxhcHiWhoUULoHl1b6Vf0=";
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
