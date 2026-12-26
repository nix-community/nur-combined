{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule {
  pname = "yggmail";
  version = "0-unstable-2026-12-20";

  src = fetchFromGitHub {
    owner = "neilalexander";
    repo = "yggmail";
    rev = "29dbbe9250e29043bc15288ba92407bd45320fe5";
    hash = "sha256-bICQPhNl0Qdsutw4sPlx8Ds2GI67kZZPNboGoDPqc+0=";
  };

  vendorHash = "sha256-J+Tpe8Qqtd8paBMiJpxH7HvI2/d4ItNjmF6tGoIKacM=";

  ldflags = [
    "-s"
    "-w"
  ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "End-to-end encrypted email for the mesh networking age";
    homepage = "https://github.com/neilalexander/yggmail";
    license = lib.licenses.mpl20;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "yggmail";
  };
}
