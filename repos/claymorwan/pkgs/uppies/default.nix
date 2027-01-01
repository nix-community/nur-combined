{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "uppies";
  version = "1.1.0-unstable-2026-12-30";

  src = fetchFromGitHub {
    owner = "schmayterling";
    repo = "uppies";
    rev = "b24fd4f45f0b8bf39816099484cc885e198ccff5";
    hash = "sha256-qHJdgpW1hfUnTwizKjLaHN6exA7fqmOTCZaRLDT+4UM=";
  };

  vendorHash = "sha256-5tSPfzVd1oFWEuTtG4AE167fNoCMUDNC336lEjCq/Tg=";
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
