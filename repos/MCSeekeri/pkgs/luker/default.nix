{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  nix-update-script,
}:

buildNpmPackage (finalAttrs: {
  pname = "luker";
  version = "2.9.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "funnycups";
    repo = "Luker";
    tag = "v${finalAttrs.version}";
    hash = "sha256-serpdowua0o2S77MmQvxsDTu0T5cIIUg14CJhPH0aBg=";
  };

  npmDepsHash = "sha256-u8irXwQdrxUDq7l3wkxi9uNKotG24P7OnXqcNKIriAM=";

  npmFlags = [
    "--no-audit"
    "--no-fund"
  ];
  npmInstallFlags = [ "--omit=dev" ];

  env.NODE_ENV = "production";

  postPatch = ''
    rm .npmrc
  '';

  buildPhase = ''
    runHook preBuild

    node ./docker/build-lib.js

    runHook postBuild
  '';

  postInstall = ''
    mkdir -p $out/lib/node_modules/@funnycups/luker/{backups,public/scripts/extensions/third-party}
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "SillyTavern fork focused on customizable AI chat interfaces";
    homepage = "https://github.com/funnycups/Luker";
    changelog = "https://github.com/funnycups/Luker/releases/tag/v${finalAttrs.version}";
    downloadPage = "https://github.com/funnycups/Luker/releases";
    license = lib.licenses.agpl3Plus;
    mainProgram = "luker";
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
})
