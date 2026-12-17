{
  buildGo127Module, # TODO: rollback to buildGoModule once it's using Go >=1.27
  buildNpmPackage,
  fetchFromGitHub,
  nix-update-script,
  lib,
}:
buildGo127Module (finalAttrs: {
  pname = "safebucket";
  version = "0.9.3";

  src = fetchFromGitHub {
    owner = "safebucket";
    repo = "safebucket";
    tag = "v${finalAttrs.version}";
    hash = "sha256-CGdMMTnS2Rcc4Ub/tcAt7N1Uykok8juM3jhNZpija+0=";
  };

  vendorHash = "sha256-S/nxyxfARFemmLalW//9lyS1x2g5kESxzrLnVTG0FyU=";

  strictDeps = true;
  __structuredAttrs = true;

  env.CGO_ENABLED = 1;

  ldflags = [
    "-s"
    "-w"
  ];

  preBuild = ''
    mkdir -p web/dist
    cp -r ${finalAttrs.passthru.frontend}/. web/dist
  '';

  passthru = {
    updateScript = nix-update-script {
      extraArgs = [
        "--flake"
        "--subpackage"
        "frontend"
      ];
    };

    frontend = buildNpmPackage {
      pname = "safebucket-frontend";
      inherit (finalAttrs) src version;

      strictDeps = true;
      __structuredAttrs = true;

      sourceRoot = "${finalAttrs.src.name}/web";

      npmDepsHash = "sha256-y3X8uPhTS38YXKuTitjL+JlAZpNLDSJn2ZRyeGEVOYY=";

      installPhase = ''
        runHook preInstall

        mkdir $out
        cp -r dist/. $out

        runHook postInstall
      '';
    };
  };

  meta = {
    mainProgram = "safebucket";
    description = "On-prem file sharing made simple, fast and safe.";
    homepage = "https://github.com/safebucket/safebucket";
    changelog = "https://github.com/safebucket/safebucket/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
