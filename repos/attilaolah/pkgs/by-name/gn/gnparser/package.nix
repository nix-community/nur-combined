{
  lib,
  buildGoModule,
  installShellFiles,
  source,
}:
buildGoModule (finalAttrs: {
  pname = "gnparser";
  version = lib.removePrefix "v" source.version;

  inherit (source) src;

  vendorHash = "sha256-v5nq8k8Q0yKSrc755yck3KGaoWGBnWJ4hOubvmboPH4=";

  subPackages = ["gnparser"];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/gnames/gnparser/ent/version.Version=${finalAttrs.version}"
  ];
  nativeBuildInputs = [installShellFiles];

  postInstall = ''
    installManPage man/gnparser.1
  '';
  meta = {
    description = "Parser for scientific names";
    homepage = "https://github.com/gnames/gnparser";
    changelog = "https://github.com/gnames/gnparser/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "gnparser";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
})
