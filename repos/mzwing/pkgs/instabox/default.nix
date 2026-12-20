# Upstream's repo is private and publishes only to npm; bin/instabox.mjs is the npx onboarding installer, while cli/ carries the Go CLI
{
  lib,
  stdenvNoCC,
  installShellFiles,
  source,
}: let
  binary =
    {
      x86_64-linux = "instabox-linux-amd64";
      aarch64-linux = "instabox-linux-arm64";
      aarch64-darwin = "instabox-darwin-arm64";
    }.${
      stdenvNoCC.hostPlatform.system
    }
    or (throw "Unsupported system: ${stdenvNoCC.hostPlatform.system}");
in
  stdenvNoCC.mkDerivation {
    pname = "instabox";
    inherit (source) version src;

    nativeBuildInputs = [installShellFiles];

    dontBuild = true;
    preferLocalBuild = true;

    installPhase = ''
      runHook preInstall

      (cd cli && grep "  ${binary}\$" SHA256SUMS | sha256sum -c -)

      install -Dm755 cli/${binary} $out/bin/instabox

      export HOME=$(mktemp -d)
      installShellCompletion --cmd instabox \
        --bash <($out/bin/instabox completion bash) \
        --zsh <($out/bin/instabox completion zsh) \
        --fish <($out/bin/instabox completion fish)

      mkdir -p $out/share/instabox
      cp -r skills $out/share/instabox/
      install -Dm644 LICENSE README.md -t $out/share/doc/instabox

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      export HOME=$(mktemp -d)
      $out/bin/instabox --version | grep -E '^instabox ${lib.escapeRegex source.version}\+[0-9a-f]+$'
      $out/bin/instabox --help >/dev/null

      test -f $out/share/bash-completion/completions/instabox.bash
      test -f $out/share/zsh/site-functions/_instabox
      test -f $out/share/fish/vendor_completions.d/instabox.fish
      test -f $out/share/instabox/skills/instabox/SKILL.md
      test -f $out/share/doc/instabox/LICENSE
      test -f $out/share/doc/instabox/README.md

      runHook postInstallCheck
    '';

    meta = {
      description = "Command-line interface for InstaBox cloud sandboxes";
      homepage = "https://instabox.sh";
      license = lib.licenses.asl20;
      mainProgram = "instabox";
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      maintainers = [
        {
          name = "mzwing";
        }
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
