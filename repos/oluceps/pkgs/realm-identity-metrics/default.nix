{
  lib,
  buildGo127Module,
}:
buildGo127Module {
  pname = "realm-identity-metrics";
  version = "0.1.0";

  src = lib.cleanSource ./.;
  vendorHash = "sha256-Q1XEsl3oCrj27Gye2tqRM4f5C04OzQKD+b5O6XRwQXg=";
  subPackages = [ "." ];

  env.CGO_ENABLED = "0";
  ldflags = [
    "-s"
    "-w"
  ];

  checkPhase = ''
    runHook preCheck
    go test ./...
    runHook postCheck
  '';

  meta = {
    description = "Public SPIRE certificate metadata and pinned bootstrap trust metrics";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "realm-identity-metrics";
  };
}
