# https://github.com/NixOS/nixpkgs/pull/506865
{
  lib,
  buildGoModule,
  source,
}:
buildGoModule (finalAttrs: {
  pname = "gnfinder";
  version = lib.removePrefix "v" source.version;

  inherit (source) src;

  vendorHash = "sha256-gZ5s77TczCIa3gtemGsbGLAZ/ppp/IX2lhfbpuCVae4=";

  subPackages = ["."];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/gnames/gnfinder/pkg.Version=v${finalAttrs.version}"
  ];

  meta = {
    description = "Find and verify scientific names in text";
    homepage = "https://github.com/gnames/gnfinder";
    changelog = "https://github.com/gnames/gnfinder/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "gnfinder";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
})
