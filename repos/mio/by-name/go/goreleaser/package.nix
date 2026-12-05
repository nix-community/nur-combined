{
  lib,
  stdenv,
  buildGoModule,
  fetchFromGitHub,
  installShellFiles,
  nix-update-script,
}:

buildGoModule rec {
  pname = "goreleaser";
  version = "2.20.4";

  src = fetchFromGitHub {
    owner = "goreleaser";
    repo = "goreleaser";
    tag = "v${version}";
    hash = "sha256-3OjYIaA0Djn2Y0s/io+EQe4O4tNhNmnPNoZMAf3yfAI=";
  };

  vendorHash = "sha256-ZtYPh483JgttKNF34IHeEX5MaqBZGsEcViHVvoavYq8=";

  subPackages = [ "." ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
    "-X main.builtBy=nurpkgs"
  ];

  # The tests expect to run inside a git checkout of this very repository.
  doCheck = false;

  nativeBuildInputs = [ installShellFiles ];

  postInstall = lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    $out/bin/goreleaser man > goreleaser.1
    installManPage ./goreleaser.1
    installShellCompletion --cmd goreleaser \
      --bash <($out/bin/goreleaser completion bash) \
      --fish <($out/bin/goreleaser completion fish) \
      --zsh <($out/bin/goreleaser completion zsh)
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Deliver Go binaries as fast and easily as possible";
    homepage = "https://goreleaser.com";
    changelog = "https://github.com/goreleaser/goreleaser/releases/tag/v${version}";
    license = lib.licenses.mit;
    mainProgram = "goreleaser";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
