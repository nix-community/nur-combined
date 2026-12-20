{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "uppies";
  version = "1.0.0-unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "schmayterling";
    repo = "uppies";
    rev = "3ab3308985e055b71148ddf1c7c1faba7977affa";
    hash = "sha256-Fk8KvguyjRR1fBfC564ig+yLQEVIKG+fUyLxkDMU7yk=";
  };

  vendorHash = "sha256-L9Ie24kRSQGijkCYCWzjAAZfok6T2FcT4MWI1sJFT9o=";
  subPackages = [
    "cmd/uppies"
  ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "the cute and fast uptime monitor";
    homepage = "https://uppies.ryana.dev/";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ claymorwan ];
    mainProgram = "uppies";
  };
})
