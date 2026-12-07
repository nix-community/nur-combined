{
  lib,
  buildGoApplication,
  source,
}:
buildGoApplication {
  pname = "oh-my-webbridge";
  inherit (source) src version;

  modules = ./gomod2nix.toml;

  subPackages = ["cmd/omw"];

  # Share the CGO setting with gomod2nix's dependency cache
  CGO_ENABLED = "0";

  ldflags = [
    "-s"
    "-w"
  ];

  doCheck = true;

  postInstall = ''
    install -Dm644 LICENSE NOTICE README.md THIRD_PARTY.md -t $out/share/doc/oh-my-webbridge
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    export OMW_HOME=$(mktemp -d)
    $out/bin/omw version | grep -Fx '${source.version}'
    $out/bin/omw --help >/dev/null
    $out/bin/omw skill | grep -qF 'name: oh-my-webbridge'

    skillsDir=$(mktemp -d)
    $out/bin/omw install-skill "$skillsDir"
    test -f "$skillsDir/oh-my-webbridge/SKILL.md"
    test -f "$skillsDir/oh-my-webbridge/references/firefox.mdx"
    test -f "$skillsDir/oh-my-webbridge/references/reference/actions.mdx"

    test -f $out/share/doc/oh-my-webbridge/LICENSE
    test -f $out/share/doc/oh-my-webbridge/NOTICE
    test -f $out/share/doc/oh-my-webbridge/README.md
    test -f $out/share/doc/oh-my-webbridge/THIRD_PARTY.md

    runHook postInstallCheck
  '';

  meta = {
    description = "Local daemon and browser extensions that let an agent or script work in Chrome or Firefox";
    homepage = "https://oh-my-webbridge.github.io";
    changelog = "https://github.com/oh-my-webbridge/oh-my-webbridge/releases/tag/${source.rev}";
    license = lib.licenses.asl20;
    mainProgram = "omw";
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
