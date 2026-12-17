{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "uppies";
  version = "0-unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "schmayterling";
    repo = "uppies";
    rev = "e066523caaba238d359517a4239c8a3be74062c3";
    hash = "sha256-RgMfjfZlxsv8Oqmo4fT7wqewND3e3oePmVGuOl/H8PE=";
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
