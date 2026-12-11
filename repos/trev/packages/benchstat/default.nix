{
  buildGoModule,
  fetchFromGitHub,
  lib,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "benchstat";
  version = "0-unstable-2026-12-09";

  src = fetchFromGitHub {
    owner = "golang";
    repo = "perf";
    rev = "331cfee220ce54d788076ce2dacde2fcfb53519a";
    hash = "sha256-J3q3c7/4euHzsuOUcVCDtRl7HaE8CkRxLyx5APCCFZ4=";
  };

  vendorHash = "sha256-3sBprIwhIq9hnEWfqcSgPeOAhvH3yV5NG3pE83LW2c8=";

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
