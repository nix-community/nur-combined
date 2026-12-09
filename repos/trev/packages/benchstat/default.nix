{
  buildGoModule,
  fetchFromGitHub,
  lib,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "benchstat";
  version = "0-unstable-2026-12-08";

  src = fetchFromGitHub {
    owner = "golang";
    repo = "perf";
    rev = "96dec0409c4f16b8e0de81a3e6d909626e7b95b4";
    hash = "sha256-lsiHQC1qD/RNbBdo5ktVj0UoOaqqgWRgBf3KZYg9vI0=";
  };

  vendorHash = "sha256-/sjpuTcXOpehZAjoRYkNQr1GEmaM+CvDzfYirIAgzD8=";

  subPackages = [ "cmd/benchstat" ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--commit"
      "--version=branch=master"
      finalAttrs.pname
    ];
  };

  meta = {
    description = "Computes statistical summaries and A/B comparisons of Go benchmarks";
    mainProgram = "benchstat";
    homepage = "https://pkg.go.dev/golang.org/x/perf/cmd/benchstat";
    changelog = "https://github.com/golang/perf/commits/master";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.all;
  };
})
