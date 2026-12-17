{
  fetchFromGitHub,
  lib,
  nix-update-script,
  buildGoModule,
}:
buildGoModule (finalAttrs: {
  pname = "pterodactyl-wings";
  version = "1.13.6-unstable-2026-12-16";
  src = fetchFromGitHub {
    owner = "pterodactyl";
    repo = "wings";
    rev = "48247d7845c221c36f9fc4679b1efd4eedab90a3";
    hash = "sha256-2Ag7LNc60v51KfS4MLF9JgwgVCl9lCKbBiSK0G5XV8M=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-6qlfwmXoVFvgI4mTEqDAOgotOFUXnWoX9Pqp6xYEH7w=";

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
