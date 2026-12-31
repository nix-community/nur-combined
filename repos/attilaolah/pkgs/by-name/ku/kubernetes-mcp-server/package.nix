{
  lib,
  buildGoLatestModule,
  source,
  versionCheckHook,
}:
buildGoLatestModule {
  pname = "kubernetes-mcp-server";
  version = lib.removePrefix "v" source.version;
  inherit (source) src;

  vendorHash = "sha256-Ati8jQsSGcyeLQYItrO8tgAcv7HZoKVglJ/m8vSRK/8=";
  subPackages = ["cmd/kubernetes-mcp-server"];
  ldflags = ["-X github.com/containers/kubernetes-mcp-server/pkg/version.Version=${source.version}"];

  checkPhase = ''
    runHook preCheck
    export GOFLAGS=''${GOFLAGS//-trimpath/}
    # Kiali discovery tests assume DNS failures are not temporary, unlike in the sandbox.
    go test $checkFlags -skip '^TestHasKiali_DiscoverFromCR$' $(
      go list ./... |
      # Starts an envtest control plane and downloads its binaries.
      grep -v '/pkg/mcp$'
    )
    runHook postCheck
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [versionCheckHook];

  meta = {
    description = "MCP server for Kubernetes";
    homepage = "https://github.com/containers/kubernetes-mcp-server";
    license = lib.licenses.asl20;
    mainProgram = "kubernetes-mcp-server";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
