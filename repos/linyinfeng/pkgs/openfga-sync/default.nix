{
  lib,
  buildGoModule,
  cacert,
  dockerTools,
  fetchFromGitHub,
  go,
  nix-update-script,
  testers,
}:

buildGoModule (finalAttrs: {
  pname = "openfga-sync";
  version = "0-unstable-2026-11-16";

  src = fetchFromGitHub {
    owner = "FuturFusion";
    repo = "openfga-sync";
    rev = "666b1d67c54a021226eed3e0c277a530a75514b3";
    hash = "sha256-ss3RpKCLFPXjIk2aY+OikUzc1flbuvFjb3pkmICBbZk=";
  };

  vendorHash = "sha256-9IS1rNj1SJQ9K5C9tTnwFZwxXWqVhUUlGHCGs2LEqcc=";

  subPackages = [ "cmd/openfga-sync" ];

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-w"
    "-X github.com/FuturFusion/openfga-sync/internal/version.Version=${finalAttrs.version}"
  ];

  doCheck = true;

  passthru = {
    updateScriptEnabled = true;
    updateScript = nix-update-script {
      attrPath = finalAttrs.pname;
      extraArgs = [ "--version=branch=main" ];
    };
    tests.version = testers.testVersion { package = finalAttrs.finalPackage; };

    publishImage = true;
    image = dockerTools.buildLayeredImage {
      name = "ghcr.io/linyinfeng/nur-packages/openfga-sync";
      tag = "${finalAttrs.version}-${builtins.substring 0 12 finalAttrs.src.rev}";

      contents = [
        finalAttrs.finalPackage
        cacert
      ];

      config = {
        Entrypoint = [ "/bin/openfga-sync" ];
        User = "65532:65532";
        Labels = {
          "org.opencontainers.image.title" = finalAttrs.pname;
          "org.opencontainers.image.description" = finalAttrs.meta.description;
          "org.opencontainers.image.url" = finalAttrs.meta.homepage;
          "org.opencontainers.image.source" = "https://github.com/linyinfeng/nur-packages";
          "org.opencontainers.image.version" = finalAttrs.version;
          "org.opencontainers.image.revision" = finalAttrs.src.rev;
          "org.opencontainers.image.licenses" = "Apache-2.0";
        };
      };
    };
  };

  meta = {
    description = "Synchronization tool between identity providers and OpenFGA stores";
    homepage = "https://github.com/FuturFusion/openfga-sync";
    license = lib.licenses.asl20;
    mainProgram = "openfga-sync";
    maintainers = [ lib.maintainers.yinfeng ];
    platforms = lib.platforms.linux;
    # Older nixpkgs (including our stable checks) cannot satisfy upstream go.mod.
    broken = lib.versionOlder go.version "1.25.12";
  };
})
