{
  fetchFromGitHub,
  lib,
  buildGoModule,
  nix-update-script,
  versionCheckHook,
}:
buildGoModule (finalAttrs: {
  pname = "glauth";
  version = "2.5.6";
  src = fetchFromGitHub {
    owner = "glauth";
    repo = "glauth";
    tag = "GLAuth-v${finalAttrs.version}";
    hash = "sha256-yRDWclFNDB2Bq8gjsjVhCZW4YxlPKPRaeI+lBbBIz/c=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-YkmN7Z8OZsjaTh7XlupbIsqw73IHkL+2Hbpb7vHhmhk=";

  postPatch = ''
    rm -f v2/pkg/server/embed_sqlite.go
  '';

  overrideModAttrs = _: {
    buildPhase = ''
      go work vendor -e -v
    '';
  };

  ldflags = [
    "-s"
    "-w"
  ];

  doCheck = false;

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "^GLAuth-v([0-9.]+)$"
    ];
  };
  meta = {
    changelog = "https://github.com/glauth/glauth/releases/tag/v${finalAttrs.version}";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Lightweight LDAP server for development, home use, or CI";
    homepage = "https://github.com/glauth/glauth";
    license = lib.licenses.mit;
    mainProgram = "glauth";
  };
})
