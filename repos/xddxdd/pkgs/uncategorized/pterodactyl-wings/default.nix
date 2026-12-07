{
  fetchFromGitHub,
  lib,
  nix-update-script,
  buildGoModule,
}:
buildGoModule (finalAttrs: {
  pname = "pterodactyl-wings";
  version = "1.13.6-unstable-2026-12-01";
  src = fetchFromGitHub {
    owner = "pterodactyl";
    repo = "wings";
    rev = "4ff4cae99a0c84c3823013ec91d381701d232a2d";
    hash = "sha256-keyViWbPIcfcZi56xo53FrwXsAOsOSN8j2ziWKuzNpI=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-98hvLcpcsZqC0DQ8JQ+xQ/OmvQ2fvO7neSBf3NHLlZw=";

  doCheck = false;

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    mainProgram = "wings";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Server control plane for Pterodactyl Panel";
    homepage = "https://pterodactyl.io";
    license = lib.licenses.mit;
  };
})
