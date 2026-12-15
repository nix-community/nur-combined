# golang.org/x/perf has no tagged releases, so this follows master.
{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule {
  pname = "benchstat";
  version = "0-unstable-2026-11-17";
  src = fetchFromGitHub {
    owner = "golang";
    repo = "perf";
    rev = "4febdb082b2ce2a0f9f6f496698aa5a2273279b8";
    hash = "sha256-nHcqLEsIkT6GaF42hKsgGcoqCFgHY8bmPf5kdccjVE8=";
  };
  vendorHash = "sha256-wJDyOBQ6aoOSv81QjCj+sUSeFkyvTnbNQLmG4H3eyDs=";
  subPackages = ["cmd/benchstat"];
  meta = {
    description = "Compute statistical summaries and A/B comparisons of Go benchmarks";
    homepage = "https://pkg.go.dev/golang.org/x/perf/cmd/benchstat";
    license = lib.licenses.bsd3;
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "benchstat";
  };
}
