{
  lib,
  buildGo127Module,
  fetchFromGitHub,
}:
buildGo127Module (finalAttrs: {
  pname = "openshuttercounter";
  version = "0-unstable-2026-08-28";

  src = fetchFromGitHub {
    owner = "mvisonneau";
    repo = "openshuttercounter";
    rev = "2bd45f309db854c5ad9c0747f5ee901c8c1ed691";
    hash = "sha256-0V+92iOrLnsUgxW9Bak5Te0jSU0vvlIsqHYKVMjMAu0=";
  };

  vendorHash = "sha256-8gL/CUNCS1PWWysHQHoGmzIg8+OhL3NJp7W+AQ1UBXE=";

  subPackages = [ "cmd/openshuttercounter" ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/mvisonneau/openshuttercounter/internal/app.Version=${finalAttrs.version}"
  ];

  meta = {
    description = "Read camera shutter actuation counts over USB";
    homepage = "https://github.com/mvisonneau/openshuttercounter";
    license = lib.licenses.mit;
    mainProgram = "openshuttercounter";
  };
})
