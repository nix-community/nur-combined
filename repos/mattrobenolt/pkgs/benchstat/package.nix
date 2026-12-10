{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule {
  pname = "benchstat";
  version = "unstable-2026-12-09";

  src = fetchFromGitHub {
    owner = "golang";
    repo = "perf";
    rev = "331cfee220ce54d788076ce2dacde2fcfb53519a";
    hash = "sha256-J3q3c7/4euHzsuOUcVCDtRl7HaE8CkRxLyx5APCCFZ4=";
  };

  subPackages = [ "cmd/benchstat" ];

  vendorHash = "sha256-3sBprIwhIq9hnEWfqcSgPeOAhvH3yV5NG3pE83LW2c8=";

  meta = with lib; {
    description = "Compute and compare statistics about benchmark results";
    homepage = "https://pkg.go.dev/golang.org/x/perf/cmd/benchstat";
    license = licenses.bsd3;
    maintainers = [ ];
    mainProgram = "benchstat";
  };
}
