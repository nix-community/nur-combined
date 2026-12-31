{
  lib,
  buildGoLatestModule,
  source,
}:
buildGoLatestModule {
  pname = "gcf-proxy";
  version = lib.removePrefix "v" source.version;
  inherit (source) src;

  vendorHash = "sha256-qfhhmjcsNuSeDCXyHBgz4bWc0aJvlgkPATm1+T7nHJg=";

  meta = {
    description = "MCP proxy converting JSON to Graph Compact Format";
    homepage = "https://github.com/blackwell-systems/gcf-proxy";
    license = lib.licenses.asl20;
    mainProgram = "gcf-proxy";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
