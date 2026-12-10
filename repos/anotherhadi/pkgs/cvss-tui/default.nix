{
  lib,
  buildGoModule,
  fetchFromGitHub,
  versionCheckHook,
}:
buildGoModule (finalAttrs: {
  pname = "cvss-tui";
  version = "0.0.1";

  src = fetchFromGitHub {
    owner = "anotherhadi";
    repo = "cvss-tui";
    tag = "v${finalAttrs.version}";
    hash = "sha256-mPbmwGlFch8oLxmCQ0g+VhRlqrvxpyAec6nHlhWoTA4=";
  };

  vendorHash = "sha256-k1hW8udi305NAFxz+2z/99eUZPTl91HgiHPdONxutWE=";

  subPackages = ["cmd/cvss-tui"];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/anotherhadi/cvss-tui/internal/config.Version=${finalAttrs.version}"
  ];

  nativeInstallCheckInputs = [versionCheckHook];
  doInstallCheck = true;
  versionCheckProgram = "${placeholder "out"}/bin/cvss-tui";
  versionCheckProgramArg = "--version";

  meta = {
    description = "TUI to create, edit and read CVSS vectors (2.0, 3.0, 3.1 and 4.0)";
    homepage = "https://github.com/anotherhadi/cvss-tui";
    changelog = "https://github.com/anotherhadi/cvss-tui/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    maintainers = [
      {
        name = "Hadi";
        github = "anotherhadi";
        githubId = 112569860;
      }
    ];
    mainProgram = "cvss-tui";
  };
})
