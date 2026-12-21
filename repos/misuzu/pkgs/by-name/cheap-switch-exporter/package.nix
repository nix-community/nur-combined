{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule rec {
  pname = "cheap-switch-exporter";
  version = "1.0.0-unstable-2026-12-02";

  src = fetchFromGitHub {
    owner = "pvelati";
    repo = "cheap-switch-exporter";
    rev = "05d68e0a5004c3c1cba754b7df5a27442338e3d6";
    hash = "sha256-ZcPDqissnE8FBhAX9eFjzalh3pid7m/UqFE4gJRPMow=";
  };

  vendorHash = "sha256-IDTWHx5nEPqJHqTtIqswJzf9Gstijrh09j8kXvlTdkc=";

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    inherit (src.meta) homepage;
    description = "Prometheus Exporter for cheap switch boxes without SNMP";
    mainProgram = "cheap-switch-exporter";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ misuzu ];
  };
}
