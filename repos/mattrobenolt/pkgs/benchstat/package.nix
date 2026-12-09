{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule {
  pname = "benchstat";
  version = "unstable-2026-12-08";

  src = fetchFromGitHub {
    owner = "golang";
    repo = "perf";
    rev = "96dec0409c4f16b8e0de81a3e6d909626e7b95b4";
    hash = "sha256-lsiHQC1qD/RNbBdo5ktVj0UoOaqqgWRgBf3KZYg9vI0=";
  };

  subPackages = [ "cmd/benchstat" ];

  vendorHash = "sha256-/sjpuTcXOpehZAjoRYkNQr1GEmaM+CvDzfYirIAgzD8=";

  meta = with lib; {
    description = "Compute and compare statistics about benchmark results";
    homepage = "https://pkg.go.dev/golang.org/x/perf/cmd/benchstat";
    license = licenses.bsd3;
    maintainers = [ ];
    mainProgram = "benchstat";
  };
}
