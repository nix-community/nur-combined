# Fetched from the Go module proxy so the whole
# opentelemetry-collector-contrib repository is not downloaded for one command.
{
  lib,
  buildGoModule,
  fetchzip,
}: let
  module = "github.com/open-telemetry/opentelemetry-collector-contrib/cmd/telemetrygen";
in
  buildGoModule rec {
    pname = "telemetrygen";
    version = "0.166.0";
    src = fetchzip {
      url = "https://proxy.golang.org/${module}/@v/v${version}.zip";
      stripRoot = false;
      hash = "sha256-soQJv+GIe7rp0al8bzIESJujLdpaOaF4Oz7wHoQvVGM=";
    };
    modRoot = "${module}@v${version}";
    vendorHash = "sha256-AuTXzpOPCssC6VLfsKYCsIYnk/g14SOKLJmej0/Jfic=";
    # Upstream tests start local servers.
    doCheck = false;
    meta = {
      description = "Generate OpenTelemetry traces, metrics and logs for testing pipelines";
      homepage = "https://github.com/open-telemetry/opentelemetry-collector-contrib/tree/main/cmd/telemetrygen";
      license = lib.licenses.asl20;
      maintainers = [lib.maintainers.akshatagarwl];
      mainProgram = "telemetrygen";
    };
  }
