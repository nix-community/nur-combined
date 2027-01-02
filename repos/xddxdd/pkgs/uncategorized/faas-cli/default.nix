{
  buildGoModule,
  fetchFromGitHub,
  git,
  installShellFiles,
  lib,
  makeWrapper,
  nix-update-script,
  stdenv,
  versionCheckHook,
}:
let
  faasPlatform =
    platform:
    {
      aarch64 = "arm64";
      armv7l = "armhf";
      armv6l = "armhf";
    }
    .${platform.parsed.cpu.name} or platform.parsed.cpu.name;
in
buildGoModule (finalAttrs: {
  pname = "faas-cli";
  version = "0.18.18";

  src = fetchFromGitHub {
    owner = "openfaas";
    repo = "faas-cli";
    tag = finalAttrs.version;
    hash = "sha256-LkQ5d1TyujNgG2l/LNsScMThWzFRUJR0wGkwmVI9c6U=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = null;

  env.CGO_ENABLED = 0;

  subPackages = [ "." ];

  ldflags = [
    "-s"
    "-X github.com/openfaas/faas-cli/version.Version=${finalAttrs.version}"
    "-X github.com/openfaas/faas-cli/version.GitCommit=ref/tags/${finalAttrs.version}"
    "-X github.com/openfaas/faas-cli/commands.Platform=${faasPlatform stdenv.hostPlatform}"
  ];

  nativeBuildInputs = [
    installShellFiles
    makeWrapper
  ];

  postInstall = ''
    wrapProgram $out/bin/faas-cli --prefix PATH : ${lib.makeBinPath [ git ]}

    installShellCompletion --cmd faas-cli \
      --bash <($out/bin/faas-cli completion --shell bash) \
      --zsh <($out/bin/faas-cli completion --shell zsh)
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "version";
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    changelog = "https://github.com/openfaas/faas-cli/releases/tag/${finalAttrs.version}";
    description = "CLI for building, deploying and invoking OpenFaaS functions";
    homepage = "https://github.com/openfaas/faas-cli";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ xddxdd ];
    mainProgram = "faas-cli";
  };
})
