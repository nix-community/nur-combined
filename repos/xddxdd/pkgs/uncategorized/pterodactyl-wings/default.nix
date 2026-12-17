{
  fetchFromGitHub,
  lib,
  nix-update-script,
  buildGoModule,
}:
buildGoModule (finalAttrs: {
  pname = "pterodactyl-wings";
  version = "1.13.6-unstable-2026-12-17";
  src = fetchFromGitHub {
    owner = "pterodactyl";
    repo = "wings";
    rev = "cf6a18628f91a75221d9fc49331d7a3f3a87fd23";
    hash = "sha256-lWjhmtDAo4GdnaESWPMMq3S8scO/UnfV1lar9UV7UQk=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-dQIjeHcLAhIcutDtz30+LGaQN2geoAGONdlP0kR6C8A=";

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
