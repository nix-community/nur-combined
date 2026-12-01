{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
}:
buildNpmPackage (finalAttrs: {
  pname = "hindsight-coding-agents";
  version = "0.9.0";

  # npm's `gitHead` for @vectorize-io/hindsight-coding-agents@0.9.0.
  # GitHub serves this partial clone with blob:none; only the package subtree
  # is checked out instead of the 212 MB monorepo.
  src = fetchFromGitHub {
    owner = "vectorize-io";
    repo = "hindsight";
    rev = "bd3ecdde448909a1b8af02a69c81618991a4c3f3";
    sparseCheckout = [ "hindsight-integrations/coding-agents" ];
    hash = "sha256-cZrpsHlvTQh7bjxSDfcIvxZMUI2sy20wpa4e5evmo+U=";
  };

  sourceRoot = "${finalAttrs.src.name}/hindsight-integrations/coding-agents";

  npmDepsHash = "sha256-ZWVFWdgtCaiQ8YazS0pNpZkHGGNzlnr6rRvGQKPSxu8=";
  npmInstallFlags = [ "--ignore-scripts" ];
  # package.json's prepublishOnly is clean + skill:build + tsup.
  npmBuildScript = "prepublishOnly";

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/hindsight-coding-agents
    cp -r dist skill index.js cordis.patch.yml plugin.json hooks \
      $out/lib/hindsight-coding-agents/
    mkdir -p $out/bin
    makeWrapper ${nodejs}/bin/node $out/bin/hindsight-coding-agents \
      --add-flags $out/lib/hindsight-coding-agents/dist/installer.js \
      --prefix PATH : ${lib.makeBinPath [ nodejs ]}
    runHook postInstall
  '';

  meta = {
    description = "Hindsight long-term memory for coding agents";
    homepage = "https://github.com/vectorize-io/hindsight";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    mainProgram = "hindsight-coding-agents";
  };
})
