{
  lib,
  buildGoModule,
  fetchFromGitHub,
  installShellFiles,
}:

buildGoModule (finalAttrs: {
  pname = "osmctl";
  version = "0-unstable-2026-12-19";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "HappyHackingSpace";
    repo = "osmctl";
    rev = "fcc1fcbb222b617c6cc3e6cca78024083de43646";
    hash = "sha256-8iU8wvDyRlYywmfNkzURMoSvIux9mPHklJp/PMOA7ls=";
  };

  vendorHash = "sha256-h0/t6oadlxAC6UR1zx4J8CdP/WBf3MZnivrwOMPydNo=";

  subPackages = [ "cmd/osmctl" ];

  nativeBuildInputs = [ installShellFiles ];

  ldflags = [ "-s" ];

  postInstall = ''
    CGO_ENABLED=0 GOOS= GOARCH= go run ./tools/gendocs -man
    installManPage docs/man/*
  '';

  meta = {
    description = "OpenStreetMap from the terminal";
    homepage = "https://github.com/HappyHackingSpace/osmctl";
    license = lib.licenses.mit;
    mainProgram = "osmctl";
    maintainers = [ lib.maintainers.sikmir ];
  };
})
