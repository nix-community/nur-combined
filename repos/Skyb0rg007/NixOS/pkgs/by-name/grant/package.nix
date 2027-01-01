{
  lib,
  fetchFromGitHub,
  buildGoModule,
  gitMinimal,
  installShellFiles,
  versionCheckHook,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "grant";
  version = "0.8.1";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "anchore";
    repo = "grant";
    tag = "v${finalAttrs.version}";
    hash = "sha256-q6ecxX61lr+K64OgLsDdt9bdRmSETWnO3b4DHCSc73A=";
    leaveDotGit = true;
    postFetch = ''
      cd "$out"
      git rev-parse HEAD > $out/COMMIT
      # 0000-00-00T00:00:00Z
      date -u -d "@$(git log -1 --pretty=%ct)" "+%Y-%m-%dT%H:%M:%SZ" > $out/SOURCE_DATE_EPOCH
      find "$out" -name .git -print0 | xargs -0 rm -rf
    '';
  };

  vendorHash = "sha256-BQLRF2A41vkgq+qiSmL2Tlov9RxJ9LYf9MFTv9sLhL0=";

  nativeBuildInputs = [ installShellFiles ];

  subPackages = [ "cmd/grant" ];

  ldflags = [
    "-s"
    "-w"
    "-X=main.version=${finalAttrs.version}"
    "-X=main.gitDescription=v${finalAttrs.version}"
    "-X=main.gitTreeState=clean"
  ];

  preBuild = ''
    ldflags+=" -X main.gitCommit=$(cat COMMIT)"
    ldflags+=" -X main.buildDate=$(cat SOURCE_DATE_EPOCH)"
  '';

  postInstall = ''
    installShellCompletion --cmd grant \
      --bash <($out/bin/grant completion bash) \
      --fish <($out/bin/grant completion fish) \
      --zsh <($out/bin/grant completion zsh)
  '';

  # subPackages also limits which packages are tested, and the commands have few tests
  preCheck = ''
    unset subPackages

    # The tests look for the root of the git repository
    git init --quiet
  '';
  nativeCheckInputs = [ gitMinimal ];

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "CLI tool for checking licenses";
    longDescription = ''
      Grant is a CLI tool and Go library for checking licenses in container
      images, SBOMs, and filesystems. Works seamlessly with Syft for license
      investigation and policy enforcement.
    '';
    homepage = "https://github.com/anchore/grant";
    changelog = "https://github.com/anchore/grant/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    maintainers = [ lib.maintainers.skyesoss ];
    mainProgram = "grant";
  };
})
