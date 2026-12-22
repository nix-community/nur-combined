{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "uppies";
  version = "1.0.0-unstable-2026-12-21";

  src = fetchFromGitHub {
    owner = "schmayterling";
    repo = "uppies";
    rev = "fa5ad1917779a5946ea0f6d149a6239aad38d851";
    hash = "sha256-wXupt+7aB+8RJ4JURwoBy242Mui9waid4SUwyGjGbbc=";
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
